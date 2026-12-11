# MacCare Validation Results

Evidence log for builds, tests, static checks, reviews and benchmarks. Record only checks actually run. A planned command is not a result.

## Evidence requirements
For every run, record date/time, commit or working-tree state, hardware/architecture, macOS, Xcode/Swift versions, exact command/procedure, exit status, concise output, scope and limitations.

Use statuses accurately:
- **Implemented:** code/document exists.
- **Tested:** relevant check was executed.
- **Verified:** result and scope were reviewed with evidence.
- **Not Tested:** no relevant check has been executed.
- **Blocked:** check could not run; state why.

Never infer Intel, macOS 13 or Release compatibility from a different environment. Never turn a skipped test into a pass.

## Initial baseline
These are documentation placeholders, not historical claims. Inspect CI/logs/project records before asserting prior test history.

- Application build: see the native results below.
- Unit/integration tests: see the executable fixture results below.
- Filesystem safety tests: selected fixtures executed; complete matrix pending.
- Cleanup destructive execution: Blocked pending safety ADRs.
- Performance benchmarks: synthetic metadata baseline below.
- arm64: Debug fixture execution and Release build.
- x86_64: Release build only.
- macOS 13 compatibility: Not Tested in this log.
- DMG and ad-hoc app signature verified; Developer ID and notarization pending.

## Validation matrix

| Area | Check | Status | Evidence needed |
|---|---|---|---|
| Build | Debug | Tested | Final native arm64 XCTest log below |
| Build | Release | Tested | Native and cross-compiled executable slices below |
| Architecture | arm64 | Tested | Debug fixtures and Release build |
| Architecture | x86_64 | Built | Release slice verified; native execution pending |
| OS | macOS 13+ | Not Tested | Minimum OS test |
| Tests | Unit/integration | Tested | See final post-push XCTest results below |
| Filesystem | Symlink/mount boundaries | Partially Tested | Symlink and root/ancestor substitution tested; live mount behavior pending |
| Filesystem | Hardlinks/clones/sparse files | Tested | Native APFS fixture checks |
| Filesystem | Changing/disappearing files | Partially Tested | File and ancestor identity changes; arbitrary live mutation matrix pending |
| Filesystem | Permission denied/partial scan | Tested | POSIX denial; system TCC still pending |
| Runtime | Cancellation/resource bounds | Tested | Synthetic metadata scan, see benchmark limitations |
| Policy | Protected paths/evidence | Tested on fixtures | Personal, opaque library/provider/backup paths and database sidecar examples |
| Cleanup | Preview/revalidation contracts | Tested | Read-only snapshot review and stale replacement rejection |
| Cleanup | Direct Trash | Blocked | ADR-008 TOCTOU gate |
| Cleanup | Directory/package | Blocked | ADR-009 full-tree preview gate |
| Cleanup | Empty Trash | Blocked | ADR-016 separate destructive gate |
| Quality | Duplicate/image precision/recall | Not Tested | Labeled fixtures |
| Performance | 10k/50k/100k/500k | Tested | Flat metadata corpus baseline and final 500k repeat |
| Release | Signing/notarization/DMG | Partially Tested | Ad-hoc app signature and DMG verify; Developer ID pending |

## Results log
Runs below apply to the uncommitted MacCare working tree on main.

### YYYY-MM-DD — Validation name
- Commit / working tree:
- Host / architecture:
- macOS:
- Xcode / Swift:
- Command / procedure:
- Exit status:
- Result:
- Coverage and limitations:
- Follow-up:

## Review findings

| ID | Severity | Finding | Disposition | Verification |
|---|---|---|---|---|
| F01 | Critical | TOCTOU/object identity during cleanup | Blocked; direct Trash disabled. | Pending ADR-008/tests |
| F02 | Critical | Root/symlink/mount boundary | Reproduced traversal race fixed; live mount and external filesystem work open. | APFS fixtures; ADR-001/002/003 remain pending |
| F03 | High | Directory/package preview may omit descendants | Blocked; cleanup disabled. | Pending ADR-009/tests |
| F04 | High | Smart Scan totals/hardlink accounting | Tested on overlapping roots and sibling hard links. | Cross-volume matrix open |
| F05 | High | Unbounded memory risk | Bounded directory evidence and scoped read buffers. | Wide/deep fixture tests and metadata smoke; decoder peak RSS open |
| F06 | High | Orphan false positives | Open. | Pending ownership evidence |
| F07 | High | Scanner partial/error/coverage lifecycle | Tested for exercised caps, inaccessible paths and cancellation. | Full lifecycle matrix open |
| F08 | Medium | Duplicate/image quality/performance | Open. | Pending labeled benchmarks |
| F09 | Medium | Cancellation/adapter contracts | Tested at hashing chunks and image decode boundary. | Native decoder cannot be interrupted mid-call |
| F10 | Medium | Module ownership/cleanup authority | Open. | Pending architecture verification |

