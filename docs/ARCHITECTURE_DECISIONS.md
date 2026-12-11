# Architecture Decisions

Các trạng thái dưới đây phản ánh kết luận review và cổng kiểm chứng. Quyết định Proposed chưa được sign-off.

## Bảng trạng thái

Điều kiện chuyển trạng thái gồm phê duyệt quyết định và evidence theo mức rủi ro. Test production là cổng riêng nếu hàng đó ghi rõ. Xem [Validation Plan](PHASE_2_VALIDATION_PLAN.md).

| ADR | Chủ đề | Trạng thái | Điều kiện để chuyển trạng thái |
|---|---|---|---|
| [ADR-001](#decision-id-adr-001) | Filesystem identity | Needs Validation | Thực nghiệm A1–A3 và người review duyệt scope identity theo filesystem. |
| [ADR-002](#decision-id-adr-002) | Verified file access | Needs Validation | Thực nghiệm A4–A5, chứng minh discard evidence stale và duyệt contract đọc. |
| [ADR-003](#decision-id-adr-003) | Symlink và volume boundary | Needs Validation | Thực nghiệm nhóm B, chốt ranh giới per mount và fail-closed. |
| [ADR-004](#decision-id-adr-004) | Scan concurrency | Proposed | Duyệt worker/cancel contract; D1–D2 trước gate production. |
| [ADR-005](#decision-id-adr-005) | Result deduplication | Proposed | Duyệt canonical/physical keys; D3 đối chiếu manifest. |
| [ADR-006](#decision-id-adr-006) | Memory và storage | Proposed | Duyệt spill/quota/generation; D1–D3 kiểm RSS, lỗi và cursor. |
| [ADR-007](#decision-id-adr-007) | Cleanup transaction | Proposed | Duyệt preview/receipt và test nhóm F trước mọi execution. |
| [ADR-008](#decision-id-adr-008) | Trash API và TOCTOU | Blocked | Có contract đạt threat model, evidence commit theo object và sign-off riêng. |
| [ADR-009](#decision-id-adr-009) | Directory/package cleanup | Blocked | Giải quyết ADR-008, xác minh toàn cây và ràng buộc tại commit. |
| [ADR-010](#decision-id-adr-010) | Classification policy | Proposed | Duyệt policy precedence/evidence; C5 xác minh Unknown/Protected. |
| [ADR-011](#decision-id-adr-011) | Duplicate Finder | Proposed | Duyệt pipeline/data fork; E1–E2 trước scanner production. |
| [ADR-012](#decision-id-adr-012) | Similar Image Finder | Needs Validation | Thực nghiệm E3–E4 và duyệt allowlist, memory/accuracy envelope. |
| [ADR-013](#decision-id-adr-013) | Scanner lifecycle | Proposed | Duyệt terminal/commit contract; C1–C3 chứng minh invariant. |
| [ADR-014](#decision-id-adr-014) | Smart Scan aggregation | Proposed | Duyệt merge/attribution; D3 chứng minh không cộng trùng. |
| [ADR-015](#decision-id-adr-015) | Errors và partial | Proposed | Duyệt taxonomy/coverage; C4–C5 và D2 chứng minh partial. |
| [ADR-016](#decision-id-adr-016) | Empty Trash | Blocked | Xác minh API, phạm vi vĩnh viễn và confirmation riêng; sign-off riêng. |

### Decision ID: ADR-001

- **Topic:** Filesystem identity.
- **Current Proposal:** Snapshot device/inode/type/size/times/links.
- **Problem:** Reuse inode và mount làm khóa cũ mất hiệu lực.
- **Options:** Path; device/inode; path + epoch + snapshot.
- **Recommended Decision:** Giữ path binding và physical key riêng theo mount epoch, so identity kèm metadata tươi.
- **Rationale:** Tách mục hiển thị, object và tình trạng thay đổi.
- **Trade-offs:** Identity có thể Unknown, giảm độ phủ.
- **Safety Impact:** Không cấp quyền từ ID lịch sử.
- **Performance Impact:** Stat ở bước cần, cache trong phiên.
- **Implementation Consequences:** EntrySnapshot và PhysicalID có schema riêng.
- **Validation Required:** Remount, reuse, external filesystem.
- **Status:** Needs Validation

### Decision ID: ADR-002

- **Topic:** Verified file access.
- **Current Proposal:** openVerified(snapshot).
- **Problem:** Verify rồi mở lại URL có thể đọc object khác.
- **Options:** URL read; descriptor read; OS coordination.
- **Recommended Decision:** Dùng descriptor read-only theo root, fstat trước/sau và kiểm path binding.
- **Rationale:** Giới hạn đọc vào object đã mở.
- **Trade-offs:** Không khóa writer, kiểm lại tăng chi phí.
- **Safety Impact:** Loại evidence khi quan sát thay đổi.
- **Performance Impact:** Chunked và FD cap.
- **Implementation Consequences:** Caller truyền purpose, không giữ handle trong result.
- **Validation Required:** Mutation, special files, cancellation.
- **Status:** Needs Validation

### Decision ID: ADR-003

- **Topic:** Symlink và volume boundary.
- **Current Proposal:** So ancestry và device.
- **Problem:** Leaf no-follow và string prefix thiếu bảo vệ ancestor.
- **Options:** Enumerator URL; descriptor-relative walk.
- **Recommended Decision:** Descriptor theo từng component, root/mount lease, prune unknown, bundle riêng.
- **Rationale:** Kiểm scope lúc xuống nhánh.
- **Trade-offs:** Một số volume chỉ đọc metadata hoặc Partial.
- **Safety Impact:** Giảm vượt root và symlink.
- **Performance Impact:** Bounded cursor/FD; thêm stat khi cần.
- **Implementation Consequences:** Root policy và typed issues.
- **Validation Required:** Ancestor rename, mount detach, alias, case.
- **Status:** Needs Validation

### Decision ID: ADR-004

- **Topic:** Scan concurrency.
- **Current Proposal:** Giới hạn job và I/O theo volume.
- **Problem:** Task per-file và blocking pool gây nghẽn.
- **Options:** Serial; per-module pool; scheduler chung.
- **Recommended Decision:** Scheduler chung với worker hữu hạn và budget theo volume/CPU/FD.
- **Rationale:** Quản lý cạnh tranh tập trung.
- **Trade-offs:** Chờ permit khi tải cao.
- **Safety Impact:** Cho hủy và không chạy cleanup song song.
- **Performance Impact:** Budget khởi điểm cần tuning.
- **Implementation Consequences:** Structured tasks nối bounded blocking workers.
- **Validation Required:** Throughput, saturation, cancel in-flight.
- **Status:** Proposed

### Decision ID: ADR-005

- **Topic:** Result deduplication.
- **Current Proposal:** Merge theo identity.
- **Problem:** Path, alias, clone và overlap có semantics khác.
- **Options:** Merge path; merge hash; observation + identity.
- **Recommended Decision:** Giữ provenance theo path, unique physical accounting theo epoch, clone riêng.
- **Rationale:** Không mất category nhưng không cộng alias.
- **Trade-offs:** Allocated vẫn có shared blocks.
- **Safety Impact:** Conflict loại khỏi total proposal.
- **Performance Impact:** Cần index bổ sung.
- **Implementation Consequences:** Canonical row và counts có coverage.
- **Validation Required:** Alias xuyên nhóm, clone, snapshot conflict.
- **Status:** Proposed

### Decision ID: ADR-006

- **Topic:** Memory và storage.
- **Current Proposal:** Batch, pagination, cân nhắc SQLite.
- **Problem:** Metadata cỡ lớn vượt RAM.
- **Options:** RAM; SQLite luôn; spill theo budget.
- **Recommended Decision:** Spill lúc gần 32 MiB hoặc 20k observations, giới hạn cache và spool.
- **Rationale:** Giữ setup nhẹ cho scan nhỏ.
- **Trade-offs:** I/O và migration khi vượt ngưỡng.
- **Safety Impact:** Failure giữ committed batches, privacy app-private.
- **Performance Impact:** Ổn định working set là mục tiêu cần đo.
- **Implementation Consequences:** Single writer, keyset, quota và TTL.
- **Validation Required:** Large, full disk, migration atomic, RSS.
- **Status:** Proposed

### Decision ID: ADR-007

- **Topic:** Cleanup transaction.
- **Current Proposal:** Preview rồi execute tuần tự.
- **Problem:** Stale selection và crash có kết quả khó xác định.
- **Options:** Immediate; mutable selection; preview token.
- **Recommended Decision:** Preflight rồi confirm token dùng một lần, verify từng item, journal intent/outcome khi có mutation.
- **Rationale:** Bind intent và theo dõi partial.
- **Trade-offs:** Không atomic toàn lô.
- **Safety Impact:** Indeterminate không replay.
- **Performance Impact:** Một mutation tại một thời điểm.
- **Implementation Consequences:** Cleanup là owner Trash, store receipts riêng.
- **Validation Required:** Replay, cancel, lỗi/crash và expiry.
- **Status:** Proposed

### Decision ID: ADR-008

- **Topic:** Trash API và TOCTOU.
- **Current Proposal:** Recheck rồi URL Trash.
- **Problem:** Khoảng cách kiểm và OS resolve không khóa identity.
- **Options:** URL Trash; staging rename; khóa và handoff Finder.
- **Recommended Decision:** Khóa direct Trash, chỉ mở Finder để user review cho tới khi có contract đạt threat model.
- **Rationale:** API công khai nhận URL.
- **Trade-offs:** Giảm capability ban đầu.
- **Safety Impact:** Fail-closed cho đường write chưa chứng minh.
- **Performance Impact:** Chỉ có chi phí revalidation ở prototype.
- **Implementation Consequences:** Adapter production đóng; không permanent fallback.
- **Validation Required:** Fixture URL behavior và race, không xem repeated checks là bảo đảm.
- **Status:** Blocked

### Decision ID: ADR-009

- **Topic:** Directory/package cleanup.
- **Current Proposal:** Regular first, cây verify sau.
- **Problem:** Descendants ẩn/lỗi/thay đổi ngoài preview.
- **Options:** Move tree; regular only; tree gate riêng.
- **Recommended Decision:** Khóa directory/package mutation tới khi có full-tree policy và binding lúc commit.
- **Rationale:** Một thao tác ảnh hưởng cả cây.
- **Trade-offs:** Uninstaller ban đầu chỉ inventory/review.
- **Safety Impact:** Không kéo theo node chưa xét.
- **Performance Impact:** Tránh cây snapshot đắt ở baseline.
- **Implementation Consequences:** Discovery package vẫn theo read policy.
- **Validation Required:** Package hidden, child swap, mount boundary.
- **Status:** Blocked

### Decision ID: ADR-010

- **Topic:** Classification policy.
- **Current Proposal:** Fail-closed theo scanner.
- **Problem:** Chiều ưu tiên và evidence chưa rõ.
- **Options:** Scanner quyết định; central policy.
- **Recommended Decision:** Policy thuần trên evidence với Protected override, thiếu chứng cứ Unknown.
- **Rationale:** Rule dùng được cả scan và execute.
- **Trade-offs:** Có thể tăng Unknown.
- **Safety Impact:** User confirmation không vượt protection.
- **Performance Impact:** Ít I/O trong policy.
- **Implementation Consequences:** Versioned reason/evidence/eligibility.
- **Validation Required:** False safe, rule conflict, stale config.
- **Status:** Proposed

### Decision ID: ADR-011

- **Topic:** Duplicate Finder.
- **Current Proposal:** Size, partial, full, verify.
- **Problem:** Collision, data phụ, file đổi, keeper mất.
- **Options:** Full hash tất cả; staged hash + byte compare.
- **Recommended Decision:** Size buckets, partial/full SHA-256, byte compare verified, user keeper.
- **Rationale:** Lọc sớm và xác nhận byte.
- **Trade-offs:** Đọc lại bucket giống nhau, chỉ xác nhận data fork.
- **Safety Impact:** Keeper và candidate revalidate; không chỉ hash.
- **Performance Impact:** Budget/chunk/spill.
- **Implementation Consequences:** Result chứa digest scope và coverage.
- **Validation Required:** Collision, fork mismatch, mid-read edit.
- **Status:** Proposed

### Decision ID: ADR-012

- **Topic:** Similar Image Finder.
- **Current Proposal:** ImageIO thumbnail và hashes.
- **Problem:** Memory decode, recall, nhóm bắc cầu.
- **Options:** Exhaustive; shortlist bounded.
- **Recommended Decision:** Budget nguồn/thumbnail, pHash/dHash/aHash và aspect shortlist, đại diện rõ.
- **Rationale:** Hạn chế chi phí, đo recall.
- **Trade-offs:** Có thể miss candidates; nhãn suy luận.
- **Safety Impact:** Review-only; exact qua duplicate.
- **Performance Impact:** Một decode, byte LRU.
- **Implementation Consequences:** Format allowlist sau validation.
- **Validation Required:** Dataset, decoder peak, EXIF, recall.
- **Status:** Needs Validation

### Decision ID: ADR-013

- **Topic:** Scanner lifecycle.
- **Current Proposal:** Coordinator phát sự kiện và cancellation.
- **Problem:** Event mất subscriber và result cũ.
- **Options:** Callback tự do; session có state + events.
- **Recommended Decision:** Session supervisor có một terminal, batch commit và query lại generation.
- **Rationale:** UI cập nhật nhất quán.
- **Trade-offs:** Drain syscall có thể chậm.
- **Safety Impact:** Hủy dừng cấp việc mới.
- **Performance Impact:** Batch bounded và progress throttle.
- **Implementation Consequences:** Scanner capability/config immutable, read-only.
- **Validation Required:** Cancel, disconnect, race terminal.
- **Status:** Proposed

### Decision ID: ADR-014

- **Topic:** Smart Scan aggregation.
- **Current Proposal:** Tổng hợp scanner và overview.
- **Problem:** Category total cộng overlap.
- **Options:** Cộng totals; aggregate canonical leaves.
- **Recommended Decision:** Shared walk khi policy tương thích, aggregate unique leaves và tách overview.
- **Rationale:** Giữ provenance và số liệu reconcile.
- **Trade-offs:** Shared walk giới hạn bởi scope.
- **Safety Impact:** Overview/Trash excluded khỏi Smart Select.
- **Performance Impact:** Bớt walk trùng, cần index.
- **Implementation Consequences:** Summary tính từ store committed.
- **Validation Required:** Nested roots, hard links, protected conflict.
- **Status:** Proposed

### Decision ID: ADR-015

- **Topic:** Errors và partial.
- **Current Proposal:** Batch + issue.
- **Problem:** Skip và lỗi chưa có coverage semantics.
- **Options:** Throw toàn bộ; best effort im lặng; issue typed.
- **Recommended Decision:** Typed issue, bounded samples, preserve committed batches và coverage.
- **Rationale:** Caller biết phần chưa nhìn thấy.
- **Trade-offs:** Tổng có thể chỉ là lower bound.
- **Safety Impact:** Thiếu dữ kiện liên quan thì deny.
- **Performance Impact:** Counters gộp tránh mảng lỗi lớn.
- **Implementation Consequences:** Terminal complete/partial/cancelled/failed.
- **Validation Required:** Denied, quota, removed, cancellation.
- **Status:** Proposed

### Decision ID: ADR-016

- **Topic:** Empty Trash.
- **Current Proposal:** Hành động tách Smart Select.
- **Problem:** Phạm vi volume và API vĩnh viễn chưa rõ.
- **Options:** Finder handoff; native execution có xác nhận riêng.
- **Recommended Decision:** Baseline handoff, block execution trong app tới khi có contract.
- **Rationale:** Xác nhận và quyền cần ranh giới riêng.
- **Trade-offs:** Không có in-app empty ban đầu.
- **Safety Impact:** Tránh xóa vĩnh viễn không xác định scope.
- **Performance Impact:** Không có nền job purge.
- **Implementation Consequences:** Luồng riêng, không tái dùng move transaction.
- **Validation Required:** API public, scope và report OS.
- **Status:** Blocked

## Evidence update · post-push hardening

- ADR-001/002/003 remain **Needs Validation**. APFS fixtures exercise nested directory escape, closed-branch revalidation, root substitution and cancellation, but do not prove live mount epochs, arbitrary races, or external filesystem semantics.
- ADR-005/006/013/015 remain **Proposed**. Current implementation carries mount identity in hard-link accounting, caps directory evidence and reports resource exhaustion. SQLite spill and the full scan contract remain pending.
- ADR-008/009/016 remain **Blocked**. The hardening retains the read-only baseline. [Validation Results](VALIDATION_RESULTS.md).
