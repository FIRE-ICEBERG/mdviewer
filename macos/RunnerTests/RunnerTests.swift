import Cocoa
import FlutterMacOS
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

}
