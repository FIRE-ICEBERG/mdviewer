import Cocoa
import FlutterMacOS
import PDFKit
import Testing

@testable import Folio

struct RunnerTests {

  @Test func testRenderSizeKeepsAspectRatio() {
    let size = PdfPlugin.renderSize(pageSize: CGSize(width: 612, height: 792), requestedWidth: 1000)
    #expect(size == CGSize(width: 1000, height: 1295))
  }

  @Test func testRenderSizeCapsWidth() {
    let size = PdfPlugin.renderSize(pageSize: CGSize(width: 612, height: 792), requestedWidth: 5000)
    #expect(size?.width == 2048)
  }

  @Test func testRenderSizeCapsExtremeHeight() {
    let size = PdfPlugin.renderSize(pageSize: CGSize(width: 1, height: 100_000), requestedWidth: 2048)
    #expect(size?.height == 4096)
    #expect((size?.width ?? 0) >= 1)
  }

  @Test func testRenderSizeRejectsEmptyPage() {
    #expect(PdfPlugin.renderSize(pageSize: CGSize(width: 0, height: 792), requestedWidth: 1000) == nil)
  }

  @Test func testRenderSizeClampsNonPositiveWidth() {
    let size = PdfPlugin.renderSize(pageSize: CGSize(width: 612, height: 792), requestedWidth: 0)
    #expect(size?.width == 1)
  }

  @Test func testRenderPNGHasRequestedSize() throws {
    let page = try Self.makePage()
    let bitmap = try Self.decode(PdfPlugin.renderPNG(page: page, requestedWidth: 400))
    #expect(bitmap.pixelsWide == 400)
    #expect(bitmap.pixelsHigh == 200)
  }

  @Test func testRenderPNGKeepsOrientation() throws {
    let page = try Self.makePage()
    let bitmap = try Self.decode(PdfPlugin.renderPNG(page: page, requestedWidth: 400))
    // Red square is 20pt in the top-left; at 2x it is 40px.
    #expect(Self.isRed(bitmap.colorAt(x: 5, y: 5)))
    #expect(Self.isWhite(bitmap.colorAt(x: 394, y: 194)))
    #expect(Self.isWhite(bitmap.colorAt(x: 5, y: 194)))
    #expect(Self.isWhite(bitmap.colorAt(x: 394, y: 5)))
  }

  @Test func testRenderPNGHonoursPageRotation() throws {
    let page = try Self.makePage()
    page.rotation = 90
    let bitmap = try Self.decode(PdfPlugin.renderPNG(page: page, requestedWidth: 100))
    #expect(bitmap.pixelsWide == 100)
    #expect(bitmap.pixelsHigh == 200)
    // Rotated clockwise: top-left moves to top-right.
    #expect(Self.isRed(bitmap.colorAt(x: 94, y: 5)))
    #expect(Self.isWhite(bitmap.colorAt(x: 5, y: 5)))
    #expect(Self.isWhite(bitmap.colorAt(x: 5, y: 194)))
    #expect(Self.isWhite(bitmap.colorAt(x: 94, y: 194)))
  }

  @Test func testRenderPNGHonoursMediaBoxOrigin() throws {
    let page = try Self.makePage(origin: CGPoint(x: 50, y: 30))
    page.rotation = 90
    let bitmap = try Self.decode(PdfPlugin.renderPNG(page: page, requestedWidth: 100))
    #expect(Self.isRed(bitmap.colorAt(x: 94, y: 5)))
    #expect(Self.isWhite(bitmap.colorAt(x: 5, y: 5)))
    #expect(Self.isWhite(bitmap.colorAt(x: 94, y: 194)))
  }

  @Test func testParseRegionNoneWhenAbsent() {
    #expect(PdfPlugin.parseRegion(["id": 1, "page": 0, "width": 10]) == .none)
  }

