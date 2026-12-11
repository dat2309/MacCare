import Foundation

enum Protection {
    private static let opaque: Set<String> = [
        "mail", "mail downloads", "mobile documents", "cloudstorage", "icloud drive",
        "com~apple~clouddocs", "group containers", ".trash", ".trashes", "backups.backupdb", ".timemachine",
        "com.apple.timemachine.localsnapshots", "time machine", "backups", ".git", ".build", "maccare.app"
    ]
    private static let packages: Set<String> = [
        "photoslibrary", "photolibrary", "aplibrary", "sparsebundle", "backupbundle"
    ]
    private static let personal: Set<String> = ["desktop", "documents", "downloads", "pictures", "photos"]
    private static let database: Set<String> = ["db", "db3", "sqlite", "sqlite3", "realm", "mdb", "accdb", "duckdb"]

    static func opaqueDirectory(_ name: String) -> Bool {
        let name = name.lowercased()
        return opaque.contains(name) || packages.contains((name as NSString).pathExtension)
    }

    static func containsProtectedData(_ entry: Entry) -> Bool {
        let parts = entry.path.split(separator: "/").map { $0.lowercased() }
        let effective = parts.starts(with: ["system", "volumes", "data"]) ? Array(parts.dropFirst(3)) : parts
        let system = ["system", "library", "usr", "bin", "sbin"].contains(effective.first ?? "")
            || effective.starts(with: ["private", "var", "db"])
            || effective.starts(with: ["var", "db"])
        let name = effective.last ?? ""
        let base = ["-wal", "-shm", "-journal"].first(where: { name.hasSuffix($0) })
            .map { String(name.dropLast($0.count)) } ?? name
        return system || effective.dropLast().contains(where: { personal.contains($0) || opaqueDirectory($0) })
            || effective.dropLast().contains("maccare") || database.contains((base as NSString).pathExtension) || entry.links != 1
    }
}