## Benchmark template
### YYYY-MM-DD — Benchmark name
- Commit:
- Machine / CPU / RAM:
- Architecture / macOS:
- Build configuration:
- Fixture characteristics:
- Cache condition: cold / warm / unknown
- Wall time / CPU time / peak RSS / throughput / bytes read:
- Cancellation latency:
- Precision / recall / false positives / false negatives:
- Notes and limitations:

Never fill metrics with estimates or invented values.


## 2026-12-11 — Executable and fixture evidence

- Host arm64, macOS 26.2 (25C56), Xcode 26.4.1 (17E202), Swift 6.3.1, SDK 26.4.
- Debug command: `CLANG_MODULE_CACHE_PATH="$scratch/clang" swift test --scratch-path "$scratch/build" --cache-path "$scratch/cache" --config-path "$scratch/config" --security-path "$scratch/security" --disable-sandbox`. A fresh scratch directory was used on each run. The compiler cache was moved inside scratch after a sandbox write failure. Earlier executable tests exposed macOS 14.4-only conditional table columns and non-physical `/var` fixture paths. The table now uses macOS 13-compatible static columns and fixtures live under `/private/tmp`.
- Debug evidence before the final root binding check: 14 XCTest cases, zero failures at 21:49, in `/private/tmp/maccare-test.XXOxtq/test.log`. Earlier 12-test run includes real POSIX permission-denial and APFS clone fixtures. Tests also cover symlink/package filtering, mount-independent root/ancestor rebinding checks, changed file detection, limits/cancel, exact duplicate data forks, one invalid image, sparse allocated size and overlapping Smart Scan roots.
- Release procedure: `bash Scripts/package.sh`. The script builds arm64 and x86_64 products separately, merges them with lipo, signs the app ad hoc, verifies the signature, creates a compressed UDZO DMG and verifies its checksum. The first `hdiutil create -srcfolder` attempt returned Device not configured. Using makehybrid and convert in a fresh output directory succeeded without mounting a writable image.
- Native Intel execution, actual macOS 13 runtime, mount detach, system TCC/File Provider and production accessibility remain Not Tested. A successful cross-compile and minos load command only validate artifact metadata. No direct Trash, directory/package mutation or Empty Trash execution was exercised.

## 2026-12-11 — Release metadata benchmark baseline

Built the Release benchmark product using the same scratch flags with `--configuration release --product MacCareBenchmark`. Ran `python3 Scripts/benchmark.py /private/tmp/maccare-release.aLej5u/build/arm64-apple-macosx/release/MacCareBenchmark 500000`. APFS fixture and raw evidence are preserved in `/private/tmp/maccare-benchmark-nmq6ral2`. The process read no file contents. Counts and logical sizes matched 26-byte fixture files. Cache state was uncontrolled: run 1 followed creation, run 2 repeated immediately. Two repetitions do not support percentile claims. Values below are the pre-autorelease-pool baseline.

| Files | Wall seconds, runs 1 / 2 | CPU seconds user + system, runs 1 / 2 | Peak RSS bytes, runs 1 / 2 | Entries/sec, runs 1 / 2 |
|---|---|---|---|---|
| 10,000 | 0.147 / 0.126 | 0.148 / 0.130 | 7,700,480 / 7,634,944 | 68,046 / 79,275 |
| 50,000 | 0.572 / 0.563 | 0.573 / 0.566 | 10,878,976 / 10,862,592 | 87,339 / 88,838 |
| 100,000 | 1.369 / 1.290 | 1.372 / 1.293 | 14,876,672 / 14,876,672 | 73,049 / 77,505 |
| 500,000 | 35.804 / 34.834 | 11.537 / 11.517 | 27,934,720 / 25,788,416 | 13,965 / 14,354 |

The first cancellation sample requested cancellation at a progress callback; worker returned after 0.197 ms with 3,314 entries visited. This exercises metadata traversal, not an in-flight decoder or slow I/O device. The first timing attempt using `/usr/bin/time -l` could not read kern.clockrate in the sandbox; the successful harness records CPU and peak RSS via getrusage. Physical I/O, labeled scanner metrics, cache-controlled cold scans and production percentile targets are unmeasured.

### Final retest and artifact

