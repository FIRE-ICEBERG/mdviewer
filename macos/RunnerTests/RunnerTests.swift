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
