import Darwin
import Foundation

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
    let parents: [FileID]
    let rootBinding: [FileID]
    let mount: MountID

    init(root: URL, components: [String], parents: [FileID],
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

struct MountID: Equatable, Sendable {
    let first: Int32
    let second: Int32

    init(_ fd: Int32) throws {
        var info = statfs()
        guard fstatfs(fd, &info) == 0 else { throw FilesystemError.system(errno) }
        (first, second) = info.f_fsid.val
    }
}

final class Filesystem {
    private let root: URL
    private let absolute: [String]
    private let anchors: [FileID]
    private let rootFD: Int32
    private let mount: MountID
    private let maxDepth = 20
    private static let packages: Set<String> = ["app", "bundle", "framework", "pkg", "photoslibrary",
                                          "photolibrary", "sparsebundle", "xcodeproj", "xcworkspace",
                                          "rtfd", "pages", "numbers", "key", "logicx", "band",
                                          "imovielibrary", "fcpbundle", "vmwarevm", "pvm"]

    init(root: URL) throws {
        guard root.isFileURL, root.host == nil || root.host == "localhost", root.path.hasPrefix("/") else {
            throw FilesystemError.invalidRoot
        }
        let absolute = root.path.split(separator: "/").map(String.init)
        guard !absolute.isEmpty, absolute.count <= 64,
              absolute.allSatisfy({ $0 != "." && $0 != ".." && !$0.utf8.contains(0) }),
              !absolute.contains(where: Self.protectedDirectory) else {
            throw FilesystemError.invalidRoot
        }
        guard !absolute.contains(where: { Self.packages.contains(($0 as NSString).pathExtension.lowercased()) }) else {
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
    }

    private static func protectedDirectory(_ name: String) -> Bool {
        let name = name.lowercased()
        let ext = (name as NSString).pathExtension
        return name == "mail" || name == "mobile documents" || name == "cloudstorage"
            || name == ".trash" || name == ".trashes" || name == "backups.backupdb"
            || name == ".timemachine" || ["photoslibrary", "photolibrary", "sparsebundle"].contains(ext)
    }

    deinit { close(rootFD) }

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
        let current = try Self.bind(absolute)
        defer { close(current.fd) }
        guard current.ids == anchors, try MountID(current.fd) == mount else { throw FilesystemError.changed }
    }

    func walk(visit: (Entry) throws -> Void, issue: (String, String, Bool) -> Void,
              visited: () throws -> Void) throws {
        try walk(rootFD, path: [], parents: [], visit: visit, issue: issue, visited: visited)
        try validateRoot()
    }

    private func walk(_ fd: Int32, path: [String], parents: [FileID], visit: (Entry) throws -> Void,
                      issue: (String, String, Bool) -> Void, visited: () throws -> Void) throws {
        let cursor = openat(fd, ".", O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard cursor >= 0 else { throw FilesystemError.system(errno) }
        guard let directory = fdopendir(cursor) else {
            let code = errno
            close(cursor)
            throw FilesystemError.system(code)
        }
        defer { closedir(directory) }
        while true {
            try Task.checkCancellation()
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
            guard let name else {
                issue(path.joined(separator: "/"), "Filename is not valid UTF-8", true)
                continue
            }
            if name == "." || name == ".." { continue }
            try visited()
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
                try autoreleasepool {
                    try visit(Entry(root: root, components: relative, parents: parents,
                                    rootBinding: anchors, mount: mount, metadata: value))
                }
            case S_IFDIR:
                let ext = (name as NSString).pathExtension.lowercased()
                let url = root.appendingPathComponent(label)
                let package = autoreleasepool { try? url.resourceValues(forKeys: [.isPackageKey]).isPackage }
                guard !Self.packages.contains(ext), !Self.protectedDirectory(name), package != true else {
                    issue(label, "Package or protected directory", false)
                    continue
                }
                guard relative.count < maxDepth else {
                    issue(label, "Directory depth limit", true)
                    continue
                }
                let child = openat(fd, name, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
                guard child >= 0 else {
                    issue(label, FilesystemError.system(errno).localizedDescription, true)
                    continue
                }
                defer { close(child) }
                do {
                    let current = try Self.metadata(child)
                    guard FileID(current) == FileID(value) else { throw FilesystemError.scopeChanged }
                    guard current.st_flags & UInt32(SF_DATALESS) == 0,
                          try MountID(child) == mount else { throw FilesystemError.boundary }
                    try walk(child, path: relative, parents: parents + [FileID(current)], visit: visit, issue: issue, visited: visited)
                    var after = stat()
                    guard fstatat(fd, name, &after, AT_SYMLINK_NOFOLLOW) == 0,
                          FileID(after) == FileID(current) else { throw FilesystemError.scopeChanged }
                } catch let error as FilesystemError where error != .limit && error != .scopeChanged {
                    issue(label, error.localizedDescription, true)
                }
            default:
                issue(label, "Symbolic link or special file", false)
            }
        }
    }

    private func openEntry(_ entry: Entry) throws -> Int32 {
        guard entry.rootBinding == anchors, entry.mount == mount else { throw FilesystemError.changed }
        try validateRoot()
        var parent = dup(rootFD)
        guard parent >= 0 else { throw FilesystemError.system(errno) }
        defer { close(parent) }
        for (component, expected) in zip(entry.components.dropLast(), entry.parents) {
            let next = openat(parent, component, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
            guard next >= 0 else { throw FilesystemError.system(errno) }
            close(parent)
            parent = next
            let current = try Self.metadata(parent)
            guard FileID(current) == expected, current.st_dev == entry.id.device, current.st_flags & UInt32(SF_DATALESS) == 0,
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
            return fd
        } catch {
            close(fd)
            throw error
        }
    }

    func withVerifiedRead<T>(_ entry: Entry, _ body: (FileHandle) throws -> T) throws -> T {
        let fd = try openEntry(entry)
        let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        defer { try? handle.close() }
        let result = try body(handle)
        guard try Stamp(Self.metadata(fd)) == entry.stamp else { throw FilesystemError.changed }
        let current = try openEntry(entry)
        close(current)
        return result
    }
}
