# Architectural Review

## Kết luận

**Approved with Conditions.** Phương án Phase 1 đủ để chuyển sang thiết kế Phase 2 và lập kế hoạch validation. Gate nghiệm thu Phase 2 còn mở. Điều kiện trọng yếu là thống nhất contract root/identity và chấp nhận bằng văn bản rằng đường thực thi Trash mặc định bị khóa cho đến khi có phương án đạt threat model. Kiến trúc giữ các nguyên tắc tốt từ nghiên cứu gồm metadata-first, scheduler giới hạn, review rõ ràng, Trash tập trung và số liệu dung lượng tách biệt.

Đã đọc toàn bộ [Reference Analysis](REFERENCE_ANALYSIS.md), [Scanner Benchmark](SCANNER_BENCHMARK.md) và [Project Status](PROJECT_STATUS.md). Cây tham chiếu cục bộ là [MClean](../../References/MClean), nằm cạnh repository MacCare và cần có trong workspace để mở các liên kết nguồn. Phân tích CleanMyMac X dựa trên tài liệu công khai. MacCare giữ thiết kế độc lập, không lấy code, luật, asset, dependency hay thương hiệu tham chiếu.

## Findings

| ID | Mức | Nhóm | Bằng chứng và tác động | ADR |
|---|---|---|---|---|
| F01 | Critical | Policy/Cleanup | CleaningEngine phân giải lại URL trước Trash; AppUninstaller kiểm identity riêng. Kiểm tra và thao tác theo tên vẫn là hai bước, nên đối tượng được di chuyển có thể khác đối tượng được duyệt. | 007, 008 |
| F02 | Critical | Filesystem | SpaceLensEngine dùng device trong tập dedup hard link; nhánh đệ quy đã kiểm tra không áp ranh giới device theo root. Kiểm tra prefix hoặc leaf riêng lẻ không giữ được ancestry. | 001–003 |
| F03 | High | Policy/Cleanup | Candidate thư mục thường là tổng đã đo; descendants bị skip hoặc thay đổi làm preview không đại diện cho cả cây sẽ bị di chuyển. | 009 |
| F04 | High | Scan | AppState cộng totalSize theo category. Root lồng, hard link và kết quả overview cần quy tắc tính khác nhau. | 005, 014 |
| F05 | High | Storage | ScanEngine và SpaceLensEngine materialize children; DuplicateFinder giữ map ứng viên theo size. Giới hạn worker không giới hạn bộ nhớ kết quả. | 006 |
| F06 | High | Scanner | AppPathFinder dò theo độ sâu và matching; AppState suy luận orphan theo inventory hiện có. Tên, receipt đơn lẻ và inventory thiếu quyền chỉ là tín hiệu. | 010 |
| F07 | High | Scan | MClean dùng số category hoàn tất để tính tiến độ. Lỗi metadata bị bỏ qua ở một số nhánh; hợp đồng đề xuất chưa xác định mất độ phủ và commit partial. | 013, 015 |
| F08 | Medium | Perf/Test | DuplicateFinder hash đầy đủ các nhóm va kích thước. SimilarPhotoFinder dùng thumbnail 256, giới hạn 500 ảnh và so quanh seed. Cần đo I/O, recall và chi phí decode nội bộ. | 011, 012 |
| F09 | Medium | Perf/Test | PerformanceInspector dùng detached task và đọc plist qua URL. ProtectionAudit có timeout và Unknown. Cần contract hủy, giới hạn input và fixture cho từng adapter. | 004, 013, 015 |
| F10 | Medium | Module | Phase 1 đặt Policy và Cleanup chung một hàng; chưa chỉ rõ ai có quyền ghi kết quả và ai sở hữu lệnh Trash. Nếu UI hoặc scanner xây candidate đã cấp quyền sẽ xuất hiện đường tắt. | 007, 010, 013 |
| F11 | Low | Module | Link source của tài liệu Phase 1 dùng đường tương đối trước khi di chuyển. Đã cập nhật theo bố cục workspace và xác minh đích cục bộ. | — |

