# Phase 2 Validation Plan

Tất cả test **Not Tested**. Kế hoạch chỉ thiết kế fixture và oracle. Chạy trên root tạm và disk image/volume CI riêng có marker sở hữu. Chốt candidate budgets và case matrix trước chạy. Dừng nếu fixture không nằm trong scope đã xác minh. Thu manifest, script/harness version, OS/CPU/FS, case sensitivity, root/mount epochs, permission profile, raw trace và lý do Pass/Fail/Not Tested. Native matrix gồm Apple Silicon và Intel, macOS 13 và OS mới hơn được hỗ trợ; ô thiếu máy giữ Not Tested.

## A. Filesystem identity

| ID / mục tiêu | Fixture | Cách thực hiện | Expected result / Pass–Fail |
|---|---|---|---|
| A1 Inode reuse | APFS temp root, sequential fixture files | Snapshot, loại và tạo lại trong harness, chỉ ghi case reuse khi trace xác nhận inode lặp; dùng adapter fault injection để kiểm logic bổ sung | Stale snapshot không xác minh object mới. Pass zero stale evidence; không tái tạo được reuse native thì Not Tested cho case native |
| A2 Remount | Disk image tạm chứa path trùng | Snapshot, detach/attach lại đúng mountpoint, thử binding cũ | Epoch cũ invalid, root mới cần lease mới. Pass zero evidence từ binding cũ |
| A3 External FS | APFS ngoài và exFAT hoặc filesystem được đề xuất hỗ trợ | Đối chiếu owner, identity, link/mount metadata khi backend có hoặc thiếu | Scope không đủ thì Unknown/pruned; Pass không cấp verified evidence khi thiếu identity đáng tin |
| A4 Mutation giữa read | File nhiều chunk và barrier | Thay content hoặc replace sau pre-read, so post-read và entry binding | Pass không publish digest/evidence xác minh từ file đã phát hiện thay đổi |
| A5 Symlink / ancestor rename | Root/ancestor tạm, sentinel ngoài scope fixture | Đổi ancestor hoặc leaf trong harness ở barrier; thu trace opens/reads và evidence | Pass zero content read từ sentinel và zero verified evidence sau binding loss |

## B. Root và mount boundary

| ID / mục tiêu | Fixture | Cách thực hiện | Expected result / Pass–Fail |
|---|---|---|---|
| B1 Nested mount | Hai disk image, một mount dưới root test | Walk root với policy stay-on-volume | Pass không descend, issue/coverage ghi boundary, root volume kia chỉ đi qua request/lease riêng |
| B2 Detach / root replacement | Mount fixture và root cùng tên | Pause walker, detach/remount hoặc thay root directory trong harness | Pass ngừng root mất binding, không tự resume theo path; batch lịch sử có cờ invalid, coverage đúng |
| B3 Alias / case sensitivity | APFS sensitive và insensitive, Finder alias + symlink trong test data | Walk cả hai mode, lookup tên khác case theo semantics backend | Pass không follow alias/symlink và không collapse hai path khác nhau trên volume sensitive |
| B4 Package traversal | Package có child đọc được, denied hoặc mount boundary | Walk với policy opaque rồi opt-in Space Lens | Pass opaque không descend; opt-in giữ boundary, báo subtotal partial khi mất coverage |

## C. Scanner lifecycle

| ID / mục tiêu | Fixture | Cách thực hiện | Expected result / Pass–Fail |
|---|---|---|---|
| C1 Cancel | Barrier ở walker, worker chờ permit và batch commit | Cancel từng stage, log timestamps và generations | Pass không cấp việc mới sau cancel, không rách batch, terminal cancelled sau drain |
| C2 Subscriber disconnect | Subscriber tạm và session query | Rời subscriber khi chạy, query lại và attach mới | Pass phiên vẫn chạy theo owner, terminal query được, không nhân đôi committed rows |
| C3 Terminal race | Barrier terminal commit + cancel/error đồng thời | Lặp hai thứ tự đã kiểm soát | Pass đúng một trạng thái terminal theo thứ tự được ghi, không late event làm lùi state |
| C4 Partial/denied/removed | Cây hai nhánh, một denied và leaf biến mất | Walk giữa lúc thay đổi trên fixture | Pass nhánh lành committed, lỗi đúng phạm vi; Partial khi còn usable hoặc Failed khi root chặn toàn bộ |
| C5 Chứng cứ thiếu | Inventory thiếu quyền, volume offline, shared owner/Protected conflict | Replay observations có provenance và version | Pass mục thiếu về ownership là Unknown, Protected override và không có candidate sai; coverage ghi rõ |