- 21:49:37 local, test command above with `scratch=/private/tmp/maccare-test.7gdu4W`, exit 0. **15 XCTest cases, 0 failures**. Includes duplicate and sibling hard-link accounting, nested roots, an unavailable root with readable siblings, and rejecting a replacement root despite the original file being moved into the new root.
- 21:50 local, `bash Scripts/package.sh`, exit 0, log `/private/tmp/maccare-package-logs.ZM2Vl0/package.log`. Final image `/tmp/maccare-package.SylUUT/MacCare.dmg`, 420,630 bytes. SHA-256 `d5e014fb26e21257bf70476dbdee2214ee34e96ea81671405984faf829af4b63`. Both slices verified with lipo. Signature is ad hoc. Image checksum verification succeeded; installation from the mounted image was not exercised.
- Final Release repeat on the preserved 500,000-file fixture, log `/private/tmp/maccare-release.Ral6Tc/500000.log`. File count 500,000, no errors or skips, wall 36.788 s, CPU 11.867 s, throughput 13,591 entries/s and peak RSS 6,963,200 bytes. Bounded autorelease was added after the first pass showed RSS growth. Re-run cancellation log `/private/tmp/maccare-release.Ral6Tc/cancel.log` records 3,754 entries and 0.229 ms after the cancellation request. These are individual samples in an uncontrolled cache environment.
- Preservation check: compared the pre-change workspace path inventory against the final inventory using read-only traversal. No baseline paths were missing. Test fixtures, benchmark corpora, intermediate build directories and prior DMGs were retained.

## 2026-12-11 — Post-push independent hardening

Host arm64, macOS 26.2 (25C56), Xcode 26.4.1 (17E202), Swift 6.3.1. The review started on clean main at `52f329d5574efc0ba97c53c77bdd7c2b659579ff`, equal to the local origin/main tracking ref. No remote refresh or Git mutation was performed.

- **Baseline reproduction, exit 1.** Exported HEAD into `/private/tmp/maccare-review-base.zLHNvC/tree` and ran the command below with scratch directories at that export's parent and `--filter ScanTests.testRenamingAtThrowingVisitorDoesNotBypassVerification`. The nested directory left the selected root before a limit unwind. The old code returned `.limit`, whereas the regression requires `.scopeChanged`. The exported tree, fixture and log were retained.
- **Final test, exit 0.** Set `scratch=/private/tmp/maccare-review-test.ZG6Pwn` and ran `CLANG_MODULE_CACHE_PATH="$scratch/clang" swift test --scratch-path "$scratch/build" --cache-path "$scratch/cache" --config-path "$scratch/config" --security-path "$scratch/security" --disable-sandbox`. The log at `$scratch/test.log` records 26 XCTest cases, zero failures and no compiler warnings. Regressions cover a closed branch escaping before publication, active nested escape, early unwind, personal and opaque data policy, deep and 1,000-sibling traversal, directory evidence exhaustion, byte and encoded-image limits, capped rows, hashing cancellation and cancellation after thumbnail decode. An intermediate suite failed because its test expected the directory count cap to be hit before the byte cap. The final oracle accepts the earlier cap while enforcing a bounded traversal and a partial report.
- **Final Release builds, both exit 0.** Set `scratch=/private/tmp/maccare-review-release.oVpIGX` and for each `arch` in arm64 and x86_64 ran `CLANG_MODULE_CACHE_PATH="$scratch/clang" swift build --scratch-path "$scratch/$arch" --cache-path "$scratch/cache-$arch" --config-path "$scratch/config-$arch" --security-path "$scratch/security-$arch" --disable-sandbox --configuration release --arch "$arch" --product MacCare`. Logs are `$scratch/arm64.log` and `$scratch/x86_64.log`. Both Mach-O load commands declare minos 13.0, SDK 26.4. Native Intel and macOS 13 execution were not tested.
- **Release metadata smoke, exit 0.** Built `MacCareBenchmark` with release flags, `--scratch-path "$scratch/arm64-bench"` and corresponding isolated cache/config/security paths. Ran `"$scratch/arm64-bench/arm64-apple-macosx/release/MacCareBenchmark" /private/tmp/maccare-benchmark-fp6b5o_v/fixture`. The preserved 10,000-file fixture produced 260,000 logical bytes, no skip, error or partial coverage, 0.235 s wall, 6,930,432 bytes peak RSS, and zero content reads. Cache state and concurrent host activity were uncontrolled. The old 500,000-file numbers describe the pre-hardening build.
- **Scope limits.** The final audit is bounded and conservative, not an atomic filesystem snapshot. Live mount detach/remount, external volumes, TCC/File Provider and peak RSS inside native codecs remain unverified. No mutation capability was exercised or enabled.
- **Preservation.** Read-only inventory comparison found no missing baseline repository paths. Audit validated 71 relative documentation links and anchors. All generated fixtures, logs, archived source and build data were retained.