Nguồn kiểm tra quan trọng. [ScanEngine](../../References/MClean/MClean/Services/ScanEngine.swift) · [CleaningEngine](../../References/MClean/MClean/Services/CleaningEngine.swift) · [AppState](../../References/MClean/MClean/ViewModels/AppState.swift) · [AppPathFinder](../../References/MClean/MClean/Logic/Scanning/AppPathFinder.swift) · [DuplicateFinder](../../References/MClean/MClean/Services/DuplicateFinder.swift) · [SimilarPhotoFinder](../../References/MClean/MClean/Services/SimilarPhotoFinder.swift) · [SpaceLensEngine](../../References/MClean/MClean/Services/SpaceLensEngine.swift) · [PerformanceInspector](../../References/MClean/MClean/Services/PerformanceInspector.swift) · [ProtectionAudit](../../References/MClean/MClean/Services/ProtectionAudit.swift) · [AppUninstaller](../../References/MClean/MClean/Services/AppUninstaller.swift).

## Dependency graph và ownership

Mũi tên chỉ phụ thuộc. Đây là ranh giới logic, có thể dùng folder và access control trong một target ban đầu.

```mermaid
graph TD
 UI[SwiftUI] --> VM[ViewModel]
 VM --> SC[Scan Engine]
 VM --> CL[Cleanup Engine]
 SC --> SM[Scanner Modules]
 SC --> ST[Storage]
 SC --> PO[Policy Engine]
 SM --> FS[Filesystem Engine]
 SM --> PL[Platform read adapters]
 CL --> PO
 CL --> FS
 CL --> ST
 CL --> TR[Platform Trash adapter]
 FS --> PI[Platform access adapter]
 SC --> CO[Core]
 CL --> CO
 PO --> CO
 ST --> CO
 SM --> CO
 FS --> CO
 PL --> CO
 TR --> CO
 PI --> CO
```

| Module | Trách nhiệm |
|---|---|
| Core | Value types dùng chung, clock, cấu hình, lỗi và logging. Composition root ở entry point của app ghép các module và nằm ngoài Core. |
| Filesystem | Root lease, metadata, walk, verified handles, typed issues. Chỉ đọc đối tượng nguồn. |
| Scan Engine | Session, scheduler, progress, policy classification và tổng hợp. Registry nhận scanner theo capability, thêm scanner qua đăng ký và rule có phiên bản. |
| Scanner Modules | Đọc bằng scope/budget được cấp và trả observation/evidence; không nhận quyền Trash hay quyền ghi Storage. |
| Policy | Hàm đánh giá trên evidence và snapshot được engine cấp, giữ precedence và policy version. |
| Cleanup | Preview, xác nhận, revalidation, kết quả từng mục. Chủ sở hữu duy nhất của Trash adapter. |
| Storage | Batch, chỉ mục, pagination và lifecycle. Scan Engine ghi kết quả; Cleanup đọc snapshot và ghi transaction riêng. |
| Platform Integration | Root access và adapter cho API theo OS, Trash, inventory, diagnostics. Chỉ tạo seam ở nơi có quyền, lỗi OS hoặc cần fixture. |
| ViewModel / SwiftUI | Intent, page read qua engine, trạng thái màn hình trên MainActor. UI giữ ID và snapshot hiển thị, scanner không gọi UI. |

