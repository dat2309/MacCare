import Darwin
import Foundation
import MacCareCore

let arguments = Array(CommandLine.arguments.dropFirst())
guard arguments.count == 1 || (arguments.count == 2 && arguments[1] == "--cancel") else {
    print("Usage: MacCareBenchmark <fixture-directory> [--cancel]")
    exit(64)
}

let root = URL(fileURLWithPath: arguments[0], isDirectory: true)
let shouldCancel = arguments.count == 2
let result = await Task.detached {
    let begin = DispatchTime.now().uptimeNanoseconds
    var requested: UInt64?
    let report = ScanEngine.scan(root: root, mode: .overview) { _ in
        guard shouldCancel, requested == nil else { return }
        requested = DispatchTime.now().uptimeNanoseconds
        withUnsafeCurrentTask { $0?.cancel() }
    }
    let end = DispatchTime.now().uptimeNanoseconds
    let seconds = Double(end - begin) / 1e9
    var usage = rusage()
    let measured = getrusage(RUSAGE_SELF, &usage) == 0
    func secondsFor(_ value: timeval) -> Double {
        Double(value.tv_sec) + Double(value.tv_usec) / 1e6
    }
    print("entries=\(report.visited) wall_seconds=\(seconds) entries_per_second=\(Double(report.visited) / seconds)")
    if measured {
        print("user_seconds=\(secondsFor(usage.ru_utime)) system_seconds=\(secondsFor(usage.ru_stime)) peak_rss_bytes=\(usage.ru_maxrss)")
    }
    print("logical_bytes=\(report.logical) allocated_bytes=\(report.allocated) app_content_bytes=\(report.bytesRead)")
    print("skipped=\(report.skipped) errors=\(report.errors) partial=\(report.partial) cancelled=\(report.cancelled)")
    if let requested, report.cancelled { print("cancel_latency_seconds=\(Double(end - requested) / 1e9)") }
    for issue in report.issues { print(issue) }
    return shouldCancel ? report.cancelled : !report.failed && !report.partial
}.value
exit(result ? 0 : 1)
