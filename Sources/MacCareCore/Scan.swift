import CryptoKit
import Foundation
import ImageIO

public enum ScanMode: String, CaseIterable, Identifiable, Sendable {
    case overview = "Smart Scan"
    case space = "Space Lens"
    case artifacts = "Artifacts"
    case large = "Large Files"
    case duplicates = "Duplicates"
    case images = "Similar Images"
    public var id: Self { self }
}

public enum Classification: String, Sendable {
    case safe = "Safe", review = "Review", protected = "Protected", unknown = "Unknown"
}

public struct Finding: Identifiable, Sendable {
    public let entry: Entry
    public let classification: Classification
    public let reason: String
    public let scanner: ScanMode
    public let group: Int?
    public var id: String { entry.path }
}

public struct DirectoryUsage: Identifiable, Sendable {
    public let id: String
    public internal(set) var logical: Int64 = 0
    public internal(set) var allocated: Int64 = 0
    public internal(set) var missingAllocated = 0
}

public struct Summary: Sendable {
    public let mode: ScanMode
    fileprivate var contentByteLimit: Int64 = 1_073_741_824
    public internal(set) var directories: [DirectoryUsage] = []
    public internal(set) var findings: [Finding] = []
    public internal(set) var visited = 0
    public internal(set) var skipped = 0
    public internal(set) var errors = 0
    public internal(set) var logical: Int64 = 0
    public internal(set) var allocated: Int64 = 0
    public internal(set) var missingAllocated = 0
    public internal(set) var resultLimitReached = false
    public internal(set) var bytesRead: Int64 = 0
    public internal(set) var issues: [String] = []
    public internal(set) var partial = false
    public internal(set) var cancelled = false
    public internal(set) var failed = false
}

enum Policy {
    static func artifactReason(for entry: Entry) -> String? {
        let components = entry.path.split(separator: "/").map { $0.lowercased() }
        guard let name = components.last else { return nil }
        let ext = (name as NSString).pathExtension
        if components.dropLast().contains("deriveddata"), ["o", "pcm", "swiftmodule"].contains(ext) {
            return "Build artifact extension inside a DerivedData directory. Ownership and build activity are unverified."
        }
        if ext == "log", components.dropLast().contains("logs") {
            return "Log extension inside a Logs directory. Retention and active writers are unverified."
        }
        if ["tmp", "temp"].contains(ext), components.dropLast().contains(where: { ["tmp", "temp"].contains($0) }) {
            return "Temporary extension inside a temporary directory. Application ownership is unverified."
        }
        return nil
    }

    static func assess(_ entry: Entry, reason: String, mode: ScanMode, group: Int? = nil) -> Finding {
        let protected = Protection.containsProtectedData(entry)
        let classification: Classification = protected ? .protected : (mode == .artifacts ? .unknown : .review)
        return Finding(entry: entry, classification: classification,
                       reason: protected ? "Protected location, database, or link count. \(reason)" : reason,
                       scanner: mode, group: group)
    }
}

public enum ScanEngine {
    private struct MountedFileID: Hashable {
        let mount: MountID
        let file: FileID
    }

    /// Run off the main actor. A caller owns one task and cancels it to stop the scan.
    public static func scan(root: URL, mode: ScanMode, maxEntries: Int = 500_000,
                            progress: (Int) -> Void = { _ in }) -> Summary {
        scan(roots: [root], mode: mode, maxEntries: maxEntries, progress: progress)
    }

    public static func scan(roots: [URL], mode: ScanMode, maxEntries: Int = 500_000,
                            progress: (Int) -> Void = { _ in }) -> Summary {
        scan(roots: roots, mode: mode, maxEntries: maxEntries, progress: progress,
             onCheckpoint: { _ in })
    }

