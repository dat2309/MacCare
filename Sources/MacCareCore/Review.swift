import Foundation

public enum ReviewStatus: String, Sendable {
    case verified = "Snapshot revalidated"
    case protected = "Protected by policy"
    case unknown = "Insufficient evidence"
    case stale = "Snapshot is stale or unavailable"
}

public struct ReviewPreview: Sendable {
    public let finding: Finding
    public let status: ReviewStatus
    public let explanation: String
}

/// Read-only review. The preview carries no permission to mutate the filesystem.
public enum ReviewEngine {
    public static func preview(root: URL, finding: Finding) -> ReviewPreview {
        if finding.classification == .unknown {
            return ReviewPreview(finding: finding, status: .unknown, explanation: finding.reason)
        }
        guard (finding.classification == .review || finding.classification == .safe),
              !Protection.containsProtectedData(finding.entry) else {
            return ReviewPreview(finding: finding, status: .protected, explanation: finding.reason)
        }
        guard root.appendingPathComponent(finding.entry.components.joined(separator: "/")).path ==
                finding.entry.path else {
            return ReviewPreview(finding: finding, status: .stale, explanation: "The folder no longer matches.")
        }
        do {
            let filesystem = try Filesystem(root: root)
            try filesystem.withVerifiedRead(finding.entry) { _ in }
            return ReviewPreview(finding: finding, status: .verified,
                                 explanation: "MacCare can show this item in Finder for manual review.")
        } catch {
            return ReviewPreview(finding: finding, status: .stale, explanation: error.localizedDescription)
        }
    }
}
