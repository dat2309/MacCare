import Darwin
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest
@testable import MacCareCore

final class ScanTests: XCTestCase {
    private func fixture(_ body: (URL) throws -> Void) throws {
        let base = URL(fileURLWithPath: "/private/tmp", isDirectory: true)
        let root = base.appendingPathComponent("MacCareTests-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        // Preserve fixtures, including when the assertion fails.
        print("MacCare fixture: \(root.path)")
        try body(root)
    }

    func testWalkSkipsLinksPackagesAndCountsHardLinkOnce() throws {
        try fixture { root in
            let file = root.appendingPathComponent("one")
            try Data([1, 2, 3]).write(to: file)
            XCTAssertEqual(link(file.path, root.appendingPathComponent("two").path), 0)
            try FileManager.default.createSymbolicLink(at: root.appendingPathComponent("cycle"),
                                                       withDestinationURL: root)
            let package = root.appendingPathComponent("Test.app")
            try FileManager.default.createDirectory(at: package, withIntermediateDirectories: false)
            try Data([0]).write(to: package.appendingPathComponent("hidden"))
            let report = ScanEngine.scan(root: root, mode: .overview)
            XCTAssertFalse(report.partial)
            XCTAssertEqual(report.logical, 3)
            XCTAssertEqual(report.findings.count, 2)
            XCTAssertTrue(report.findings.allSatisfy { $0.classification == .protected })
            XCTAssertEqual(report.skipped, 2)
        }
    }

    func testDuplicateRequiresByteEquality() throws {
        try fixture { root in
            let data = Data(repeating: 4, count: 140_000)
            var different = data
            different[70_000] = 5
            try data.write(to: root.appendingPathComponent("one"))
            try data.write(to: root.appendingPathComponent("two"))
            try different.write(to: root.appendingPathComponent("three"))
            let report = ScanEngine.scan(root: root, mode: .duplicates)
            XCTAssertFalse(report.partial, report.issues.joined(separator: "\n"))
            XCTAssertEqual(report.findings.count, 2)
            XCTAssertEqual(Set(report.findings.compactMap(\.group)).count, 1)
            XCTAssertFalse(report.findings.contains { $0.entry.path.hasSuffix("/three") })
            XCTAssertGreaterThan(report.bytesRead, 0)
        }
    }

    func testVerifiedReadRejectsChangedFileAndAncestor() throws {
        try fixture { root in
            let child = root.appendingPathComponent("child")
            try FileManager.default.createDirectory(at: child, withIntermediateDirectories: false)
            let file = child.appendingPathComponent("file")
            try Data([1]).write(to: file)
            let fs = try Filesystem(root: root)
            var entries: [Entry] = []
            try fs.walk(visit: { entries.append($0) }, issue: { _, _, _ in }, visited: {})
            let entry = try XCTUnwrap(entries.first)
            XCTAssertThrowsError(try fs.withVerifiedRead(entry) { _ in
                let writer = try FileHandle(forWritingTo: file)
                defer { try? writer.close() }
                try writer.seekToEnd()
                try writer.write(contentsOf: Data([2]))
            })
            let moved = root.appendingPathComponent("moved")
            try FileManager.default.moveItem(at: child, to: moved)
            try FileManager.default.createSymbolicLink(at: child, withDestinationURL: moved)
            XCTAssertThrowsError(try fs.withVerifiedRead(entry) { _ in XCTFail("Read raced path") })
        }
    }

    func testRootReplacementAndSymlinkRootRejected() throws {
        try fixture { parent in
            let root = parent.appendingPathComponent("root")
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
            let fs = try Filesystem(root: root)
            let moved = parent.appendingPathComponent("old")
            try FileManager.default.moveItem(at: root, to: moved)
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
            XCTAssertThrowsError(try fs.validateRoot())
            let symlink = parent.appendingPathComponent("link")
            try FileManager.default.createSymbolicLink(at: symlink, withDestinationURL: root)
            XCTAssertTrue(ScanEngine.scan(root: symlink, mode: .overview).failed)
        }
    }

    func testEntryLimitIsPartialAndKeepsResults() throws {
        try fixture { root in
            for index in 0..<3 { try Data([2]).write(to: root.appendingPathComponent("\(index)")) }
            let report = ScanEngine.scan(root: root, mode: .overview, maxEntries: 2)
            XCTAssertTrue(report.partial)
            XCTAssertFalse(report.failed)
            XCTAssertEqual(report.visited, 2)
            XCTAssertEqual(report.findings.count, 2)
        }
    }

    func testCancellationBeforeScan() async {
        let (stream, continuation) = AsyncStream<Void>.makeStream()
        let task = Task {
            for await _ in stream { break }
            return ScanEngine.scan(root: URL(fileURLWithPath: "/unreachable"), mode: .overview)
        }
        task.cancel()
        continuation.finish()
        let report = await task.value
        XCTAssertTrue(report.cancelled)
        XCTAssertTrue(report.partial)
        XCTAssertFalse(report.failed)
        XCTAssertEqual(report.visited, 0)
    }

    func testSpaceLensAndSparseFile() throws {
        try fixture { root in
            let folder = root.appendingPathComponent("folder")
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
            let file = folder.appendingPathComponent("sparse")
            XCTAssertTrue(FileManager.default.createFile(atPath: file.path, contents: nil))
            let handle = try FileHandle(forWritingTo: file)
            try handle.seek(toOffset: 64 * 1_024 * 1_024 - 1)
            try handle.write(contentsOf: Data([1]))
            try handle.close()
            let report = ScanEngine.scan(root: root, mode: .space)
            XCTAssertFalse(report.partial)
            XCTAssertEqual(report.logical, 64 * 1_024 * 1_024)
            XCTAssertLessThan(report.allocated, report.logical)
            XCTAssertEqual(report.directories.first?.logical, report.logical)
        }
    }

    func testArtifactEvidenceAndPreviewInvalidation() throws {
        try fixture { root in
            let logs = root.appendingPathComponent("Logs")
            try FileManager.default.createDirectory(at: logs, withIntermediateDirectories: false)
            let file = logs.appendingPathComponent("run.log")
            try Data([1]).write(to: file)
            try Data([2]).write(to: root.appendingPathComponent("unrelated.log"))
            let report = ScanEngine.scan(root: root, mode: .artifacts)
            XCTAssertEqual(report.findings.count, 1)
            let finding = try XCTUnwrap(report.findings.first)
            XCTAssertEqual(finding.classification, .review)
            XCTAssertEqual(ReviewEngine.preview(root: root, finding: finding).status, .verified)
            let handle = try FileHandle(forWritingTo: file)
            try handle.seekToEnd()
            try handle.write(contentsOf: Data([2]))
            try handle.close()
            XCTAssertEqual(ReviewEngine.preview(root: root, finding: finding).status, .stale)
        }
    }

    func testImageGroupingAndInvalidInput() throws {
        try fixture { root in
            let context = try XCTUnwrap(CGContext(data: nil, width: 16, height: 16, bitsPerComponent: 8,
                bytesPerRow: 16, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0))
            context.setFillColor(gray: 0.25, alpha: 1)
            context.fill(CGRect(x: 0, y: 0, width: 16, height: 16))
            let image = try XCTUnwrap(context.makeImage())
            for name in ["one.png", "two.png"] {
                let url = root.appendingPathComponent(name)
                let destination = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL,
                    UTType.png.identifier as CFString, 1, nil))
                CGImageDestinationAddImage(destination, image, nil)
                XCTAssertTrue(CGImageDestinationFinalize(destination))
            }
            try Data([0]).write(to: root.appendingPathComponent("invalid.png"))
            let report = ScanEngine.scan(root: root, mode: .images)
            XCTAssertFalse(report.partial)
            XCTAssertEqual(report.skipped, 1)
            XCTAssertEqual(report.findings.count, 2)
            XCTAssertTrue(report.findings.allSatisfy { $0.classification == .review })
        }
    }

    func testWalkAbortsWhenBoundChildIsRenamed() throws {
        try fixture { root in
            let child = root.appendingPathComponent("child")
            try FileManager.default.createDirectory(at: child, withIntermediateDirectories: false)
            try Data([1]).write(to: child.appendingPathComponent("file"))
            let fs = try Filesystem(root: root)
            XCTAssertThrowsError(try fs.walk(visit: { _ in
                try FileManager.default.moveItem(at: child, to: root.appendingPathComponent("preserved"))
            }, issue: { _, _, _ in }, visited: {})) { error in
                XCTAssertEqual(error as? FilesystemError, .scopeChanged)
            }
        }
    }


    func testPermissionDeniedPreservesOtherResults() throws {
        try fixture { root in
            let denied = root.appendingPathComponent("denied")
            try FileManager.default.createDirectory(at: denied, withIntermediateDirectories: false)
            try Data([1]).write(to: denied.appendingPathComponent("inaccessible"))
            try Data([2]).write(to: root.appendingPathComponent("visible"))
            guard geteuid() != 0 else { throw XCTSkip("POSIX permissions cannot be tested as root") }
            XCTAssertEqual(chmod(denied.path, 0), 0)
            defer { XCTAssertEqual(chmod(denied.path, 0o700), 0) }
            let report = ScanEngine.scan(root: root, mode: .overview)
            XCTAssertTrue(report.partial)
            XCTAssertFalse(report.failed)
            XCTAssertEqual(report.errors, 1)
            XCTAssertEqual(report.findings.map { ($0.entry.path as NSString).lastPathComponent }, ["visible"])
        }
    }

    func testAPFSCloneKeepsDistinctIdentity() throws {
        try fixture { root in
            let original = root.appendingPathComponent("original")
            let copy = root.appendingPathComponent("clone")
            try Data(repeating: 5, count: 20_000).write(to: original)
            guard clonefile(original.path, copy.path, 0) == 0 else {
                throw XCTSkip("Fixture volume does not support clonefile: \(errno)")
            }
            let report = ScanEngine.scan(root: root, mode: .overview)
            XCTAssertEqual(report.logical, 40_000)
            XCTAssertEqual(Set(report.findings.map(\.entry.id)).count, 2)
        }
    }


    func testSmartScanDeduplicatesNestedRootsAndHardLinksAcrossSiblings() throws {
        try fixture { root in
            let left = root.appendingPathComponent("left")
            let right = root.appendingPathComponent("right")
            let nested = left.appendingPathComponent("nested")
            try FileManager.default.createDirectory(at: nested, withIntermediateDirectories: true)
            try FileManager.default.createDirectory(at: right, withIntermediateDirectories: false)
            let original = nested.appendingPathComponent("first")
            try Data([1, 2, 3]).write(to: original)
            XCTAssertEqual(link(original.path, right.appendingPathComponent("alias").path), 0)
            let result = ScanEngine.scan(roots: [nested, right, left, left], mode: .overview)
            XCTAssertFalse(result.partial)
            XCTAssertEqual(result.visited, 3)
            XCTAssertEqual(result.findings.count, 2)
            XCTAssertEqual(result.logical, 3)
        }
    }

    func testSmartScanKeepsReadableScopeWhenAnotherIsUnavailable() throws {
        try fixture { root in
            try Data([1]).write(to: root.appendingPathComponent("file"))
            let report = ScanEngine.scan(roots: [root.appendingPathComponent("missing"), root], mode: .overview)
            XCTAssertTrue(report.partial)
            XCTAssertFalse(report.failed)
            XCTAssertEqual(report.findings.count, 1)
        }
    }


    func testPreviewRejectsReplacementRootEvenWithSameChildIdentity() throws {
        try fixture { parent in
            let root = parent.appendingPathComponent("root")
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
            try Data([1]).write(to: root.appendingPathComponent("file"))
            let original = ScanEngine.scan(root: root, mode: .overview)
            let finding = try XCTUnwrap(original.findings.first)
            let preserved = parent.appendingPathComponent("preserved")
            try FileManager.default.moveItem(at: root, to: preserved)
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
            try FileManager.default.moveItem(at: preserved.appendingPathComponent("file"),
                                             to: root.appendingPathComponent("file"))
            XCTAssertEqual(ReviewEngine.preview(root: root, finding: finding).status, .stale)
        }
    }

}
