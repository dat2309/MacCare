# MacCare Autonomous Progress

Living handoff for autonomous sessions. This file can become stale; always inspect the repository before relying on it.

## Current state
- Last updated: 2026-12-11
- Overall status: In Progress
- Initial next action: inspect current source tree, Git status, build/test setup and Phase 2 acceptance criteria; then address the highest-priority unblocked task.
- This file's creation does not prove application code, builds, tests or architecture gates have been validated.

## Operating rules
- Read root `AGENTS.md` and relevant docs.
- Preserve unrelated user changes; do not commit/push unless explicitly asked.
- Keep cleanup gates locked.
- Record exact commands, environment, evidence and failures in `VALIDATION_RESULTS.md`.
- Continue independent work when one task is blocked.

## Milestone tracker

| Milestone | Status | Evidence / next action |
|---|---|---|
| Repository baseline re-inspection | Not Started | Inspect source, Git status and build/test config. |
| Documentation/link reconciliation | Not Started | Compare status, ADRs, review and roadmap. |
| Phase 2 safety contracts | Not Started | Resolve required ADRs and acceptance criteria with evidence. |
| Filesystem foundation | Not Started | Read-only implementation and adversarial tests. |
| Core domain and scan engine | Not Started | Bounded lifecycle, cancellation and deduplication. |
| Scanner modules | Not Started | Incremental evidence-based scanners and quality tests. |
| Cleanup safety layer | Blocked | Destructive operations remain disabled pending ADR gates. |
| Native macOS UI | Not Started | Real domain state; no production mock data. |
| Performance/reliability | Not Started | Requires reproducible benchmark evidence. |
| Release readiness | Not Started | Requires build, packaging and release validation. |

## Completed work
Add newest entries first with date, paths, checks and evidence.
- 2026-12-11 — Added autonomous engineering instructions and roadmap/progress/validation templates. Documentation-only; no application build/test or architecture validation is implied.

## Active issues

| ID | Severity | Issue | Next action | Status |
|---|---|---|---|---|
| F01 | Critical | Cleanup TOCTOU/object identity | Resolve ADR-008; direct Trash stays disabled. | Blocked |
| F02 | Critical | Root/symlink/mount boundary proof | Validate ADR-001/002/003 and tests. | In Progress |
| F03 | High | Directory/package descendant preview | Keep cleanup disabled pending ADR-009. | Blocked |
| F04 | High | Smart Scan totals/nested roots/hardlinks | Define and test aggregation. | Not Started |
| F05 | High | Memory may grow despite worker limits | Define budgets and stress tests. | Not Started |
| F06 | High | Orphan false positives | Require positive ownership evidence. | Not Started |
| F07 | High | Partial/error/coverage lifecycle | Define states and tests. | Not Started |
| F08 | Medium | Duplicate/image quality and performance | Benchmark labeled fixtures. | Not Started |
| F09 | Medium | Cancellation/adapter contracts | Define and test. | Not Started |
| F10 | Medium | Module ownership/cleanup authority | Preserve architecture boundaries. | Not Started |
| F16 | High | Empty Trash safety | Keep unavailable pending ADR-016. | Blocked |

## Session handoff template

### YYYY-MM-DD — Task
- Goal:
- Changes:
- Checks run and results:
- Review findings and repairs:
- Remaining risks/blockers:
- Next action:

### 2026-12-11 — First executable read-only build

- **Tested:** SwiftUI package with Smart Scan scoped to up to eight explicitly selected roots, artifact review, Large Files, Duplicate Finder, Similar Images and a first-level Space Lens. The engine uses descriptor-relative traversal, bounded result/candidate sets, visible partial state and task cancellation. The review sheet performs a fresh read-only snapshot check.
- **Verified for fixture scope:** POSIX denial, APFS clone and sparse allocation, hard links, package/symlink exclusion, renamed ancestor, replaced root, changed file, partial progress, duplicate content and ImageIO grouping. See [validation evidence](VALIDATION_RESULTS.md).
- **Blocked:** Direct Trash, directory/package cleanup and Empty Trash. The product has a Finder handoff for manual review and no file mutation capability.
- **In Progress:** Full hardware and filesystem matrix, storage spill, cross-volume and mount-alias validation, ownership-backed application/orphan detection, larger labeled image/duplicate datasets and install/runtime release checks.
- **Preservation:** Test and build workspaces use fresh directories. Test fixtures are retained. Repository inventory was compared with the pre-change snapshot and revealed no missing paths.