    static func scan(roots: [URL], mode: ScanMode, maxEntries: Int = 500_000,
                     contentByteLimit: Int64 = 1_073_741_824, progress: (Int) -> Void = { _ in },
                     onCheckpoint: @escaping (ScanCheckpoint) -> Void) -> Summary {
        let maxEntries = min(500_000, max(1, maxEntries))
        let maxResults = 500
        let maxCandidates = 4_000
        var summary = Summary(mode: mode, contentByteLimit: max(0, contentByteLimit))
        var directories: [String: DirectoryUsage] = [:]
        var linked = Set<MountedFileID>()
        var candidates: [Entry] = []
        var candidateBytes = 0
        var omitted = false
        var scopes: [(url: URL, filesystem: Filesystem)] = []
        func issue(_ path: String, _ reason: String, _ error: Bool) {
            if error { summary.errors += 1; summary.partial = true } else { summary.skipped += 1 }
            if summary.issues.count < 16 { summary.issues.append(path.isEmpty ? reason : "\(path): \(reason)") }
        }

        var lostScope = false
        var completedScopes = 0
        do {
            try Task.checkCancellation()
            guard !roots.isEmpty, mode == .overview || roots.count == 1 else { throw FilesystemError.invalidRoot }
            if roots.count > 8 { issue("", "Only the first eight selected roots were scanned", true) }
            var bound: [(url: URL, filesystem: Filesystem)] = []
            for root in roots.prefix(8) {
                do { bound.append((root, try Filesystem(root: root, onCheckpoint: onCheckpoint))) }
                catch { issue(root.path, error.localizedDescription, true) }
            }
            for item in bound.sorted(by: { $0.filesystem.scopeDepth < $1.filesystem.scopeDepth }) {
                if !scopes.contains(where: { $0.filesystem.covers(item.filesystem) }) { scopes.append(item) }
            }
            summary.failed = scopes.isEmpty
            var lastUpdate = ContinuousClock.now
            for (root, filesystem) in scopes {
                do {
                    try filesystem.walk { entry in
                        if entry.links == 1 || linked.insert(MountedFileID(mount: entry.mount, file: entry.id)).inserted {
                            guard linked.count <= 20_000 else { throw FilesystemError.limit }
                            summary.logical = saturatingAdd(summary.logical, entry.logical)
                            if let bytes = entry.allocated {
                                summary.allocated = saturatingAdd(summary.allocated, bytes)
                            } else {
                                summary.missingAllocated += 1
                            }
                            if mode == .space {
                                let folder = entry.components.count == 1 ? "." : entry.components[0]
                                let key = directories[folder] != nil || directories.count < 500 ? folder : ""
                                var usage = directories[key] ?? DirectoryUsage(id: key)
                                usage.logical = saturatingAdd(usage.logical, entry.logical)
                                if let bytes = entry.allocated { usage.allocated = saturatingAdd(usage.allocated, bytes) }
                                else { usage.missingAllocated += 1 }
                                directories[key] = usage
                            }
                        }
                        switch mode {
                        case .overview, .large, .artifacts:
                            let reason: String
                            switch mode {
                            case .large:
                                guard entry.logical >= 50 * 1_024 * 1_024 else { return }
                                reason = "Logical size is at least 50 MiB."
                            case .artifacts:
                                guard let evidence = Policy.artifactReason(for: entry) else { return }
                                reason = evidence
                            default:
                                reason = Policy.artifactReason(for: entry) ?? (entry.logical >= 50 * 1_024 * 1_024
                                    ? "Logical size is at least 50 MiB." : "Observed regular file.")
                            }
                            let value = Policy.assess(entry, reason: reason, mode: mode)
                            if summary.findings.count < maxResults {
                                summary.findings.append(value)
                                if summary.findings.count == maxResults { summary.findings.sort(by: larger) }
                            } else {
                                summary.resultLimitReached = true
                                if let last = summary.findings.last, larger(value, last) {
                                    summary.findings.removeLast()
                                    let index = summary.findings.firstIndex { larger(value, $0) } ?? summary.findings.endIndex
                                    summary.findings.insert(value, at: index)
                                }
                            }
                        case .space:
                            break
                        case .duplicates, .images:
                            guard Policy.assess(entry, reason: "", mode: mode).classification != .protected,
                                  entry.links == 1, entry.logical > 0 else { return }
                            let ext = (entry.path as NSString).pathExtension.lowercased()
                            if mode == .images {
                                guard ["jpeg", "jpg", "png", "heic", "tif", "tiff"].contains(ext) else { return }
                                guard entry.logical <= 32 * 1_024 * 1_024 else {
                                    issue(entry.path, "Encoded image exceeds the 32 MiB limit", true)
                                    return
                                }
                            }
                            let cost = entry.path.utf8.count * 2 + entry.components.count * 48 + 512
                            if candidates.count < (mode == .images ? 300 : maxCandidates),
                               candidateBytes + cost <= 8 * 1_024 * 1_024 {
                                candidates.append(entry)
                                candidateBytes += cost
                            } else { omitted = true }
                        }
                    } issue: { path, reason, error in
                        issue(path, reason, error)
                    } visited: {
                        guard summary.visited < maxEntries else { throw FilesystemError.limit }
                        summary.visited += 1
                        let now = ContinuousClock.now
                        if now - lastUpdate >= .milliseconds(200) {
                            progress(summary.visited)
                            lastUpdate = now
                        }
                    }
                    if omitted { issue(root.path, "Candidate limit reached", true) }
                    if mode == .duplicates || mode == .images {
                        if mode == .duplicates {
                            try duplicateGroups(candidates, fs: filesystem, summary: &summary)
                        } else {
                            try imageGroups(candidates, fs: filesystem, summary: &summary)
                        }
                        try filesystem.validateRoot()
                    }
                    completedScopes += 1
                } catch let error as FilesystemError where error != .limit && error != .scopeChanged {
                    issue(root.path, error.localizedDescription, true)
                    do { try filesystem.validateRoot() }
                    catch { throw FilesystemError.scopeChanged }
                }
            }
            if completedScopes == 0 && summary.visited == 0 { summary.failed = true }
        } catch is CancellationError {
            summary.cancelled = true
            summary.partial = true
        } catch {
            issue("", error.localizedDescription, true)
            summary.failed = summary.visited == 0 && error as? FilesystemError != .limit
            lostScope = error as? FilesystemError == .scopeChanged
        }
        for scope in scopes {
            do { try scope.filesystem.validateTraversal() }
            catch {
                issue(scope.url.path, "Directory scope could not be revalidated: \(error.localizedDescription)", true)
                lostScope = true
            }
        }
        if lostScope {
            summary.findings = []
            summary.resultLimitReached = false
            directories = [:]
            summary.logical = 0
            summary.allocated = 0
            summary.missingAllocated = 0
            issue("", "Observations discarded because directory scope changed", true)
            summary.failed = true
        }
        if mode == .overview || mode == .large || mode == .artifacts { summary.findings.sort(by: larger) }
        summary.directories = directories.values.sorted {
            $0.allocated == $1.allocated ? $0.id < $1.id : $0.allocated > $1.allocated
        }
        progress(summary.visited)
        return summary
    }

