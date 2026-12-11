import Darwin
import Foundation
import UniformTypeIdentifiers

public struct FileID: Hashable, Sendable {
    public let device: Int32
    public let inode: UInt64

    init(_ value: stat) {
        device = value.st_dev
        inode = value.st_ino
    }
}

public struct Entry: Sendable {
    public let path: String
    public let root: URL
    public let id: FileID
    public let logical: Int64
    public let allocated: Int64?
    public let links: UInt16
    public let modified: Date
    let components: [String]
    let stamp: Stamp
    let parents: [DirectoryStamp]
    let rootBinding: [FileID]
    let mount: MountID

    init(root: URL, components: [String], parents: [DirectoryStamp],
         rootBinding: [FileID], mount: MountID, metadata: stat) {
        self.root = root
        self.components = components
        self.parents = parents
        self.rootBinding = rootBinding
        self.mount = mount
        self.stamp = Stamp(metadata)
        self.path = root.appendingPathComponent(components.joined(separator: "/")).path
        self.id = stamp.id
        self.logical = max(0, metadata.st_size)
        let (bytes, overflow) = Int64(metadata.st_blocks).multipliedReportingOverflow(by: 512)
        self.allocated = overflow || bytes < 0 ? nil : bytes
        self.links = metadata.st_nlink
        self.modified = Date(timeIntervalSince1970: Double(metadata.st_mtimespec.tv_sec)
                            + Double(metadata.st_mtimespec.tv_nsec) / 1e9)
    }
}

struct DirectoryStamp: Equatable, Sendable {
    let id: FileID
    let seconds: Int
    let nanoseconds: Int
    let flags: UInt32

    init(_ metadata: stat) {
        id = FileID(metadata)
        seconds = metadata.st_ctimespec.tv_sec
        nanoseconds = metadata.st_ctimespec.tv_nsec
        flags = metadata.st_flags
    }
}

struct Stamp: Equatable, Sendable {
    let id: FileID
    let mode: UInt16
    let size: Int64
    let links: UInt16
    let flags: UInt32
    let times: [Int]

    init(_ value: stat) {
        id = FileID(value)
        mode = value.st_mode
        size = value.st_size
        links = value.st_nlink
        flags = value.st_flags
        times = [value.st_mtimespec.tv_sec, value.st_mtimespec.tv_nsec,
                 value.st_ctimespec.tv_sec, value.st_ctimespec.tv_nsec,
                 value.st_birthtimespec.tv_sec, value.st_birthtimespec.tv_nsec]
    }
}

public enum FilesystemError: Error, LocalizedError, Equatable {
    case invalidRoot, boundary, changed, scopeChanged, limit, system(Int32)

    public var errorDescription: String? {
        switch self {
        case .invalidRoot: return "Select a directory using its physical path."
        case .boundary: return "The entry is outside the verified filesystem scope."
        case .changed: return "The file or its directory changed during the scan."
        case .scopeChanged: return "The directory binding changed during the scan."
        case .limit: return "A scan resource limit was reached."
        case let .system(code): return String(cString: strerror(code))
        }
    }
}

struct MountID: Hashable, Sendable {
    let first: Int32
    let second: Int32

    init(_ fd: Int32) throws {
        var info = statfs()
        guard fstatfs(fd, &info) == 0 else { throw FilesystemError.system(errno) }
        (first, second) = info.f_fsid.val
    }
}

enum ScanCheckpoint {
    case traversal, contentRead, beforeImageDecode, afterImageDecode
}

final class Filesystem {
    private let root: URL
    private let onCheckpoint: (ScanCheckpoint) -> Void
    private let absolute: [String]
    private let anchors: [FileID]
    private let rootFD: Int32
    private let mount: MountID
    static let maxDepth = 20
    static let maxDirectoryObservations = 4_096
    private struct DirectoryObservation {
        let path: [String]
        let chain: [DirectoryStamp]
    }
    private var observedDirectories: [DirectoryObservation] = []
    private var observationCost = 0
    private var rootStamp: DirectoryStamp?
    private static let packages: Set<String> = ["app", "bundle", "framework", "pkg", "photoslibrary",
                                          "photolibrary", "sparsebundle", "xcodeproj", "xcworkspace",
                                          "rtfd", "pages", "numbers", "key", "logicx", "band",
                                          "imovielibrary", "fcpbundle", "vmwarevm", "pvm"]

    init(root: URL, onCheckpoint: @escaping (ScanCheckpoint) -> Void = { _ in }) throws {
        guard root.isFileURL, root.host == nil || root.host == "localhost", root.path.hasPrefix("/") else {
            throw FilesystemError.invalidRoot
        }
        let absolute = root.path.split(separator: "/").map(String.init)
        guard !absolute.isEmpty, absolute.count <= 64,
              absolute.allSatisfy({ $0 != "." && $0 != ".." && !$0.utf8.contains(0) }),
              !absolute.contains(where: Self.protectedDirectory) else {
            throw FilesystemError.invalidRoot
        }
        guard !absolute.contains(where: { Self.isPackage($0) }) else {
            throw FilesystemError.invalidRoot
        }
        let binding = try Self.bind(absolute)
        do {
            self.mount = try MountID(binding.fd)
        } catch {
            close(binding.fd)
            throw error
        }
        self.root = root
        self.absolute = absolute
        self.anchors = binding.ids
        self.rootFD = binding.fd
        self.onCheckpoint = onCheckpoint
    }

