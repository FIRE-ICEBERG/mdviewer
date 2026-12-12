import Cocoa
import FlutterMacOS
import PDFKit

@main
class AppDelegate: FlutterAppDelegate {
  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }
}

/// Hands Dart the documents Finder asks this app to open ("Open With", a drop
/// on the Dock icon, `open -a`). See `incoming_files.dart` for the Dart side.
///
/// Delivery is `application(_:open:)`, forwarded as `handleOpen`. On a cold
/// start it fires before Dart listens, so documents wait in `pending`.
final class IncomingFilesPlugin: NSObject, FlutterPlugin, FlutterStreamHandler,
  FlutterAppLifecycleDelegate
{
  private static let channel = "xyz.agle.mdviewer/incoming_files"

  /// Keep in sync with `maxDocumentBytes` in document_loader.dart.
  static let maxBytes = 10 * 1024 * 1024

  private static var incomingDirectory: URL {
    FileManager.default.temporaryDirectory.appendingPathComponent("incoming")
  }

  /// Copies run here, one at a time, so a slow volume never blocks the UI
  /// and documents keep the order they arrived in. The price of that order:
  /// one stuck read delays the hand-overs behind it, though the UI stays
  /// responsive. Internal so tests can hold the queue.
  let importQueue = DispatchQueue(label: "xyz.agle.mdviewer/incoming")

  /// The app's own container, which no handed-over file may be inside. Tests
  /// pass another one because a sandboxed test host keeps its temporary
  /// files there. Fixed at creation: it guards a security boundary.
  private let container: String?

  init(container: String? = IncomingFilesPlugin.canonicalPath(NSHomeDirectory())) {
    self.container = container
    super.init()
  }

  // `eventSink` and `pending` are touched only on the main thread.
  private var eventSink: FlutterEventSink?

  /// Documents that arrived before Dart asked for them.
  private(set) var pending: [[String: Any]] = []

  static func register(with registrar: FlutterPluginRegistrar) {
    let instance = IncomingFilesPlugin()
    let methods = FlutterMethodChannel(name: channel, binaryMessenger: registrar.messenger)
    registrar.addMethodCallDelegate(instance, channel: methods)
    FlutterEventChannel(name: channel + "/events", binaryMessenger: registrar.messenger)
      .setStreamHandler(instance)
    registrar.addApplicationDelegate(instance)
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

  /// Returns whether any of the URLs was a file for this app. The copies
  /// happen on [importQueue]; each outcome is delivered on main, in order.
  func handleOpen(_ urls: [URL]) -> Bool {
    let files = urls.filter(\.isFileURL)
    for url in files {
      importQueue.async {
        let payload = self.importFile(at: url)
        DispatchQueue.main.async { self.deliver(payload) }
      }
    }
    return !files.isEmpty
  }

  /// Main thread only. Sends to Dart, or keeps it until Dart listens.
  private func deliver(_ payload: [String: Any]) {
    if let eventSink {
      eventSink(payload)
    } else {
      pending.append(payload)
    }
  }

  /// Copies the document into the app's temporary directory, unless it is
  /// over the size limit, and describes the outcome for Dart. Runs on
  /// [importQueue]; security-scoped access starts and ends inside it.
  private func importFile(at url: URL) -> [String: Any] {
    dispatchPrecondition(condition: .notOnQueue(.main))
    let name = Self.displayName(url.lastPathComponent)
    let unreadable: [String: Any] = ["name": name, "unreadable": true]
    let scoped = url.startAccessingSecurityScopedResource()
    defer {
      if scoped { url.stopAccessingSecurityScopedResource() }
    }
    do {
      // Open first, then judge what was actually opened. Checking the path
      // and opening it afterwards would leave a gap in which the path could
      // be swapped for a link to somewhere else.
      guard let input = Self.openRegularFile(at: url, container: container) else { return unreadable }
      defer { try? input.close() }
      var info = stat()
      guard fstat(input.fileDescriptor, &info) == 0 else { return unreadable }
      if info.st_size > Int64(Self.maxBytes) {
        return ["name": name, "tooLargeBytes": Int(info.st_size)]
      }

      let directory = Self.incomingDirectory.appendingPathComponent(UUID().uuidString)
      try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
      // A fixed name: the document's own name is never used as a path.
      let target = directory.appendingPathComponent("document")
      do {
        switch try Self.copyLimited(from: input, to: target, maxBytes: Self.maxBytes) {
        case .copied:
          return ["path": target.path, "name": name]
        case .tooLarge:
          try? FileManager.default.removeItem(at: directory)
          // Cut off at the limit: the real size is unknown.
          return ["name": name, "tooLargeBytes": NSNull()]
        }
      } catch {
        // Do not leave the empty <uuid> directory behind.
        try? FileManager.default.removeItem(at: directory)
        throw error
      }
    } catch {
      return unreadable
    }
  }

  /// Opens [url] for reading and returns it only if it is a regular file that
  /// was really handed over. Opened non-blocking, so a FIFO without a writer
  /// or a device node cannot hang the app inside open() before the type is
  /// checked; blocking reads are restored for the copy afterwards.
  ///
  /// [container] is the app's own container, which no handed-over file may be
  /// inside; tests pass another one because a sandboxed test host keeps its
  /// temporary files there.
  static func openRegularFile(
    at url: URL, container: String? = canonicalPath(NSHomeDirectory())
  ) -> FileHandle? {
    let fd = open(url.path, O_RDONLY | O_NONBLOCK | O_CLOEXEC)
    if fd == -1 { return nil }
    var info = stat()
    guard fstat(fd, &info) == 0,
      (info.st_mode & S_IFMT) == S_IFREG,
      let openedPath = path(ofDescriptor: fd),
      let container,
      isHandedOver(openedPath: openedPath, container: container)
    else {
      close(fd)
      return nil
    }
    let flags = fcntl(fd, F_GETFL)
    if flags == -1 || fcntl(fd, F_SETFL, flags & ~O_NONBLOCK) == -1 {
      close(fd)
      return nil
    }
    return FileHandle(fileDescriptor: fd, closeOnDealloc: true)
  }

  enum CopyOutcome: Equatable {
    case copied(bytes: Int)
    case tooLarge
  }

  /// Copies [input] to a new file at [target], at most [maxBytes]. The size
  /// reported up front is only a snapshot; the limit is enforced on the bytes
  /// actually copied. Removes [target] when the limit is exceeded.
  static func copyLimited(from input: FileHandle, to target: URL, maxBytes: Int) throws
    -> CopyOutcome
  {
    guard FileManager.default.createFile(atPath: target.path, contents: nil) else {
      throw CocoaError(.fileWriteUnknown)
    }
    let output = try FileHandle(forWritingTo: target)
    defer { try? output.close() }
    var total = 0
    do {
      while let chunk = try input.read(upToCount: 64 * 1024), !chunk.isEmpty {
        total += chunk.count
        if total > maxBytes {
          try? FileManager.default.removeItem(at: target)
          return .tooLarge
        }
        try output.write(contentsOf: chunk)
      }
    } catch {
      try? FileManager.default.removeItem(at: target)
      throw error
    }
    return .copied(bytes: total)
  }

  /// Whether the system really handed this file over: it lies outside this
  /// app's own container. A file inside the container is never a document to
  /// import; accepting one would let whoever supplied the URL make the app
  /// read its own private files.
  ///
  /// [openedPath] is the real path of the file that was opened, so links and
  /// ".." in the URL that was supplied cannot disguise where it leads.
  static func isHandedOver(openedPath: String, container: String) -> Bool {
    !isInside(openedPath, container)
  }

  /// Finder hands over any file; one without an accepted extension (a plain
  /// text file named "main.c" or "notes") gets an extension the viewer
  /// accepts. Never used as a path.
  static func displayName(_ raw: String) -> String {
    let name = raw.isEmpty ? "document" : raw
    let ext = (name as NSString).pathExtension.lowercased()
    return ["md", "markdown", "txt", "html", "htm", "pdf"].contains(ext) ? name : name + ".txt"
  }

  /// The real path of an open file, with every link resolved.
  private static func path(ofDescriptor descriptor: Int32) -> String? {
    var buffer = [CChar](repeating: 0, count: Int(MAXPATHLEN))
    guard fcntl(descriptor, F_GETPATH, &buffer) != -1 else { return nil }
    return String(cString: buffer)
  }

  /// The real path of an existing file or directory, in the same form
  /// `path(ofDescriptor:)` reports, or nil if it does not exist.
  static func canonicalPath(_ path: String?) -> String? {
    guard let path, let resolved = realpath(path, nil) else { return nil }
    defer { free(resolved) }
    return String(cString: resolved)
  }

  /// Whether [path] lies below [directory], compared component by
  /// component so "/a/Inbox-evil" is not taken for something in "/a/Inbox".
  static func isInside(_ path: String, _ directory: String) -> Bool {
    let child = URL(fileURLWithPath: path).pathComponents
    let parent = URL(fileURLWithPath: directory).pathComponents
    return child.count > parent.count && Array(child.prefix(parent.count)) == parent
  }
}

/// Renders PDF pages natively with PDFKit. See `pdf_document.dart` for the
/// Dart side: `open`, `render` and `close` over the channel below.
final class PdfPlugin: NSObject, FlutterPlugin {
  private static let channel = "xyz.agle.mdviewer/pdf"

  /// Keep in sync with `maxRenderWidth` in pdf_viewer_screen.dart.
  static let maxRenderWidth = 2048

  /// Tallest bitmap one page may produce, whatever its aspect ratio. Caps a
  /// render at 2048x4096 pixels. Keep in sync with `MAX_RENDER_HEIGHT` in
  /// PdfChannel.kt.
  static let maxRenderHeight: CGFloat = 4096

  /// Most pixels a region bitmap may hold, in any shape (4096 x 4096); a
  /// larger one is scaled down to fit. Keep in sync with
  /// `ios/Runner/AppDelegate.swift` and
  /// `lib/features/viewer/domain/pdf_detail.dart`.
  static let maxRegionPixels: CGFloat = 4096 * 4096

  /// Widest whole page a region render may imply, in pixels. Keep in sync with
  /// `ios/Runner/AppDelegate.swift` and `lib/features/viewer/domain/pdf_detail.dart`.
  static let maxRegionPageWidth = 16384

  private let queue = DispatchQueue(label: "xyz.agle.mdviewer/pdf")

  /// Open documents by the id Dart holds. Touched only on [queue].
  private var documents: [Int: PDFDocument] = [:]
  private var nextId = 1

  static func register(with registrar: FlutterPluginRegistrar) {
    let instance = PdfPlugin()
    let methods = FlutterMethodChannel(name: channel, binaryMessenger: registrar.messenger)
    registrar.addMethodCallDelegate(instance, channel: methods)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let arguments = call.arguments as? [String: Any]
    switch call.method {
    case "open":
      guard let path = arguments?["path"] as? String else {
        result(["error": "unreadable"])
        return
      }
      queue.async {
        let payload = self.open(path: path)
        DispatchQueue.main.async { result(payload) }
      }
    case "render":
      guard let id = arguments?["id"] as? Int,
        let page = arguments?["page"] as? Int,
        let width = arguments?["width"] as? Int
      else {
        result(FlutterError(code: "render", message: "bad arguments", details: nil))
        return
      }
      let region = Self.parseRegion(arguments)
      if region == .invalid {
        result(FlutterError(code: "render", message: "bad arguments", details: nil))
        return
      }
      queue.async {
        let payload = self.render(id: id, pageIndex: page, width: width, region: region)
        DispatchQueue.main.async {
          if let payload {
            result(FlutterStandardTypedData(bytes: payload))
          } else {
            result(FlutterError(code: "render", message: "failed", details: nil))
          }
        }
      }
    case "close":
      let id = arguments?["id"] as? Int
      queue.async {
        if let id { self.documents[id] = nil }
      }
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func open(path: String) -> [String: Any] {
    let unreadable: [String: Any] = ["error": "unreadable"]
    guard let document = PDFDocument(url: URL(fileURLWithPath: path)) else { return unreadable }
    if document.isLocked { return ["error": "protected"] }
    let count = document.pageCount
    guard count > 0 else { return unreadable }
    // All sizes up front, in points: cheap (no rasterizing), and the list can
    // lay every page out before any page is rendered.
    var sizes = [Double]()
    sizes.reserveCapacity(count * 2)
    for index in 0..<count {
      guard let page = document.page(at: index) else { return unreadable }
      let size = Self.displaySize(of: page)
      sizes.append(Double(size.width))
      sizes.append(Double(size.height))
    }
    let id = nextId
    nextId += 1
    documents[id] = document
    let data = sizes.withUnsafeBufferPointer { Data(buffer: $0) }
    return ["id": id, "pageSizes": FlutterStandardTypedData(float64: data)]
  }

  /// PNG bytes of one page, [width] pixels wide, or nil when it fails.
  /// With a region, [width] is the width of the whole page and only the region
  /// is drawn.
  private func render(id: Int, pageIndex: Int, width: Int, region: RegionArgument) -> Data? {
    guard let document = documents[id], let page = document.page(at: pageIndex) else { return nil }
    if case .region(let rect) = region {
      return Self.renderRegionPNG(page: page, pageWidth: width, region: rect)
    }
    return Self.renderPNG(page: page, requestedWidth: width)
  }

  /// The optional `left`/`top`/`right`/`bottom` channel arguments of `render`.
  enum RegionArgument: Equatable {
    case none
    /// Fractions of the page as shown, from its top-left: `x` = left,
    /// `y` = top, `width` = right - left, `height` = bottom - top.
    case region(CGRect)
    case invalid
  }

  /// `.none` when no edge is present, `.region` when all four are finite
  /// doubles with 0 <= left < right <= 1 and 0 <= top < bottom <= 1, else
  /// `.invalid`.
  static func parseRegion(_ arguments: [String: Any]?) -> RegionArgument {
    let keys = ["left", "top", "right", "bottom"]
    let present = keys.filter { arguments?[$0] != nil }
    if present.isEmpty { return .none }
    guard present.count == keys.count, let arguments else { return .invalid }
    var values = [Double]()
    for key in keys {
      guard let value = arguments[key] as? Double, value.isFinite else { return .invalid }
      values.append(value)
    }
    let (left, top, right, bottom) = (values[0], values[1], values[2], values[3])
    guard left >= 0, left < right, right <= 1, top >= 0, top < bottom, bottom <= 1 else {
      return .invalid
    }
    return .region(CGRect(x: left, y: top, width: right - left, height: bottom - top))
  }

  /// The bitmap size in pixels for [region] (fractions of the page) of a page
  /// of [pageSize] points shown [pageWidth] pixels wide, or nil for an empty
  /// page. [pageWidth] is clamped to `1...maxRegionPageWidth`. A bitmap with
  /// more than `maxRegionPixels` pixels scales both sides down by the same
  /// factor, rounding down, so the product never passes the cap.
  static func regionRenderSize(pageSize: CGSize, pageWidth: Int, region: CGRect) -> CGSize? {
    guard pageSize.width.isFinite, pageSize.height.isFinite,
      pageSize.width > 0, pageSize.height > 0
    else { return nil }
    let wide = CGFloat(min(max(pageWidth, 1), maxRegionPageWidth))
    let scale = wide / pageSize.width
    var w = (region.width * pageSize.width * scale).rounded(.up)
    var h = (region.height * pageSize.height * scale).rounded(.up)
    guard w.isFinite, h.isFinite else { return nil }
    if w * h > maxRegionPixels {
      let factor = (maxRegionPixels / (w * h)).squareRoot()
      guard factor.isFinite, factor > 0 else { return nil }
      w = max((w * factor).rounded(.down), 1)
      h = max((h * factor).rounded(.down), 1)
      // An extreme aspect ratio leaves one side lifted to 1 and the product
      // still over the cap: shrink the larger side in closed form.
      if w * h > maxRegionPixels {
        if w >= h {
          w = max((maxRegionPixels / h).rounded(.down), 1)
        } else {
          h = max((maxRegionPixels / w).rounded(.down), 1)
        }
      }
    }
    return CGSize(width: max(w, 1), height: max(h, 1))
  }

  /// PNG bytes of [region] of [page], with the whole page [pageWidth] pixels
  /// wide (within the caps of `regionRenderSize`), or nil when it fails.
  static func renderRegionPNG(page: PDFPage, pageWidth: Int, region: CGRect) -> Data? {
    let display = displaySize(of: page)
    guard let size = regionRenderSize(pageSize: display, pageWidth: pageWidth, region: region)
    else { return nil }
    guard let (bitmap, cgContext) = makeBitmap(size: size) else { return nil }
    // Context is bottom-left origin: scale the region to the bitmap, then move
    // its bottom-left corner to the origin. As in `renderPNG`, `draw(with:to:)`
    // already maps the media box to the rotated display space; do not apply
    // `transform(for:)` on top.
    cgContext.saveGState()
    cgContext.scaleBy(
      x: size.width / (region.width * display.width),
      y: size.height / (region.height * display.height))
    cgContext.translateBy(x: -region.minX * display.width, y: -(1 - region.maxY) * display.height)
    page.draw(with: .mediaBox, to: cgContext)
    cgContext.restoreGState()
    return bitmap.representation(using: .png, properties: [:])
  }

  /// An opaque white RGBA bitmap of exactly [size] pixels and a context
  /// drawing into it.
  private static func makeBitmap(size: CGSize) -> (NSBitmapImageRep, CGContext)? {
    // Exactly w x h pixels, whatever the screen scale: sizes are in pixels.
    guard
      let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: Int(size.width),
        pixelsHigh: Int(size.height),
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
      ),
      let graphics = NSGraphicsContext(bitmapImageRep: bitmap)
    else { return nil }
    bitmap.size = size
    let cgContext = graphics.cgContext
    // A PDF page with no background stays white, not transparent.
    cgContext.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
    cgContext.fill(CGRect(origin: .zero, size: size))
    return (bitmap, cgContext)
  }

  /// PNG bytes of [page], [requestedWidth] pixels wide (within the caps of
  /// `renderSize`), drawn straight into the bitmap with no intermediate image.
  static func renderPNG(page: PDFPage, requestedWidth: Int) -> Data? {
    let display = displaySize(of: page)
    guard let size = renderSize(pageSize: display, requestedWidth: requestedWidth) else {
      return nil
    }
    guard let (bitmap, cgContext) = makeBitmap(size: size) else { return nil }
    // The context is bottom-left origin, like PDF space, so the page comes out
    // upright. Scale display points to pixels. `draw(with:to:)` itself maps the
    // media box to the rotated, origin-normalised display space; applying
    // `transform(for:)` on top would rotate twice (verified by the tests).
    cgContext.saveGState()
    cgContext.scaleBy(x: size.width / display.width, y: size.height / display.height)
    page.draw(with: .mediaBox, to: cgContext)
    cgContext.restoreGState()
    return bitmap.representation(using: .png, properties: [:])
  }

  /// The bitmap size in pixels for a page of [pageSize] points rendered
  /// [requestedWidth] pixels wide, or nil for an empty page. Never wider than
  /// `maxRenderWidth` nor taller than `maxRenderHeight`, and at least 1x1.
  static func renderSize(pageSize: CGSize, requestedWidth: Int) -> CGSize? {
    guard pageSize.width > 0, pageSize.height > 0 else { return nil }
    var w = CGFloat(min(max(requestedWidth, 1), maxRenderWidth))
    var h = (w * pageSize.height / pageSize.width).rounded(.up)
    // A hostile page can be absurdly tall for its width; capping only the
    // width would still allow an enormous bitmap. Scale down to keep the
    // pixel count bounded.
    if h > maxRenderHeight {
      w = max((w * maxRenderHeight / h).rounded(.down), 1)
      h = maxRenderHeight
    }
    return CGSize(width: w, height: max(h, 1))
  }

  /// The page's size as shown, in points: the media box with the page's own
  /// rotation applied.
  private static func displaySize(of page: PDFPage) -> CGSize {
    let bounds = page.bounds(for: .mediaBox)
    let rotated = page.rotation % 180 != 0
    return rotated
      ? CGSize(width: bounds.height, height: bounds.width)
      : CGSize(width: bounds.width, height: bounds.height)
  }
}
