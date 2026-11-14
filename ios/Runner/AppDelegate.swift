import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "IncomingFiles") {
      IncomingFilesPlugin.register(with: registrar)
    }
  }
}

/// Hands Dart the documents other apps ask this app to open ("Open in",
/// "Copy to"). See `incoming_files.dart` for the Dart side.
///
/// It is a scene delegate because, under the UIScene life cycle, opened URLs
/// are delivered to the scene and never reach `application(_:open:options:)`.
final class IncomingFilesPlugin: NSObject, FlutterPlugin, FlutterSceneLifeCycleDelegate,
  FlutterStreamHandler
{
  private static let channel = "com.example.mdviewer/incoming_files"

  /// Keep in sync with `maxDocumentBytes` in document_loader.dart.
  private static let maxBytes = 10 * 1024 * 1024

  private static var incomingDirectory: URL {
    FileManager.default.temporaryDirectory.appendingPathComponent("incoming")
  }

  private var eventSink: FlutterEventSink?

  /// Documents that arrived before Dart asked for them.
  private var pending: [[String: Any]] = []

  static func register(with registrar: FlutterPluginRegistrar) {
    let instance = IncomingFilesPlugin()
    let methods = FlutterMethodChannel(name: channel, binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(instance, channel: methods)
    FlutterEventChannel(name: channel + "/events", binaryMessenger: registrar.messenger())
      .setStreamHandler(instance)
    registrar.addSceneDelegate(instance)
    // Copies from earlier runs were imported into app storage long ago.
    try? FileManager.default.removeItem(at: incomingDirectory)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "getInitialFile" else {
      result(FlutterMethodNotImplemented)
      return
    }
    result(pending.isEmpty ? nil : pending.removeFirst())
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink)
    -> FlutterError?
  {
    eventSink = events
    pending.forEach { events($0) }
    pending.removeAll()
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    eventSink = nil
    return nil
  }

  // Cold start: the app was launched to open a document.
  func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions?
  ) -> Bool {
    return receive(connectionOptions?.urlContexts)
  }

  // Warm start: a document arrives while the app is running.
  func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) -> Bool {
    return receive(URLContexts)
  }

  /// Returns whether any of the URLs was a document for this app.
  private func receive(_ contexts: Set<UIOpenURLContext>?) -> Bool {
    let urls = (contexts ?? []).map(\.url).filter(\.isFileURL)
    for url in urls {
      let payload = importFile(at: url)
      if let eventSink {
        eventSink(payload)
      } else {
        pending.append(payload)
      }
    }
    return !urls.isEmpty
  }

  /// Copies the document into the app's temporary directory, unless it is
  /// over the size limit, and describes the outcome for Dart.
  private func importFile(at url: URL) -> [String: Any] {
    let name = Self.displayName(url.lastPathComponent)
    let unreadable: [String: Any] = ["name": name, "unreadable": true]
    // Required for documents opened in place; harmless for the Inbox copy.
    let scoped = url.startAccessingSecurityScopedResource()
    defer {
      if scoped { url.stopAccessingSecurityScopedResource() }
      removeInboxCopy(url)
    }
    do {
      // Open first, then judge what was actually opened. Checking the path
      // and opening it afterwards would leave a gap in which the path could
      // be swapped for a link to somewhere else.
      let input = try FileHandle(forReadingFrom: url)
      defer { try? input.close() }
      var info = stat()
      guard fstat(input.fileDescriptor, &info) == 0,
        (info.st_mode & S_IFMT) == S_IFREG,
        let openedPath = Self.path(ofDescriptor: input.fileDescriptor),
        isHandedOver(openedPath: openedPath, securityScoped: scoped)
      else {
        return unreadable
      }
      if info.st_size > Int64(Self.maxBytes) {
        return ["name": name, "tooLargeBytes": Int(info.st_size)]
      }

      let directory = Self.incomingDirectory.appendingPathComponent(UUID().uuidString)
      try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
      // A fixed name: the document's own name is never used as a path.
      let target = directory.appendingPathComponent("document")
      guard FileManager.default.createFile(atPath: target.path, contents: nil) else {
        return unreadable
      }
      let output = try FileHandle(forWritingTo: target)
      defer { try? output.close() }
      var total = 0
      while let chunk = try input.read(upToCount: 64 * 1024), !chunk.isEmpty {
        total += chunk.count
        // The size above is a snapshot; the limit is enforced on the bytes
        // actually copied.
        if total > Self.maxBytes {
          try? FileManager.default.removeItem(at: directory)
          // Cut off at the limit: the real size is unknown.
          return ["name": name, "tooLargeBytes": NSNull()]
        }
        try output.write(contentsOf: chunk)
      }
      return ["path": target.path, "name": name]
    } catch {
      return unreadable
    }
  }

  /// Whether the system really handed this file over: either its copy in
  /// Documents/Inbox, or a security-scoped file outside this app. A file
  /// inside this app's own container is never a document to import;
  /// accepting one would let whoever supplied the URL make the app read its
  /// own private files.
  ///
  /// [openedPath] is the real path of the file that was opened, so links and
  /// ".." in the URL that was supplied cannot disguise where it leads.
  private func isHandedOver(openedPath: String, securityScoped: Bool) -> Bool {
    if let inbox = Self.canonicalPath(Self.inboxURL?.path), Self.isInside(openedPath, inbox) {
      return true
    }
    guard let home = Self.canonicalPath(NSHomeDirectory()) else { return false }
    return securityScoped && !Self.isInside(openedPath, home)
  }

  /// With `LSSupportsOpeningDocumentsInPlace` off, iOS first copies the
  /// document into this app's Documents/Inbox. Once handled, that copy is
  /// only clutter. Removes the entry itself, never what a link points to,
  /// and only an entry that sits directly in the Inbox.
  private func removeInboxCopy(_ url: URL) {
    guard !url.pathComponents.contains(".."), !url.pathComponents.contains("."),
      let inbox = Self.canonicalPath(Self.inboxURL?.path),
      Self.canonicalPath(url.deletingLastPathComponent().path) == inbox
    else { return }
    try? FileManager.default.removeItem(at: url)
  }

  /// iOS only hands over types the app declared: Markdown and plain text.
  /// A plain text file named "main.c" or "notes" is still one, so it gets an
  /// extension the viewer accepts. Never used as a path.
  private static func displayName(_ raw: String) -> String {
    let name = raw.isEmpty ? "document" : raw
    let ext = (name as NSString).pathExtension.lowercased()
    return ["md", "markdown", "txt"].contains(ext) ? name : name + ".txt"
  }

  private static var inboxURL: URL? {
    FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first?
      .appendingPathComponent("Inbox")
  }

  /// The real path of an open file, with every link resolved.
  private static func path(ofDescriptor descriptor: Int32) -> String? {
    var buffer = [CChar](repeating: 0, count: Int(MAXPATHLEN))
    guard fcntl(descriptor, F_GETPATH, &buffer) != -1 else { return nil }
    return String(cString: buffer)
  }

  /// The real path of an existing file or directory, in the same form
  /// `path(ofDescriptor:)` reports, or nil if it does not exist.
  private static func canonicalPath(_ path: String?) -> String? {
    guard let path, let resolved = realpath(path, nil) else { return nil }
    defer { free(resolved) }
    return String(cString: resolved)
  }

  /// Whether [path] lies below [directory], compared component by
  /// component so "/a/Inbox-evil" is not taken for something in "/a/Inbox".
  private static func isInside(_ path: String, _ directory: String) -> Bool {
    let child = URL(fileURLWithPath: path).pathComponents
    let parent = URL(fileURLWithPath: directory).pathComponents
    return child.count > parent.count && Array(child.prefix(parent.count)) == parent
  }
}