    private static func protectedDirectory(_ name: String) -> Bool {
        Protection.opaqueDirectory(name)
    }

    private static func isPackage(_ name: String) -> Bool {
        let ext = (name as NSString).pathExtension.lowercased()
        return !ext.isEmpty && (packages.contains(ext) || UTType(filenameExtension: ext)?.conforms(to: .package) == true)
    }

    deinit { close(rootFD) }

    func checkpoint(_ stage: ScanCheckpoint) throws {
        onCheckpoint(stage)
        try Task.checkCancellation()
    }

    private static func bind(_ absolute: [String]) throws -> (fd: Int32, ids: [FileID]) {
        var fd = open("/", O_RDONLY | O_DIRECTORY | O_CLOEXEC)
        guard fd >= 0 else { throw FilesystemError.system(errno) }
        do {
            var ids = [FileID(try metadata(fd))]
            for name in absolute {
                let next = openat(fd, name, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
                guard next >= 0 else { throw FilesystemError.system(errno) }
                close(fd)
                fd = next
                let value = try metadata(fd)
                guard value.st_flags & UInt32(SF_DATALESS) == 0 else { throw FilesystemError.boundary }
                ids.append(FileID(value))
            }
            return (fd, ids)
        } catch {
            close(fd)
            throw error
        }
    }

    private static func metadata(_ fd: Int32) throws -> stat {
        var value = stat()
        guard fstat(fd, &value) == 0 else { throw FilesystemError.system(errno) }
        return value
    }

    var scopeDepth: Int { anchors.count }

    func covers(_ other: Filesystem) -> Bool {
        mount == other.mount && anchors.last.map(other.anchors.contains) == true
    }

    func validateRoot() throws {
        let current: (fd: Int32, ids: [FileID])
        do { current = try Self.bind(absolute) }
        catch { throw FilesystemError.scopeChanged }
        defer { close(current.fd) }
        guard current.ids == anchors, (try? MountID(current.fd)) == mount else {
            throw FilesystemError.scopeChanged
        }
    }

    private struct Frame {
        let fd: Int32
        let stamp: DirectoryStamp
    }

    private static func verify(_ frames: [Frame]) throws {
        for frame in frames {
            guard (try? DirectoryStamp(metadata(frame.fd))) == frame.stamp else {
                throw FilesystemError.scopeChanged
            }
        }
    }

    func walk(visit: (Entry) throws -> Void, issue: (String, String, Bool) -> Void,
              visited: () throws -> Void) throws {
        try validateRoot()
        let initial = Frame(fd: rootFD, stamp: DirectoryStamp(try Self.metadata(rootFD)))
        rootStamp = initial.stamp
        do {
            try walk([initial], path: [], visit: visit, issue: issue, visited: visited)
        } catch {
            do { try validateRoot() } catch { throw FilesystemError.scopeChanged }
            throw error
        }
        try validateRoot()
    }

    /// Validate closed branches before publishing their observations or accounting.
    func validateTraversal() throws {
        try validateRoot()
        if let rootStamp {
            try Self.verify([Frame(fd: rootFD, stamp: rootStamp)])
        }
        for observation in observedDirectories {
            var fd = fcntl(rootFD, F_DUPFD_CLOEXEC, 0)
            guard fd >= 0 else { throw FilesystemError.system(errno) }
            defer { close(fd) }
            for (name, stamp) in zip(observation.path, observation.chain) {
                let next = openat(fd, name, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
                guard next >= 0 else { throw FilesystemError.scopeChanged }
                close(fd)
                fd = next
                guard (try? DirectoryStamp(Self.metadata(fd))) == stamp,
                      try MountID(fd) == mount else { throw FilesystemError.scopeChanged }
            }
        }
        if let rootStamp {
            try Self.verify([Frame(fd: rootFD, stamp: rootStamp)])
        }
        try validateRoot()
    }

    private func walk(_ frames: [Frame], path: [String], visit: (Entry) throws -> Void,
                      issue: (String, String, Bool) -> Void, visited: () throws -> Void) throws {
        guard let frame = frames.last else { throw FilesystemError.scopeChanged }
        let fd = frame.fd
        let cursor = openat(fd, ".", O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard cursor >= 0 else { throw FilesystemError.system(errno) }
        guard let directory = fdopendir(cursor) else {
            let code = errno
            close(cursor)
            throw FilesystemError.system(code)
        }
        defer { closedir(directory) }
        let parents = frames.dropFirst().map(\.stamp)
        do {
            while true {
                try Task.checkCancellation()
                try Self.verify(frames)
                errno = 0
                guard let item = readdir(directory) else {
                    if errno != 0 { throw FilesystemError.system(errno) }
                    break
                }
                let name = withUnsafePointer(to: &item.pointee.d_name) {
                    $0.withMemoryRebound(to: CChar.self, capacity: Int(MAXNAMLEN) + 1) {
                        String(validatingUTF8: $0)
                    }
                }
                if name == "." || name == ".." { continue }
                try visited()
                try checkpoint(.traversal)
                try Self.verify(frames)
                guard let name else {
                    issue(path.joined(separator: "/"), "Filename is not valid UTF-8", true)
                    continue
                }
                let relative = path + [name]
                let label = relative.joined(separator: "/")
                var value = stat()
                guard fstatat(fd, name, &value, AT_SYMLINK_NOFOLLOW) == 0 else {
                    issue(label, FilesystemError.system(errno).localizedDescription, true)
                    continue
                }
                guard value.st_dev == anchors.last?.device else {
                    issue(label, "Volume boundary", false)
                    continue
                }
                guard value.st_flags & UInt32(SF_DATALESS) == 0 else {
                    issue(label, "Cloud placeholder", false)
                    continue
                }
                switch value.st_mode & S_IFMT {
                case S_IFREG:
                    try Self.verify(frames)
                    try autoreleasepool {
                        try visit(Entry(root: root, components: relative, parents: parents,
                                        rootBinding: anchors, mount: mount, metadata: value))
                    }
                case S_IFDIR:
                    guard !Self.protectedDirectory(name), !autoreleasepool(invoking: { Self.isPackage(name) }) else {
                        issue(label, "Package or protected directory", false)
                        continue
                    }
                    guard relative.count < Self.maxDepth else {
                        issue(label, "Directory depth limit", true)
                        continue
                    }
                    do {
                        let child = openat(fd, name, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
                        guard child >= 0 else { throw FilesystemError.system(errno) }
                        defer { close(child) }
                        let current = try Self.metadata(child)
                        guard DirectoryStamp(current) == DirectoryStamp(value) else { throw FilesystemError.scopeChanged }
                        guard current.st_flags & UInt32(SF_DATALESS) == 0,
                              try MountID(child) == mount else { throw FilesystemError.boundary }
                        let stamp = DirectoryStamp(current)
                        let charge = label.utf8.count + relative.count * 96 + 128
                        guard observedDirectories.count < Self.maxDirectoryObservations,
                              observationCost + charge <= 512 * 1_024 else { throw FilesystemError.limit }
                        observedDirectories.append(DirectoryObservation(path: relative, chain: parents + [stamp]))
                        observationCost += charge
                        try walk(frames + [Frame(fd: child, stamp: stamp)],
                                 path: relative, visit: visit, issue: issue, visited: visited)
                    } catch let error as FilesystemError where error != .limit && error != .scopeChanged {
                        issue(label, error.localizedDescription, true)
                    }
                default:
                    issue(label, "Symbolic link or special file", false)
                }
            }
        } catch {
            // Cancellation and resource limits must not bypass scope invalidation.
            try Self.verify(frames)
            throw error
        }
        try Self.verify(frames)
    }

    private func openEntry(_ entry: Entry) throws -> Int32 {
        guard entry.rootBinding == anchors, entry.mount == mount else { throw FilesystemError.changed }
        try validateRoot()
        var parent = fcntl(rootFD, F_DUPFD_CLOEXEC, 0)
        guard parent >= 0 else { throw FilesystemError.system(errno) }
        defer { close(parent) }
        for (component, expected) in zip(entry.components.dropLast(), entry.parents) {
            let next = openat(parent, component, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
            guard next >= 0 else { throw FilesystemError.system(errno) }
            close(parent)
            parent = next
            let current = try Self.metadata(parent)
            guard DirectoryStamp(current) == expected, current.st_dev == entry.id.device, current.st_flags & UInt32(SF_DATALESS) == 0,
                  try MountID(parent) == mount else { throw FilesystemError.boundary }
        }
        guard let name = entry.components.last else { throw FilesystemError.boundary }
        var before = stat()
        guard fstatat(parent, name, &before, AT_SYMLINK_NOFOLLOW) == 0, Stamp(before) == entry.stamp,
              before.st_mode & S_IFMT == S_IFREG,
              before.st_flags & UInt32(SF_DATALESS) == 0 else { throw FilesystemError.changed }
        let fd = openat(parent, name, O_RDONLY | O_NONBLOCK | O_NOFOLLOW | O_CLOEXEC)
        guard fd >= 0 else { throw FilesystemError.system(errno) }
        do {
            guard try Stamp(Self.metadata(fd)) == entry.stamp,
                  try MountID(fd) == mount else { throw FilesystemError.changed }
            try validateRoot()
            return fd
        } catch {
            close(fd)
            throw error
        }
    }

    func withVerifiedRead<T>(_ entry: Entry, _ body: (FileHandle) throws -> T) throws -> T {
        try Task.checkCancellation()
        guard !Protection.containsProtectedData(entry) else { throw FilesystemError.boundary }
        let fd = try openEntry(entry)
        let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        defer { try? handle.close() }
        let result = try body(handle)
        guard try Stamp(Self.metadata(fd)) == entry.stamp else { throw FilesystemError.changed }
        let current = try openEntry(entry)
        close(current)
        try Task.checkCancellation()
        return result
    }
}
