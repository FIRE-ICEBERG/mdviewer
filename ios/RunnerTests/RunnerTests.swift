import Flutter
import Foundation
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

  private static func makeDirectory() throws -> URL {
    let directory = FileManager.default.temporaryDirectory
      .appendingPathComponent("folio-test-" + UUID().uuidString)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    return directory
  }
}
