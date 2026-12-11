# Scan Engine Design

## Contracts

| Type | Contract |
|---|---|
| ScanRequest | Scoped roots, scanner IDs, mục đích, immutable config đã kiểm tra, policy version và budgets. Ngưỡng metadata, content formats và exclusions có version. |
| Scanner capability | Root types, metadata cần, content purpose, lớp workload, coverage semantics. Bắt đầu từ context chỉ đọc; trả batch observations/evidence và issue. |
| ScanSession | ID, request, root leases, supervisor task, store generation. Một phiên foreground tại một thời điểm ban đầu. |
| ScanEvent | started, progress, batchCommitted(generation), issueSummary và một terminal event. State store có terminal dù subscriber đã rời. |
| ScanProgress | Entry visited, eligible, skipped, error, inFlight, bytesRead và result count. Eligible là đủ điều kiện đưa vào bước phân tích, không cấp cleanup. Terminal dispositions của visit có thể là matched, filtered, skipped hoặc error. |
| ScanResult | Observations, classification, eligibility, evidence, ScannerID, EntrySnapshot và coverage. Result không phải authorization. |
| ScanIssue | Phase, reason, native code, scope, count, bounded samples và tác động coverage. |
| ScanSummary | Scanner outcomes theo ID, coverage theo root, số mục unique, số liệu dung lượng, issue counts, phiên bản cấu hình và terminal reason. |

Session đi queued → running → complete, partial, cancelled hoặc failed. Cancelled giữ batch đã commit và ghi partial coverage nếu có. Partial dành cho lần quét kết thúc còn thiếu coverage. Failed khi không có kết quả usable và đã gặp lỗi chặn. Scanner ghi trạng thái riêng. Lỗi nhánh không làm mất batch thành công của scanner khác. Hủy chặn cấp việc mới, truyền token đến walker, worker, spill và adapter. Kiểm tra tại mỗi entry/chunk và trước enqueue. Syscall/decode đang chạy có thể kết thúc muộn; lease chỉ đóng sau drain. Batch commit nguyên tử hoặc bỏ toàn batch.

Coordinator dùng structured tasks và worker hữu hạn cho blocking I/O ở ngoài MainActor, không tạo task theo file. Giới hạn toàn phiên, per-volume và lớp CPU, cấp cả read bytes/FD budget khi lấy việc. Progress phát snapshot đã gộp tối đa theo budget tài liệu storage, terminal và commit generation luôn có thể truy vấn lại. Hiện số lượng/count theo bước và các scanner đang chạy; chỉ dùng phần trăm cho mẫu số cố định cùng bước, thí dụ bytes của tập hash đã chốt.

## Tổng hợp

Observation key gồm scanner + path identity + snapshot generation. Cùng URL/entry ở nhiều category giữ provenance; UI dùng canonical row và facets. FS giữ physical ID theo mount epoch: alias không cộng allocated hai lần, descendant summary không được cộng cùng leaf; nếu snapshot cùng khóa mâu thuẫn, loại khỏi tổng đề xuất và ghi issue. Không collapse clone theo digest. Logical theo pathname khi trình bày cây; logical theo unique physical candidate khi báo tổng cleanup. Allocated theo unique physical ID biết được, kèm coverage và attribution ổn định theo thứ tự path cho hard link. Unknown không nhập như zero. Không suy diễn block thu hồi. Khóa path không bị lower-case chung cho mọi volume.

Smart Scan lập plans cho junk/cache/logs, app junk, Xcode và Trash, thêm overview Large/Duplicate/Apps/Startup. Chia sẻ traversal khi root binding, exclusions và read policy tương thích, fan-out metadata rồi giữ provenance. Overview mang mục đích read-only và không nằm trong potential cleanup. Policy xét evidence hợp nhất theo precedence, một finding Protected sẽ chặn item cùng binding. Dùng aggregate từ leaf đã reconcile; không cộng category totals. Khi không chứng minh được identity duy nhất, aggregate chỉ báo subtotal xác minh được.

## Scanner profiles

FS là Filesystem Engine, PI là Platform Integration, PE là Policy Engine. Các mức dưới đây còn phụ thuộc policy version và release gate.