    private static func larger(_ lhs: Finding, _ rhs: Finding) -> Bool {
        lhs.entry.logical > rhs.entry.logical ||
        (lhs.entry.logical == rhs.entry.logical && lhs.entry.path < rhs.entry.path)
    }

    private static func saturatingAdd(_ lhs: Int64, _ rhs: Int64) -> Int64 {
        let (sum, overflow) = lhs.addingReportingOverflow(rhs)
        return overflow ? .max : sum
    }

    static func record(_ error: Error, entry: Entry, summary: inout Summary) throws {
        if error is CancellationError { throw error }
        if let filesystemError = error as? FilesystemError,
           filesystemError == .limit || filesystemError == .scopeChanged { throw error }
        summary.errors += 1
        summary.partial = true
        if summary.issues.count < 16 {
            summary.issues.append("\(entry.path): \(error.localizedDescription)")
        }
    }

    private static func appendGroup(_ entries: [Entry], mode: ScanMode, reason: String,
                                    number: Int, summary: inout Summary) throws {
        try Task.checkCancellation()
        guard summary.findings.count + entries.count <= 500 else {
            summary.resultLimitReached = true
            throw FilesystemError.limit
        }
        summary.findings += entries.map { Policy.assess($0, reason: reason, mode: mode, group: number) }
    }

