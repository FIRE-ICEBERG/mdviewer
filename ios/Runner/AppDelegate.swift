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
    let name = url.lastPathComponent
    // Required for documents opened in place; harmless for the Inbox copy.
    let scoped = url.startAccessingSecurityScopedResource()
    defer {
      if scoped { url.stopAccessingSecurityScopedResource() }
      removeInboxCopy(url)
    }
    do {
      let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
      if size > Self.maxBytes {
        return ["name": name, "tooLargeBytes": size]
      }
      let directory = Self.incomingDirectory.appendingPathComponent(UUID().uuidString)
      try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
      // A fixed name: the document's own name is never used as a path.
      let target = directory.appendingPathComponent("document")
      try FileManager.default.copyItem(at: url, to: target)
      return ["path": target.path, "name": name]
    } catch {
      return ["name": name, "unreadable": true]
    }
  }

  /// With `LSSupportsOpeningDocumentsInPlace` off, iOS first copies the
  /// document into this app's Documents/Inbox. Once handled, that copy is
  /// only clutter.
  private func removeInboxCopy(_ url: URL) {
    guard
      let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
    else { return }
    let inbox = documents.appendingPathComponent("Inbox").resolvingSymlinksInPath().path
    if url.resolvingSymlinksInPath().path.hasPrefix(inbox + "/") {
      try? FileManager.default.removeItem(at: url)
    }
  }
}
