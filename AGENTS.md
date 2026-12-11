# MacCare — Engineering Instructions

Read this file and relevant `docs/` files before changing the repository. The current source tree is authoritative; summaries and progress logs may be stale.

## Product
Build a native Swift/SwiftUI macOS cleaner for macOS 13+, targeting arm64 and x86_64. Keep it standalone, lightweight, privacy-conscious, and usable without an account/backend. CleanMyMac X is a public product-quality reference only: do not copy proprietary code, assets, or branding. `References/MClean/` is research material, not a runtime/build dependency. Preserve applicable license notices if code is reused; prefer independent implementation.

## Autonomous workflow
For each task: inspect git status, branch, source, tests, docs and build setup; choose the highest-priority unblocked task; implement it; run relevant checks; independently review the diff for correctness, safety, privacy, regressions and performance; repair findings; rerun checks; update progress and validation docs; then continue without waiting for another prompt. Do not stop after planning. Distinguish Implemented, Tested, Verified, Not Tested and Blocked. Record exact commands, environment, output and limitations. If blocked by permissions, unavailable hardware/OS, external dependencies or a user-only decision, document it and continue independent work. After five focused attempts on one root cause without progress, document the blocker and move on.

## Architecture invariants
- Scanners are read-only: discover and report, never delete, move or modify.
- Cleanup Engine is the sole owner of cleanup execution and Trash operations.
- Policy Engine owns classification/eligibility; keep policy separate from filesystem I/O.
- Separate UI, orchestration, scanning, policy, storage and cleanup responsibilities.
- Bound concurrency and memory; support cancellation and explicit partial/error states.
- Prefer metadata-first scanning. Every classification needs evidence and a human-readable reason. Discovery alone does not prove junk.
- Fail closed when identity, ownership, scope, permissions or safety is uncertain.
- No production mock scan data or unmeasured performance claims.

## Non-negotiable safety gates
- Direct Trash remains disabled while ADR-008's TOCTOU/object-identity contract is unresolved and unvalidated.
- Directory/package cleanup remains disabled until complete descendant enumeration, preview coverage and revalidation are proven (ADR-009).
- Empty Trash remains a separate destructive action with separate explicit confirmation; never trigger it from Smart Scan/Smart Select (ADR-016).
- Never use `rm -rf`, permanent-delete fallback, sudo/root escalation, SIP bypass or hidden destructive behavior.
- Trash failure must never fall back to permanent deletion. Never silently broaden cleanup scope.
- Require review, preview, confirmation and immediate object/eligibility revalidation.
- Protect system locations, user documents, Desktop, Downloads, Photos, Mail, iCloud, Time Machine, backups, shared containers, databases and MacCare's own files unless a reviewed narrow exception is proven.

## Filesystem and scanner correctness
Account for symlinks, hardlinks, APFS clones, sparse files, packages, mount/volume boundaries, cloud placeholders, TCC, changing paths and changing files. Separate pathname from observed identity; never claim a path or metadata snapshot proves permanent identity. Do not follow symlinks or cross volume boundaries unless explicitly permitted and verified. Start with regular files only. Classifications: Safe, Review, Protected, Unknown; Unknown fails closed. Duplicate detection cannot rely on filename/size alone: use staged hashing, byte verification where appropriate and identity revalidation. Similar-image detection is heuristic and review-only. Orphan detection requires positive ownership evidence; incomplete inventory is not proof. Smart Scan must bound concurrency/memory and deduplicate overlapping roots/hardlinks.

## Testing and performance
Use deterministic disposable fixtures; never destructive-test real user data. Test symlink/mount boundaries, hardlinks, changing/disappearing files, permissions/partial scans, cancellation, resource bounds, protected paths, evidence/reasons, and non-destructive cleanup contracts. Validate Intel/Apple Silicon and macOS 13 where environments permit. Benchmark 10k/50k/100k/500k fixtures where feasible; record wall/CPU time, peak RSS, throughput, bytes read, cancellation latency, precision/recall and false positives/negatives. Record hardware, OS, build config and cold/warm cache. Never invent metrics.

## Documentation
Keep `docs/PROJECT_STATUS.md`, `docs/IMPLEMENTATION_ROADMAP.md`, `docs/AUTONOMOUS_PROGRESS.md`, `docs/VALIDATION_RESULTS.md`, ADRs and architecture docs consistent. Inspect existing docs before creating duplicates. Fix relative links only after verifying target paths. Never mark an ADR/phase accepted without its required evidence and sign-off.

## Git and permissions
Preserve unrelated changes. Never run `git reset --hard`, `git clean`, force-push, history rewrite, or delete branches. Do not commit, push, merge or create/delete branches unless explicitly requested. Never include secrets or machine-local state. Do not bypass permission prompts or safety boundaries.

## Session report
Report changed paths, actual checks and results, environment, remaining risks/blockers, and next concrete task. Continue while safe in-scope work remains.