    private static func readChunk(_ handle: FileHandle, count: Int, fs: Filesystem, summary: inout Summary) throws -> Data {
        try fs.checkpoint(.contentRead)
        guard Int64(count) <= summary.contentByteLimit - summary.bytesRead else { throw FilesystemError.limit }
        let data = try autoreleasepool { try handle.read(upToCount: count) ?? Data() }
        summary.bytesRead += Int64(data.count)
        return data
    }

    private static func digest(_ entry: Entry, partial: Bool, fs: Filesystem,
                               summary: inout Summary) throws -> SHA256.Digest {
        try fs.withVerifiedRead(entry) { handle in
            var hash = SHA256()
            if partial, entry.logical > 131_072 {
                hash.update(data: try readChunk(handle, count: 65_536, fs: fs, summary: &summary))
                try handle.seek(toOffset: UInt64(entry.logical - 65_536))
                hash.update(data: try readChunk(handle, count: 65_536, fs: fs, summary: &summary))
            } else {
                while true {
                    let chunk = try readChunk(handle, count: 262_144, fs: fs, summary: &summary)
                    if chunk.isEmpty { break }
                    hash.update(data: chunk)
                }
            }
            return hash.finalize()
        }
    }

    private static func equal(_ a: Entry, _ b: Entry, fs: Filesystem, summary: inout Summary) throws -> Bool {
        try fs.withVerifiedRead(a) { lhs in
            try fs.withVerifiedRead(b) { rhs in
                while true {
                    let first = try readChunk(lhs, count: 262_144, fs: fs, summary: &summary)
                    let second = try readChunk(rhs, count: 262_144, fs: fs, summary: &summary)
                    if first != second { return false }
                    if first.isEmpty { return true }
                }
            }
        }
    }

    private static func duplicateGroups(_ entries: [Entry], fs: Filesystem, summary: inout Summary) throws {
        var group = 0
        for bucket in Dictionary(grouping: entries, by: \.logical).sorted(by: { $0.key < $1.key })
            where bucket.value.count > 1 {
            var partial: [SHA256.Digest: [Entry]] = [:]
            for entry in bucket.value {
                do {
                    let hash = try digest(entry, partial: true, fs: fs, summary: &summary)
                    partial[hash, default: []].append(entry)
                } catch { try record(error, entry: entry, summary: &summary) }
            }
            for (partialHash, members) in partial where members.count > 1 {
                var full: [SHA256.Digest: [Entry]] = [:]
                for entry in members {
                    do {
                        let hash = entry.logical <= 131_072 ? partialHash
                            : try digest(entry, partial: false, fs: fs, summary: &summary)
                        full[hash, default: []].append(entry)
                    } catch { try record(error, entry: entry, summary: &summary) }
                }
                for matches in full.values where matches.count > 1 {
                    var verified: [[Entry]] = []
                    for entry in matches {
                        do {
                            var found = false
                            for index in verified.indices {
                                if try equal(verified[index][0], entry, fs: fs, summary: &summary) {
                                    verified[index].append(entry)
                                    found = true
                                    break
                                }
                            }
                            if !found { verified.append([entry]) }
                        } catch { try record(error, entry: entry, summary: &summary) }
                    }
                    for set in verified where set.count > 1 {
                        var current: [Entry] = []
                        for entry in set {
                            do {
                                try fs.withVerifiedRead(entry) { _ in }
                                current.append(entry)
                            } catch { try record(error, entry: entry, summary: &summary) }
                        }
                        guard current.count > 1, current.first?.id == set.first?.id else { continue }
                        group += 1
                        try appendGroup(current, mode: .duplicates,
                                        reason: "Data fork matched by byte comparison. Review metadata separately.",
                                        number: group, summary: &summary)
                    }
                }
            }
        }
    }

    private enum ImageScanError: Error, LocalizedError {
        case pixelLimit

        var errorDescription: String? { "Image exceeds the 40 megapixel limit" }
    }