  @Test func testParseRegionValid() {
    #expect(
      PdfPlugin.parseRegion(["left": 0.25, "top": 0.5, "right": 0.75, "bottom": 1.0])
        == .region(CGRect(x: 0.25, y: 0.5, width: 0.5, height: 0.5)))
  }

  @Test func testParseRegionInvalid() {
    let cases: [[String: Any]] = [
      ["left": 0.25, "top": 0.5, "right": 0.75],  // one missing
      ["left": 0.5, "top": 0.0, "right": 0.5, "bottom": 1.0],  // empty width
      ["left": 0.0, "top": 0.6, "right": 1.0, "bottom": 0.4],  // inverted
      ["left": -0.1, "top": 0.0, "right": 1.0, "bottom": 1.0],  // below 0
      ["left": 0.0, "top": 0.0, "right": 1.1, "bottom": 1.0],  // above 1
      ["left": Double.nan, "top": 0.0, "right": 1.0, "bottom": 1.0],  // not finite
      ["left": "0", "top": 0.0, "right": 1.0, "bottom": 1.0],  // not a number
    ]
    for arguments in cases {
      #expect(PdfPlugin.parseRegion(arguments) == .invalid, "\(arguments)")
    }
  }

  @Test func testRegionRenderSizeScalesTheRegion() {
    // 4 px per point; the region is 500 x 250 pt.
    #expect(
      PdfPlugin.regionRenderSize(
        pageSize: CGSize(width: 1000, height: 2000), pageWidth: 4000,
        region: CGRect(x: 0.25, y: 0.5, width: 0.5, height: 0.125))
        == CGSize(width: 2000, height: 1000))
  }

  @Test func testRegionRenderSizeScalesDownPastThePixelCap() {
    // 16384 x 16384 is 16x the cap: both sides scale by 1/4.
    #expect(
      PdfPlugin.regionRenderSize(
        pageSize: CGSize(width: 1000, height: 1000), pageWidth: 16384,
        region: CGRect(x: 0, y: 0, width: 1, height: 1)) == CGSize(width: 4096, height: 4096))
  }

  @Test func testRegionRenderSizeKeepsA5KWindowSharp() {
    // 5120 x 2880 = 14.7 million pixels, under the cap: no scaling, though
    // one side is past 4096.
    #expect(
      PdfPlugin.regionRenderSize(
        pageSize: CGSize(width: 1000, height: 562.5), pageWidth: 5120,
        region: CGRect(x: 0, y: 0, width: 1, height: 1)) == CGSize(width: 5120, height: 2880))
  }

  @Test func testRegionRenderSizeKeepsTheAspectWhenScalingDown() throws {
    // 8192 x 4096 = 33.5 million pixels: scale 1/sqrt(2), about 5792 x 2896.
    let size = try #require(
      PdfPlugin.regionRenderSize(
        pageSize: CGSize(width: 1000, height: 500), pageWidth: 8192,
        region: CGRect(x: 0, y: 0, width: 1, height: 1)))
    #expect(size.width * size.height <= 4096 * 4096)
    #expect(abs(size.width / size.height - 2) < 0.01)
    #expect(size.width > 5700)
  }

  @available(macOS 13.0, *)
  @Test(.timeLimit(.minutes(1)))
  func testRegionRenderSizeClampsAnExtremeAspectInClosedForm() throws {
    for page in [CGSize(width: 1, height: 1e12), CGSize(width: 1e12, height: 1)] {
      let size = try #require(
        PdfPlugin.regionRenderSize(
          pageSize: page, pageWidth: 16384, region: CGRect(x: 0, y: 0, width: 1, height: 1)))
      #expect(size.width >= 1 && size.height >= 1)
      #expect(size.width * size.height <= 4096 * 4096)
    }
  }

  @available(macOS 13.0, *)
  @Test(.timeLimit(.minutes(1)))
  func testRegionRenderSizeSurvivesAnAbsurdPageHeight() {
    let size = PdfPlugin.regionRenderSize(
      pageSize: CGSize(width: 1, height: 1e300), pageWidth: 16384,
      region: CGRect(x: 0, y: 0, width: 1, height: 1))
    if let size {
      #expect(size.width >= 1 && size.height >= 1)
      #expect(size.width * size.height <= 4096 * 4096)
    }
  }

  @Test func testRegionRenderSizeRejectsANonFinitePage() {
    let region = CGRect(x: 0, y: 0, width: 1, height: 1)
    #expect(
      PdfPlugin.regionRenderSize(
        pageSize: CGSize(width: CGFloat.infinity, height: 100), pageWidth: 800, region: region) == nil)
    #expect(
      PdfPlugin.regionRenderSize(
        pageSize: CGSize(width: 100, height: CGFloat.nan), pageWidth: 800, region: region) == nil)
  }

  @Test func testRegionRenderSizeClampsThePageWidth() {
    #expect(
      PdfPlugin.regionRenderSize(
        pageSize: CGSize(width: 1000, height: 1000), pageWidth: 100_000,
        region: CGRect(x: 0, y: 0, width: 0.1, height: 0.1)) == CGSize(width: 1639, height: 1639))
  }

  @Test func testRegionRenderSizeRejectsEmptyPage() {
    #expect(
      PdfPlugin.regionRenderSize(
        pageSize: CGSize(width: 0, height: 100), pageWidth: 800,
        region: CGRect(x: 0, y: 0, width: 1, height: 1)) == nil)
  }

  @Test func testRenderRegionPNGShowsTheTopLeftQuarter() throws {
    // 800 px wide page = 4 px/pt; the top-left quarter is 100 x 50 pt = 400 x 200 px.
    let bitmap = try Self.decode(
      PdfPlugin.renderRegionPNG(
        page: try Self.makePage(), pageWidth: 800,
        region: CGRect(x: 0, y: 0, width: 0.5, height: 0.5)))
    #expect(bitmap.pixelsWide == 400 && bitmap.pixelsHigh == 200)
    #expect(Self.isRed(bitmap.colorAt(x: 5, y: 5)))
    #expect(Self.isRed(bitmap.colorAt(x: 75, y: 75)))
    #expect(Self.isWhite(bitmap.colorAt(x: 85, y: 85)))
    #expect(Self.isWhite(bitmap.colorAt(x: 395, y: 195)))
  }

  @Test func testRenderRegionPNGLeavesOutWhatIsOutside() throws {
    let bitmap = try Self.decode(
      PdfPlugin.renderRegionPNG(
        page: try Self.makePage(), pageWidth: 800,
        region: CGRect(x: 0.5, y: 0, width: 0.5, height: 0.5)))
    #expect(Self.isWhite(bitmap.colorAt(x: 5, y: 5)))
  }

  @Test func testRenderRegionPNGHonoursPageRotation() throws {
    let page = try Self.makePage()
    page.rotation = 90
    // Shown as 100 x 200 pt with the red square top-right (x 80-100, y 0-20 pt).
    // Region: x 50-100 pt, y 0-50 pt, at 4 px/pt = 200 x 200 px; red at x 120-200, y 0-80.
    let bitmap = try Self.decode(
      PdfPlugin.renderRegionPNG(
        page: page, pageWidth: 400,
        region: CGRect(x: 0.5, y: 0, width: 0.5, height: 0.25)))
    #expect(bitmap.pixelsWide == 200 && bitmap.pixelsHigh == 200)
    #expect(Self.isRed(bitmap.colorAt(x: 195, y: 5)))
    #expect(Self.isWhite(bitmap.colorAt(x: 5, y: 5)))
    #expect(Self.isWhite(bitmap.colorAt(x: 195, y: 195)))
  }

  private static func makePage(origin: CGPoint = .zero) throws -> PDFPage {
    let data = NSMutableData()
    var box = CGRect(x: origin.x, y: origin.y, width: 200, height: 100)
    let consumer = try #require(CGDataConsumer(data: data))
    let context = try #require(CGContext(consumer: consumer, mediaBox: &box, nil))
    context.beginPDFPage(nil)
    context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
    context.fill(box)
    context.setFillColor(CGColor(red: 1, green: 0, blue: 0, alpha: 1))
    context.fill(CGRect(x: origin.x, y: origin.y + 80, width: 20, height: 20))
    context.endPDFPage()
    context.closePDF()
    let document = try #require(PDFDocument(data: data as Data))
    return try #require(document.page(at: 0))
  }

  private static func decode(_ png: Data?) throws -> NSBitmapImageRep {
    let data = try #require(png)
    return try #require(NSBitmapImageRep(data: data))
  }

  private static func isRed(_ color: NSColor?) -> Bool {
    guard let c = color?.usingColorSpace(.deviceRGB) else { return false }
    return c.redComponent > 0.9 && c.greenComponent < 0.25 && c.blueComponent < 0.1
  }

  private static func isWhite(_ color: NSColor?) -> Bool {
    guard let c = color?.usingColorSpace(.deviceRGB) else { return false }
    return c.redComponent > 0.95 && c.greenComponent > 0.95 && c.blueComponent > 0.95
  }

  @Test func testDisplayNameKeepsAcceptedExtension() {
    #expect(IncomingFilesPlugin.displayName("notes.MD") == "notes.MD")
  }

  @Test func testDisplayNameAppendsTxt() {
    #expect(IncomingFilesPlugin.displayName("main.c") == "main.c.txt")
    #expect(IncomingFilesPlugin.displayName("") == "document.txt")
  }

  @Test func testIsInsideComparesComponents() {
    #expect(!IncomingFilesPlugin.isInside("/a/Inbox-evil/x", "/a/Inbox"))
    #expect(IncomingFilesPlugin.isInside("/a/Inbox/x", "/a/Inbox"))
  }

  @Test func testRejectsFileInsideContainer() {
    #expect(!IncomingFilesPlugin.isHandedOver(openedPath: "/c/Data/tmp/x", container: "/c"))
    #expect(IncomingFilesPlugin.isHandedOver(openedPath: "/Users/u/x.md", container: "/c"))
  }

  @Test func testCopyStopsAtLimit() throws {
    let (input, target, directory) = try Self.makeSource(bytes: 11)
    defer { try? FileManager.default.removeItem(at: directory) }
    let handle = try FileHandle(forReadingFrom: input)
    defer { try? handle.close() }
    let outcome = try IncomingFilesPlugin.copyLimited(from: handle, to: target, maxBytes: 10)
    #expect(outcome == .tooLarge)
    #expect(!FileManager.default.fileExists(atPath: target.path))
  }

  @Test func testCopyWithinLimit() throws {
    let (input, target, directory) = try Self.makeSource(bytes: 10)
    defer { try? FileManager.default.removeItem(at: directory) }
    let handle = try FileHandle(forReadingFrom: input)
    defer { try? handle.close() }
    let outcome = try IncomingFilesPlugin.copyLimited(from: handle, to: target, maxBytes: 10)
    #expect(outcome == .copied(bytes: 10))
    #expect(try Data(contentsOf: target) == Data(contentsOf: input))
  }

  @Test func testOpenRegularFileRejectsFifoWithoutBlocking() throws {
    let directory = FileManager.default.temporaryDirectory
      .appendingPathComponent("folio-test-" + UUID().uuidString)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    let fifo = directory.appendingPathComponent("pipe")
    #expect(mkfifo(fifo.path, 0o600) == 0)
    // A FIFO with no writer would block a plain open() forever.
    #expect(IncomingFilesPlugin.openRegularFile(at: fifo, container: "/nonexistent-container") == nil)
  }

  @Test func testOpenRegularFileOpensRegularFile() throws {
    let (input, _, directory) = try Self.makeSource(bytes: 3)
    defer { try? FileManager.default.removeItem(at: directory) }
    let handle = IncomingFilesPlugin.openRegularFile(at: input, container: "/nonexistent-container")
    #expect(handle != nil)
    #expect(try handle?.readToEnd() == Data(repeating: 0x61, count: 3))
    try handle?.close()
  }

  @Test func testOpenRegularFileRejectsMissingFile() {
    #expect(IncomingFilesPlugin.openRegularFile(at: URL(fileURLWithPath: "/nonexistent/folio")) == nil)
  }

  @Test func testRejectsFileReachedThroughLinkIntoContainer() throws {
    let a = FileManager.default.temporaryDirectory
      .appendingPathComponent("folio-test-" + UUID().uuidString)
    let b = FileManager.default.temporaryDirectory
      .appendingPathComponent("folio-test-" + UUID().uuidString)
    try FileManager.default.createDirectory(at: a, withIntermediateDirectories: true)
    try FileManager.default.createDirectory(at: b, withIntermediateDirectories: true)
    defer {
      try? FileManager.default.removeItem(at: a)
      try? FileManager.default.removeItem(at: b)
    }
    let doc = a.appendingPathComponent("doc.md")
    try Data("x".utf8).write(to: doc)
    let link = b.appendingPathComponent("link.md")
    try FileManager.default.createSymbolicLink(at: link, withDestinationURL: doc)
    let containerA = try #require(realpath(a.path, nil).map { String(cString: $0) })
    let containerB = try #require(realpath(b.path, nil).map { String(cString: $0) })
    #expect(IncomingFilesPlugin.openRegularFile(at: link, container: containerA) == nil)
    #expect(IncomingFilesPlugin.openRegularFile(at: doc, container: containerB) != nil)
    // Decisive control: the link itself sits in B, so only the opened path
    // (inside A) condemns it.
    #expect(IncomingFilesPlugin.openRegularFile(at: link, container: containerB) != nil)
  }

  @MainActor
  @Test func testDeliversPayloadsInOrderOffMain() async throws {
    let first = try Self.makeSource(bytes: 3)
    let second = try Self.makeSource(bytes: 4)
    defer {
      try? FileManager.default.removeItem(at: first.2)
      try? FileManager.default.removeItem(at: second.2)
    }
    let plugin = IncomingFilesPlugin(container: "/nonexistent-container")
    let one = first.0.deletingLastPathComponent().appendingPathComponent("one.md")
    let two = second.0.deletingLastPathComponent().appendingPathComponent("two.md")
    try FileManager.default.moveItem(at: first.0, to: one)
    try FileManager.default.moveItem(at: second.0, to: two)

    // Hold the queue: if the copy ran on main instead, it would not wait.
    let gate = DispatchSemaphore(value: 0)
    plugin.importQueue.async { gate.wait() }

    #expect(plugin.handleOpen([one, two]))
    #expect(plugin.pending.isEmpty)
    // Let main drain. Nothing may be delivered while the queue is held.
    for _ in 0..<5 { try await Task.sleep(nanoseconds: 10_000_000) }
    #expect(plugin.pending.isEmpty)

    gate.signal()
    let deadline = Date().addingTimeInterval(2)
    while plugin.pending.count < 2 && Date() < deadline {
      try await Task.sleep(nanoseconds: 10_000_000)
    }
    #expect(plugin.pending.map { $0["name"] as? String } == ["one.md", "two.md"])
    let paths = plugin.pending.compactMap { $0["path"] as? String }
    #expect(paths.count == 2)
    defer {
      for path in paths {
        try? FileManager.default.removeItem(
          at: URL(fileURLWithPath: path).deletingLastPathComponent())
      }
    }
    let sizes = try paths.map { try Data(contentsOf: URL(fileURLWithPath: $0)).count }
    #expect(sizes == [3, 4])
  }

  private static func makeSource(bytes: Int) throws -> (URL, URL, URL) {
    let directory = FileManager.default.temporaryDirectory
      .appendingPathComponent("folio-test-" + UUID().uuidString)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let input = directory.appendingPathComponent("in")
    try Data(repeating: 0x61, count: bytes).write(to: input)
    return (input, directory.appendingPathComponent("document"), directory)
  }
}