Graph đề xuất không có vòng dependency. Tránh đặt traversal hoặc orphan heuristics vào coordinator, và giữ Policy độc lập với I/O để cùng rule dùng được lúc scan và execute. Foundation/Darwin, CryptoKit, ImageIO/CoreGraphics và AppKit là hướng tích hợp; mỗi adapter cần xác minh API/dữ liệu trên macOS 13 theo ma trận test. Trash nhận URL và Apple không công bố tham số identity kỳ vọng. [Apple FileManager.trashItem](https://developer.apple.com/documentation/foundation/filemanager/trashitem%28at%3Aresultingitemurl%3A%29?changes=_1).

## Quyết định mở

**2 Critical, 5 High, 3 Medium, 1 Low.** Ưu tiên validation root/mount, pre/post-read identity, ngân sách bộ nhớ và ImageIO. **Blocked** đối với direct Trash theo threat model hiện tại, cleanup cả cây và Empty Trash do MacCare thực thi. **UNKNOWN** gồm độ phủ File Provider/TCC, inventory startup/security theo OS và phạm vi Maintenance. Xem [ADR](ARCHITECTURE_DECISIONS.md) và [gate Phase 2](PHASE_2_ACCEPTANCE_CRITERIA.md).


## Disposition sau consolidation

| Finding | Disposition hiện tại | Bằng chứng còn thiếu |
|---|---|---|
| F01 | Đã có phương án giảm thiểu ở mức thiết kế. Direct Trash Blocked, Finder chỉ mở mục để review. Finding còn mở cho mọi claim về direct mutation. | Reviewer ký baseline khóa, hoặc contract commit ràng buộc object đạt threat model và evidence riêng. Fixture qua một số tình huống chưa chứng minh atomicity. |
| F02 | Needs Validation. Duyệt theo lease, ancestry và mount, loại content evidence khi binding không chứng minh được. | Trace identity/mount, FD và coverage của A/B trên filesystem được hỗ trợ, sign-off ADR-001–003. |
| F03 | Contained by block. Directory/package chỉ inventory theo read policy. | Muốn mở cần chứng minh full-tree coverage và binding lúc commit, sau khi giải quyết F01. |
| F04 | Proposed. Tổng từ canonical leaves và unique physical identities trong coverage đã xác minh; giữ provenance. | Fixture overlap/hard link/clone và đối chiếu manifest. |
| F05 | Proposed. Bounded batches, pagination, spill và quota. | Trace RSS, queue, generation, quá quota và SQLite lỗi. |
| F06 | Proposed. Chứng cứ dương và coverage inventory trước Review. | Fixture owner không chắc, shared/helper và ổ offline; kiểm kết quả Unknown/Protected. |
| F07 | Proposed. Terminal duy nhất, commit nguyên tử, issue và coverage độc lập. | Barrier trace cancel/disconnect/terminal race và permission loss. |
| F11 | Đã sửa link cục bộ trong giới hạn workspace. | Liên kết MClean phụ thuộc bản source nằm cạnh repository. |

### Đối chiếu contract

Các điểm dưới đây là đề xuất làm rõ, chờ duyệt ADR tương ứng.

- Phase 1 mô tả luồng Trash tương lai. Gate hiện tại dùng baseline trong Security và Cleanup Policy, chỉ handoff Finder và giữ ADR-008/009/016 Blocked.
- Filesystem mô tả mất coverage, còn Policy đánh giá từng item. Unknown áp dụng khi thiếu chứng cứ của item. Partial mô tả phạm vi quét đã mất và có thể đi cùng terminal cancelled.
- Scan Engine giữ terminal và generation; Storage quy định tuổi đời kết quả. Giữ terminal trong phiên sống, phục hồi lịch sử đã persist khi có. Phiên chỉ giữ trong RAM có thể mất sau restart.
- Scan Engine chọn canonical row để hiển thị; accounting phân giải theo physical key. Hai cơ chế phục vụ hai phép tính và cần kiểm trên root lồng, case-sensitive volume và APFS clone.
- Budget hiện tại là đầu vào validation. Peak RSS toàn tiến trình bao gồm cả worker, decode và page cache, ngoài giới hạn 32 MiB cho result/index.

## Post-push hardening evidence

- **F02 — Critical, fixed for reproduced paths.** Directory change stamps are checked during enumeration and while unwinding errors. A bounded descriptor-relative replay checks previously closed directory branches before publication. A failed replay conservatively discards scan observations and byte totals, including on a cancelled or resource-limited pass. Live mount replacement, external filesystems, and atomic namespace containment remain outside verified scope. [Apple secure file operations](https://developer.apple.com/library/archive/documentation/Security/Conceptual/SecureCodingGuide/Articles/RaceConditions.html) · [Validation Results](VALIDATION_RESULTS.md).
- **F04/F05/F07 — High.** Hard-link accounting includes observed mount identity. Directory replay stores no additional open descriptors, caps observations at 4,096 and an estimated 512 KiB per root, and marks coverage partial on exhaustion. The UI flags a capped result list separately from incomplete metadata coverage.
- **F06/F09 — High/Medium.** Protection rules are shared between enumeration and review. Artifact hints remain Unknown without ownership/lifecycle evidence. Hashing checks cancellation between chunks; ImageIO checks immediately before and after synchronous thumbnail generation. The latter cannot interrupt an in-flight codec call.
