# MacCare Implementation Roadmap

This is an execution guide, not evidence of completion. The source tree, ADRs, architecture review and phase acceptance criteria remain authoritative.

## Phase 0 — Repository baseline
Inspect source, Git status, build/test setup, CI and all docs. Reconcile stale status and broken links. Confirm deployment target, architectures and available environments.
**Exit:** project status matches inspected evidence; active issues have clear status; assumptions are not presented as verified.

## Phase 1 — Architecture and safety contracts
Resolve/constrain filesystem identity and verified access (ADR-001/002), symlink/mount/volume boundaries (ADR-003), bounded concurrency, deduplication, memory/storage, policy, scanner lifecycle, Smart Scan aggregation and partial/error semantics. Specify TOCTOU-safe cleanup, directory/package preview completeness and Empty Trash separation.
**Exit:** Critical findings have documented dispositions; required ADRs meet Phase 2 acceptance criteria; Direct Trash, directory/package cleanup and Empty Trash remain disabled unless their gates are proven; acceptance includes reviewer/date/evidence.

## Phase 2 — Read-only filesystem foundation
Implement scoped enumeration and metadata observations; separate path from observed identity; handle symlinks, hardlinks, mounts, permissions, changing files and cancellation; expose coverage/skipped/error states; add adversarial disposable fixtures.
**Exit:** supported identity/boundary tests pass; uncertainty fails closed; memory and concurrency are bounded and measured.

## Phase 3 — Core domain and scan engine
Implement observations, evidence, classification, scan lifecycle, policy independent of I/O, bounded orchestration, cancellation, progress, deduplication, partial results and correct accounting.
**Exit:** deterministic tests cover lifecycle, cancellation, partial results, dedup and accounting; scanner interfaces cannot invoke cleanup; resource limits are tested.

## Phase 4 — Scanner modules
Add incrementally: temporary/cache candidates; logs/diagnostics; development/build artifacts; app leftovers with positive ownership evidence; duplicate finder with staged hashes/byte verification; similar-image finder with bounded ImageIO and review-only heuristics; storage visualization only after APFS/volume/accounting semantics are validated.
**Exit:** each scanner documents roots, exclusions, evidence, limitations and failure modes; scanners never mutate files; quality is tested on labeled fixtures; no production mock data.

## Phase 5 — Cleanup safety layer
Build review selection, complete preview, object revalidation, per-item results and fail-closed transaction semantics. Keep unsupported direct Trash, directory/package cleanup and Empty Trash unavailable. Test contracts non-destructively.
**Exit:** no operation exceeds reviewed scope; failed revalidation blocks execution; no permanent-delete fallback; each destructive capability is enabled only after its ADR and tests pass.

## Phase 6 — Native UI
Build SwiftUI navigation/dashboard on real domain state. Show progress, coverage, skipped items, errors, cancellation, classifications, evidence, reasons, sizes and preview. Handle loading/empty/partial/permission/cancel/failure states and accessibility.
**Exit:** no hard-coded production scan results; destructive controls cannot bypass safety layer.

## Phase 7 — Performance and reliability
Benchmark representative 10k/50k/100k/500k fixtures; measure wall time, CPU, peak RSS, throughput, bytes read, cancellation latency and scanner quality. Test cold/warm cache and supported hardware/OS. Tune only from evidence.
**Exit:** reproducible environment-tagged results; enforced resource limits; no unsupported performance claims.

## Phase 8 — Release readiness
Validate macOS 13+, arm64/x86_64, signing, notarization, DMG install/upgrade/uninstall, TCC/privacy, permissions, full tests, security review, licenses and notices.
**Exit:** evidence-backed release checklist, disclosed limitations, no unresolved Critical/High safety issue, reproducible tested artifacts.

## Priority
1. Data-loss/security risks and Critical/High findings.
2. Broken build/test/architecture foundations.
3. Filesystem and scan correctness/observability.
4. Scanner quality and measured performance.
5. UI polish.
6. Packaging/release after prerequisites.

## Status vocabulary
Not Started · In Progress · Implemented · Tested · Verified · Blocked · Accepted.
A phase is Accepted only when all exit criteria and required evidence are met.

## Current executable scope

| Phase | Status | Evidence and remaining scope |
|---|---|---|
| 0 | Verified | SwiftPM baseline and unchanged branch; test/evidence docs maintained |
| 1 | In Progress | Root and snapshot contracts exercised on selected fixtures; mount detach, provider and additional filesystems remain unverified |
| 2 | Tested | Read-only descriptor traversal and verified reads; broader boundary matrix still open |
| 3 | Tested | Smart Scan supports up to eight roots with nested-root suppression and observed hard-link accounting; one scan worker and bounded in-memory output; SQLite spill not started |
| 4 | Tested | Large Files, duplicate, similar images, artifact discovery and first-level Space Lens; application inventory and ownership-backed orphan discovery not started |
| 5 | In Progress / Blocked | Read-only revalidated preview is tested; mutation is blocked |
| 6 | Implemented | Native navigation, scan progress and review backed by real data; manual accessibility and appearance checks pending |
| 7 | In Progress | Flat-corpus metadata benchmark and cancellation probe; decode/quality benchmarks remain open |
| 8 | In Progress | Native package build and universal ad-hoc app; notarization, native Intel/macOS 13 and install validation pending |