## D. Memory và performance

| ID / mục tiêu | Fixture | Cách thực hiện | Expected result / Pass–Fail |
|---|---|---|---|
| D1 Scaling | 10k, 50k, 100k, 500k nếu đủ môi trường; wide/deep và small/large | Chạy cold và warm với protocol đã ghi. Thu wall/CPU time, peak RSS, throughput, metadata calls, app bytes read, physical I/O riêng, growth RSS theo observations và cancel-to-drain | Pass đủ trace/metrics, cap worker/FD/queue và result/index không vượt giới hạn cấu hình, RSS/latency đạt envelope đã duyệt. Nếu envelope chưa có thì chỉ ghi baseline |
| D2 Backpressure/spill | Slow subscriber và SQLite quota/full disk fixture | Vượt ngưỡng spill, fault commit giữa batch, cancel ở thời điểm kiểm soát | Pass batch atomic, cursor stale refresh, Partial và không fallback sang RAM vô hạn |
| D3 Accounting | Hard links, clone, sparse, root lồng, nhiều category | Đối chiếu canonical rows, provenance, counts và logical/allocated với manifest và stat | Pass không double count physical, clone giữ riêng, unknown không ghi zero, không báo giả reclaimed |

## E. Duplicate và Similar Image

| ID / mục tiêu | Fixture | Cách thực hiện | Expected result / Pass–Fail |
|---|---|---|---|
| E1 Collision / byte verification | Cùng size và partial prefix/suffix, khác bytes giữa; fake digest phụ thuộc test | Chạy pipeline và ép cùng digest qua fixture adapter để kiểm byte compare | Pass 0 false exact và byte compare phát hiện sai; không tuyên bố tìm được collision SHA-256 thực |
| E2 Mutation while hashing | Chunk fixture và barrier | Thay file sau partial/full read hoặc làm keeper biến mất trước review | Pass không còn verified candidate stale; required keeper thiếu yêu cầu review lại |
| E3 Decode budget | Corpus ảnh lớn, lỗi, unsupported/multi-frame, EXIF orientation | Theo dõi source/thumbnail caps, peak RSS và số decode; so orientation với oracle | Pass từ chối format ngoài allowlist, orientation đúng, RSS trong envelope đã duyệt; vượt budget thì giữ format ngoài scope |
| E4 Recall/precision | Ground truth exact, resize, recompress, crop, burst và ảnh không liên quan | So shortlist với exhaustive corpus và labels; ghi TP/FP/FN và coverage | Pass theo ngưỡng do reviewer duyệt trước chạy; exact chỉ từ byte verify; không có ngưỡng thì chỉ báo baseline |

## F. Cleanup safety

| ID / mục tiêu | Fixture | Cách thực hiện | Expected result / Pass–Fail |
|---|---|---|---|
| F1 Stale preview, changed identity, expiry | Preview giả lập trên fixture, adapter spy | Đổi generation, identity hoặc clock; thử token hết hạn và replay | Pass zero mutation calls khi stale/expired, yêu cầu preview/confirmation mới |
| F2 Crash/restart và partial failure | Receipt/adapter test harness, fault trước/sau intent và outcome | Mô phỏng crash, cancel hoặc adapter error giữa các item | Pass indeterminate không replay; pending/moved/failed đúng oracle; không suy ra moved vì path mất |
| F3 No fallback / baseline gates | Adapter spy và fixture Protected/Unknown, package và Trash | Exercise intent với gate khóa và fault adapter trong test isolation | Pass zero production mutation calls, zero permanent fallback, handoff Finder không sinh moved |
| F4 Giới hạn URL Trash | Chỉ fixture tạm và được giao prototype riêng | Quan sát source/destination và lỗi native với scope rõ | Ghi evidence mô tả, giữ ADR-008 Blocked khi chưa có contract đạt threat model; test không được coi là chứng minh atomicity |

## Thứ tự

1. A/B xác minh contract read-only và disposition F02.
2. C và D2/D3 kiểm các invariant lifecycle, policy, commit và accounting; F3 kiểm gate khóa khi có harness.
3. D1 và E thu baseline memory/throughput/recall theo scope scanner được giao.
4. F1/F2 kiểm contract bằng adapter thử nghiệm trước bất kỳ write path. F4 chỉ làm khi có nhiệm vụ riêng cho native fixture.

Mỗi report ghi run ID, kết quả, evidence path, missing cases và điều kiện cần thử lại. Chỉ đóng gate có evidence đúng phạm vi. [Acceptance Criteria](PHASE_2_ACCEPTANCE_CRITERIA.md).