    private struct ImageSignature {
        let entry: Entry
        let hash: UInt64
        let ratio: Double
        let mean: Int
        let contrast: Int
    }

    private static func imageGroups(_ entries: [Entry], fs: Filesystem, summary: inout Summary) throws {
        var signatures: [ImageSignature] = []
        for entry in entries {
            do {
                let result = try autoreleasepool {
                    try fs.withVerifiedRead(entry) { handle -> ImageSignature? in
                        var bytes = Data()
                        while true {
                            let chunk = try readChunk(handle, count: 262_144, fs: fs, summary: &summary)
                            if chunk.isEmpty { break }
                            guard bytes.count + chunk.count <= 32 * 1_024 * 1_024 else { throw FilesystemError.limit }
                            bytes.append(chunk)
                        }
                        let options = [kCGImageSourceShouldCache: false] as CFDictionary
                        guard let source = CGImageSourceCreateWithData(bytes as CFData, options),
                              let type = CGImageSourceGetType(source) as String?,
                              ["public.jpeg", "public.png", "public.heic", "public.tiff"].contains(type),
                              CGImageSourceGetCount(source) == 1,
                              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, options) as? [CFString: Any],
                              let width = props[kCGImagePropertyPixelWidth] as? Int,
                              let height = props[kCGImagePropertyPixelHeight] as? Int,
                              width > 0, height > 0 else { return nil }
                        guard width <= 40_000_000 / height else {
                            throw ImageScanError.pixelLimit
                        }
                        let thumbnailOptions = [
                            kCGImageSourceCreateThumbnailFromImageAlways: true,
                            kCGImageSourceCreateThumbnailWithTransform: true,
                            kCGImageSourceThumbnailMaxPixelSize: 256
                        ] as CFDictionary
                        try fs.checkpoint(.beforeImageDecode)
                        let decoded = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbnailOptions)
                        try fs.checkpoint(.afterImageDecode)
                        guard let thumbnail = decoded,
                              let context = CGContext(data: nil, width: 9, height: 8, bitsPerComponent: 8,
                                                      bytesPerRow: 9, space: CGColorSpaceCreateDeviceGray(),
                                                      bitmapInfo: CGImageAlphaInfo.none.rawValue),
                              let data = context.data else { return nil }
                        context.draw(thumbnail, in: CGRect(x: 0, y: 0, width: 9, height: 8))
                        let pixels = data.bindMemory(to: UInt8.self, capacity: 72)
                        var hash: UInt64 = 0
                        for row in 0..<8 {
                            for column in 0..<8 {
                                hash <<= 1
                                if pixels[row * 9 + column] > pixels[row * 9 + column + 1] { hash |= 1 }
                            }
                        }
                        let values = UnsafeBufferPointer(start: pixels, count: 72)
                        let mean = values.reduce(0) { $0 + Int($1) } / values.count
                        let contrast = values.reduce(0) { $0 + abs(Int($1) - mean) } / values.count
                        return ImageSignature(entry: entry, hash: hash,
                                              ratio: Double(thumbnail.width) / Double(thumbnail.height),
                                              mean: mean, contrast: contrast)
                    }
                }
                if let result { signatures.append(result) } else { summary.skipped += 1 }
            } catch { try record(error, entry: entry, summary: &summary) }
        }
        var used = Set<FileID>()
        var group = 0
        for seed in signatures where !used.contains(seed.entry.id) {
            try Task.checkCancellation()
            let matches = signatures.filter {
                $0.entry.id != seed.entry.id && !used.contains($0.entry.id) &&
                abs(log($0.ratio / seed.ratio)) <= 0.10 && ($0.hash ^ seed.hash).nonzeroBitCount <= 5 &&
                abs($0.mean - seed.mean) <= 18 && abs($0.contrast - seed.contrast) <= 15
            }
            guard !matches.isEmpty else { continue }
            let entries = [seed.entry] + matches.map(\.entry)
            for entry in entries { used.insert(entry.id) }
            group += 1
            try appendGroup(entries, mode: .images, reason: "Thumbnail structure resembles the group reference.",
                            number: group, summary: &summary)
        }
    }
}
