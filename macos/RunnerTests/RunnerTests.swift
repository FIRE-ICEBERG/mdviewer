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

  private static func makeSource(bytes: Int) throws -> (URL, URL, URL) {
    let directory = FileManager.default.temporaryDirectory
      .appendingPathComponent("folio-test-" + UUID().uuidString)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let input = directory.appendingPathComponent("in")
    try Data(repeating: 0x61, count: bytes).write(to: input)
    return (input, directory.appendingPathComponent("document"), directory)
  }
}
