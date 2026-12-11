import AppKit
import MacCareCore
import SwiftUI

@main
struct MacCareApp: App {
    var body: some Scene {
        WindowGroup("MacCare") { ScanView().frame(minWidth: 760, minHeight: 500) }
        .defaultSize(width: 940, height: 640)
    }
}

@MainActor
final class ScanModel: ObservableObject {
    @Published var mode = ScanMode.overview
    @Published private(set) var roots: [URL] = []
    @Published private(set) var summary: Summary?
    @Published private(set) var visited = 0
    @Published private(set) var running = false
    private var worker: Task<Summary, Never>?
    private var generation = UUID()

    func chooseMode(_ mode: ScanMode) {
        guard !running, mode != self.mode else { return }
        self.mode = mode
        if mode != .overview { roots = Array(roots.prefix(1)) }
        summary = nil
    }

    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.resolvesAliases = false
        panel.allowsMultipleSelection = mode == .overview
        guard panel.runModal() == .OK else { return }
        roots = panel.urls
        summary = nil
    }

    func start() {
        guard !running, !roots.isEmpty else { return }
        let roots = self.roots
        visited = 0
        summary = nil
        running = true
        let mode = self.mode
        let token = UUID()
        generation = token
        let update: @Sendable (Int) -> Void = { [weak self] count in
            Task { @MainActor in
                guard let self, self.generation == token, self.running else { return }
                self.visited = max(self.visited, count)
            }
        }
        let task = Task.detached(priority: .userInitiated) {
            ScanEngine.scan(roots: roots, mode: mode, progress: update)
        }
        worker = task
        Task { [weak self] in
            let result = await task.value
            guard let self, generation == token else { return }
            summary = result
            running = false
            worker = nil
        }
    }

    func cancel() { worker?.cancel() }
}

struct ScanView: View {
    @StateObject private var model = ScanModel()
    @State private var selected: String?
    @State private var preview: ReviewPreview?

    var body: some View {
        NavigationSplitView {
            List(ScanMode.allCases, selection: Binding<ScanMode?>(
                get: { model.mode }, set: { if let mode = $0, !model.running {
                    model.chooseMode(mode)
                    selected = nil
                } }
            )) { mode in
                Label(mode.rawValue, systemImage: icon(for: mode)).tag(mode)
            }
            .disabled(model.running)
            .navigationSplitViewColumnWidth(min: 170, ideal: 195)
        } detail: {
            VStack(alignment: .leading, spacing: 16) {
                Text(model.mode.rawValue).font(.largeTitle.weight(.semibold))
                HStack {
                    Button(model.mode == .overview ? "Choose Folders" : "Choose Folder", action: model.chooseFolder).disabled(model.running)
                    if let root = model.roots.first {
                        Text(model.roots.count == 1 ? root.path : "\(model.roots.count) folders selected").lineLimit(1).truncationMode(.middle).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if model.running {
                        Button("Cancel", action: model.cancel).keyboardShortcut(.cancelAction)
                    } else {
                        Button("Scan", action: model.start).buttonStyle(.borderedProminent)
                            .keyboardShortcut(.defaultAction).disabled(model.roots.isEmpty)
                    }
                }
                if model.running {
                    ProgressView().controlSize(.small)
                    Text("\(model.visited.formatted()) entries visited").monospacedDigit()
                } else if let report = model.summary, report.mode == model.mode {
                    reportView(report)
                } else {
                    VStack(spacing: 10) {
                        Image(systemName: icon(for: model.mode)).font(.system(size: 36)).foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                        Text("Choose a folder to scan").font(.headline)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .padding(24)
        }
        .tint(Color(red: 0.20, green: 0.49, blue: 0.35))
        .onDisappear { model.cancel() }
        .sheet(isPresented: Binding(get: { preview != nil }, set: { if !$0 { preview = nil } })) {
            if let preview {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Review File").font(.title2.bold())
                    Text(preview.finding.entry.path).textSelection(.enabled)
                    Text(preview.status.rawValue).font(.headline)
                    Text(preview.finding.reason)
                    Text(preview.explanation).foregroundStyle(.secondary)
                    HStack {
                        Spacer()
                        Button("Done") { self.preview = nil }.keyboardShortcut(.defaultAction)
                    }
                }.padding(24).frame(width: 460)
            }
        }
    }

    private func reportView(_ report: Summary) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            let title = report.cancelled ? "Scan cancelled" : report.failed ? "Scan failed" :
                report.partial ? "Partial results" : "Scan complete"
            Text(title).font(.headline)
            Text("\(report.visited.formatted()) visited · \(report.skipped.formatted()) skipped · \(report.errors.formatted()) errors")
                .foregroundStyle(.secondary)
            Text("\(format(report.logical)) logical · \(format(report.allocated)) allocated")
                .font(.callout)
            if report.missingAllocated > 0 {
                Text("Allocated size unavailable for \(report.missingAllocated) files.").font(.caption)
            }
            if !report.issues.isEmpty {
                DisclosureGroup("Scan details") {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(Array(report.issues.enumerated()), id: \.offset) { item in Text(item.element) }
                        }
                    }
                    .frame(maxHeight: 105)
                    .font(.caption)
                }
            }
            if report.mode == .space, !report.directories.isEmpty {
                let largest = max(1, report.directories.first?.allocated ?? 1)
                List(report.directories) { directory in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(directory.id.isEmpty ? "Other directories" :
                                    (directory.id == "." ? "Files at folder root" : directory.id))
                            Spacer()
                            Text(format(directory.allocated)).monospacedDigit()
                        }
                        ProgressView(value: Double(directory.allocated), total: Double(largest))
                            .accessibilityHidden(true)
                    }.padding(.vertical, 4)
                }
                Text("Allocated bytes counted once per observed hard-linked file.").font(.caption)
            } else if report.findings.isEmpty {
                Text("No matching files").foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                if model.mode == .overview || model.mode == .large || model.mode == .artifacts {
                    Text("Showing up to 500 largest matches").font(.caption).foregroundStyle(.secondary)
                }
                Table(report.findings, selection: $selected) {
                    TableColumn("File") { finding in
                        VStack(alignment: .leading) {
                            Text((finding.entry.path as NSString).lastPathComponent)
                            Text(finding.entry.path).font(.caption).foregroundStyle(.secondary)
                        }.lineLimit(1)
                    }
                    TableColumn("Size") { Text(format($0.entry.logical)) }.width(min: 65, ideal: 85)
                    TableColumn("Classification") { Text($0.classification.rawValue) }.width(105)
                    TableColumn("Group") { Text($0.group.map(String.init) ?? "—") }.width(55)
                }
                if let finding = report.findings.first(where: { $0.id == selected }) {
                    HStack {
                        Text(finding.reason).font(.callout)
                        Spacer()
                        Button("Review") {
                            Task {
                                preview = await Task.detached(priority: .userInitiated) {
                                    ReviewEngine.preview(root: finding.entry.root, finding: finding)
                                }.value
                            }
                        }
                        Button("Reveal in Finder") {
                            NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: finding.entry.path)])
                        }
                    }
                }
            }
        }
    }

    private func icon(for mode: ScanMode) -> String {
        switch mode {
        case .overview: return "sparkle.magnifyingglass"
        case .space: return "chart.bar"
        case .artifacts: return "doc.text.magnifyingglass"
        case .large: return "doc"
        case .duplicates: return "square.on.square"
        case .images: return "photo.on.rectangle"
        }
    }

    private func format(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}
