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
      queue.async {
        let payload = self.render(id: id, pageIndex: page, width: width)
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
  private func render(id: Int, pageIndex: Int, width: Int) -> Data? {
    guard let document = documents[id], let page = document.page(at: pageIndex) else { return nil }
    guard let size = Self.renderSize(pageSize: Self.displaySize(of: page), requestedWidth: width)
    else { return nil }
    let pixelsWide = Int(size.width)
    let pixelsHigh = Int(size.height)
    // Exactly w x h pixels, whatever the screen scale: the requested width is
    // in pixels. No alpha, so the page cannot end up transparent.
    guard
      let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixelsWide,
        pixelsHigh: pixelsHigh,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
      ),
      let context = NSGraphicsContext(bitmapImageRep: bitmap)
    else { return nil }
    bitmap.size = size

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    // A PDF page with no background stays white, not transparent.
    NSColor.white.setFill()
    NSRect(origin: .zero, size: size).fill()
    // thumbnail(of:for:) handles the PDF coordinate flip and the page's own
    // rotation.
    page.thumbnail(of: size, for: .mediaBox).draw(
      in: NSRect(origin: .zero, size: size),
      from: .zero,
      operation: .sourceOver,
      fraction: 1)
    NSGraphicsContext.restoreGraphicsState()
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