| Scanner | Trách nhiệm, input → output | Metadata và content | Policy, eligibility và nguy cơ | Dependencies và tests |
|---|---|---|---|---|
| Smart Scan | Request đa root → summary + facets | Chia sẻ metadata và dùng content capability theo module | Overview read-only; sai số overlap | Coordinator/PE; root lồng, mixed failure, cancel |
| System Junk | Root logs/temp → observation có owner và activity | Type, timestamps, owner, flags; không đọc log mặc định | Evidence tái tạo và inactivity; system protected, active unknown | FS/PE; stale, đang ghi, special, denied |
| User Cache | Root cache đã biết → regenerated candidate | Owner, root binding, local flags; metadata | Safe tiềm năng khi quy tắc owner/lifecycle khớp; app state protected | FS/PE; provider, shared, DB giả đuôi cache |
| Browser/App Junk | Profile và cache bounds → evidence theo app/version | Metadata và manifest nhỏ đã cho phép; giữ session data ngoài content reads | Review hoặc Safe theo chứng cứ cụ thể, cookie/profile Protected | FS/PI/PE; browser live, orphaned profile |
| Developer/AI Cache | Root tool được cấp → cache observation | Metadata; optional bounded local manifest | Tách build/cache tái tạo khỏi source, model, hội thoại và VM; unknown khi tool config mơ hồ | FS/PE; custom cache, daemon live |
| Xcode Junk | Dev root → artifact/archives/device labels | Metadata, manifest nhỏ và trạng thái tool nếu có | Archive/source Protected, active simulator Protected, UNKNOWN nếu build state thiếu | FS/PI/PE; active build, archive, redirected path |
| Mail Attachments | Root tải → provenance/coverage | Metadata cục bộ; không đọc mail store hay kéo cloud | Protected hoặc Unknown đến khi chứng minh authoritative copy và sync | FS/PE; draft/offline, denied |
| Trash | Root Trash đọc được → inventory + coverage | Metadata; roll-up nếu đủ coverage | Review inventory, không cấp cleanup credential | FS/PE; nhiều volume, denied, bỏ Smart Select |
| App Uninstaller | App roots → bundle + related evidence | Bundle ID, owner, bounded Info/receipt/entitlement | Shared/system/self Protected; package inventory, mutation blocked | FS/PI/PE; ID trùng, helper, root thiếu |
| Large & Old | Home hoặc root chọn → page sort size/age | Size, mtime, loại; metadata only | Review; personal-root policy chặn cleanup tự động/nội app theo thiết kế ban đầu | FS/PE/store; sparse, age biên, shard lớn |
| Duplicate | Root → verified groups + keeper intent | Size/time/link/type, partial/full hash và byte compare | Review; phải giữ keeper và revalidate cả hai, hard link blocked | FS/CryptoKit/PE/store; collision, file đổi, alias, lost keeper |
| Similar Images | Root → scored groups + nhãn | Format/dimensions/orientation, thumbnail giới hạn; exact qua pipeline Duplicate | Review-only, tương tự không cấp cleanup; hạn chế decoder và shortlist | FS/ImageIO/PE; ảnh xoay, crop, burst, oversize, recall |
| Orphan | Root + inventory có coverage → owner evidence | Bundle ID, bounded manifest/receipt/lịch sử gỡ | Quan hệ dương mới vào Review; inventory thiếu chuyển Unknown, shared Protected | FS/PI/PE; ổ offline, helper, alias tên |
| Space Lens | Root → tree roll-up có coverage | Logical/allocated, type, physical IDs; metadata only | Read-only; no-follow, same mount; subtotal partial | FS/store; sparse, clone, hard link nhiều nhánh |
| Startup | Root launch và app-owned API → configured/observed | Bounded plist local, trạng thái PI | Read-only, tách cấu hình khỏi đang chạy | FS/PI; plist malformed, timeout, domain trùng |
| Performance | Sampling intent → CPU/memory/disk/battery/process | Counters, timestamps, sample delta; không đọc dữ liệu file cá nhân | Read-only, privacy và polling budget | PI; PID reuse, warmup, sleep, stop |
| Security | Read-only check → enabled/disabled/unknown + provenance | API/status output bounded; không đọc secret | Read-only; UNKNOWN khi permission/parser/OS thiếu | PI; fixture trạng thái, timeout và quyền |
| Maintenance | Chờ phạm vi → diagnostic contract nếu được chốt | UNKNOWN; ưu tiên metadata và OS status | Read-only mặc định; mutation Blocked | PI; fixture theo phạm vi đã duyệt |

## Làm rõ contract · chờ ADR-013/015

Subscriber disconnect không tự hủy session. Cancel có nghĩa ngừng cấp batch mới, cho phép batch đã vào commit nguyên tử kết thúc hoặc rollback, rồi drain và publish terminal state một lần. Commit chỉ công bố generation sau khi toàn batch visible. Terminal state truy vấn được trong vòng đời của phiên; chỉ phần đã persist mới có thể dùng làm lịch sử sau restart. Khi root binding mất, giữ kết quả lịch sử nhưng đánh dấu evidence của root invalid cho selection, không lặng lẽ tái dùng sau remount. Unknown là trạng thái chứng cứ của item, coverage Partial thuộc scope quét. [Validation C/D](PHASE_2_VALIDATION_PLAN.md).
