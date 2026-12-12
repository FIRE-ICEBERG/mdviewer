import Flutter
import Foundation
import PDFKit
import Testing
import UIKit

@testable import Runner

struct RunnerTests {

  @Test func testOpenRegularFileRejectsFifo() throws {
    let directory = try Self.makeDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let fifo = directory.appendingPathComponent("pipe")
    #expect(mkfifo(fifo.path, 0o600) == 0)
    // A FIFO with no writer would block a plain open() forever.
    #expect(IncomingFilesPlugin.openRegularFile(at: fifo) == nil)
  }

  @Test func testOpenRegularFileOpensRegularFile() throws {
    let directory = try Self.makeDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let file = directory.appendingPathComponent("in.md")
    try Data("abc".utf8).write(to: file)

    let opened = try #require(IncomingFilesPlugin.openRegularFile(at: file))
    defer { try? opened.handle.close() }
    // The real path of what was opened, so the caller can judge where it lives.
    let expected = try #require(realpath(file.path, nil))
    defer { free(expected) }
    #expect(opened.path == String(cString: expected))
    // Reads block again: the whole file comes back in one call.
    #expect(try opened.handle.readToEnd() == Data("abc".utf8))
  }

  @Test func testOpenRegularFileRejectsDirectory() throws {
    let directory = try Self.makeDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    #expect(IncomingFilesPlugin.openRegularFile(at: directory) == nil)
  }

  @Test func testOpenRegularFileRejectsMissingFile() {
    #expect(IncomingFilesPlugin.openRegularFile(at: URL(fileURLWithPath: "/nonexistent/folio")) == nil)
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

  @available(iOS 16.0, *)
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

  @available(iOS 16.0, *)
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
    #expect(bitmap.width == 400 && bitmap.height == 200)
    #expect(Self.isRed(bitmap.pixel(x: 5, y: 5)))
    #expect(Self.isRed(bitmap.pixel(x: 75, y: 75)))
    #expect(Self.isWhite(bitmap.pixel(x: 85, y: 85)))
    #expect(Self.isWhite(bitmap.pixel(x: 395, y: 195)))
  }

  @Test func testRenderRegionPNGLeavesOutWhatIsOutside() throws {
    let bitmap = try Self.decode(
      PdfPlugin.renderRegionPNG(
        page: try Self.makePage(), pageWidth: 800,
        region: CGRect(x: 0.5, y: 0, width: 0.5, height: 0.5)))
    #expect(Self.isWhite(bitmap.pixel(x: 5, y: 5)))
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
    #expect(bitmap.width == 200 && bitmap.height == 200)
    #expect(Self.isRed(bitmap.pixel(x: 195, y: 5)))
    #expect(Self.isWhite(bitmap.pixel(x: 5, y: 5)))
    #expect(Self.isWhite(bitmap.pixel(x: 195, y: 195)))
  }

  private static func makePage() throws -> PDFPage {
    let data = NSMutableData()
    var box = CGRect(x: 0, y: 0, width: 200, height: 100)
    let consumer = try #require(CGDataConsumer(data: data))
    let context = try #require(CGContext(consumer: consumer, mediaBox: &box, nil))
    context.beginPDFPage(nil)
    context.setFillColor(UIColor.white.cgColor)
    context.fill(box)
    context.setFillColor(UIColor.red.cgColor)
    context.fill(CGRect(x: 0, y: 80, width: 20, height: 20))
    context.endPDFPage()
    context.closePDF()
    let document = try #require(PDFDocument(data: data as Data))
    return try #require(document.page(at: 0))
  }

  /// A decoded PNG as raw RGBA bytes, top-left origin.
  private struct Pixels {
    let width: Int
    let height: Int
    let data: [UInt8]

    func pixel(x: Int, y: Int) -> (r: Double, g: Double, b: Double) {
      let i = (y * width + x) * 4
      return (Double(data[i]) / 255, Double(data[i + 1]) / 255, Double(data[i + 2]) / 255)
    }
  }

  private static func decode(_ png: Data?) throws -> Pixels {
    let data = try #require(png)
    let image = try #require(UIImage(data: data)?.cgImage)
    let w = image.width
    let h = image.height
    var bytes = [UInt8](repeating: 0, count: w * h * 4)
    let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
      guard
        let context = CGContext(
          data: buffer.baseAddress, width: w, height: h, bitsPerComponent: 8,
          bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(),
          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
      else { return false }
      context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
      return true
    }
    #expect(drawn)
    return Pixels(width: w, height: h, data: bytes)
  }

  private static func isRed(_ c: (r: Double, g: Double, b: Double)) -> Bool {
    c.r > 0.9 && c.g < 0.25 && c.b < 0.1
  }

  private static func isWhite(_ c: (r: Double, g: Double, b: Double)) -> Bool {
    c.r > 0.95 && c.g > 0.95 && c.b > 0.95
  }

  private static func makeDirectory() throws -> URL {
    let directory = FileManager.default.temporaryDirectory
      .appendingPathComponent("folio-test-" + UUID().uuidString)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    return directory
  }
}
