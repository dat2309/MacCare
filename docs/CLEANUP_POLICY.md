# Cleanup Policy

| Mức | Evidence và eligibility |
|---|---|
| Safe | Root và owner rõ, regular local file, rule tái tạo và trạng thái không hoạt động có chứng cứ; có thể đề xuất chọn nhưng vẫn cần gate và xác nhận |
| Review | Có lý do xem lại; chỉ chọn thủ công khi policy cho phép. Module/root read-only giữ Review để xem |
| Protected | Có rule bảo vệ theo identity, root, loại hoặc owner; luôn denied |
| Unknown | Metadata, provenance, quan hệ, quyền hoặc coverage chưa đủ để kết luận; denied tới lần đánh giá mới |

ScanResult chứa classification, reason, evidence có provenance và version, ScannerID, eligibility (candidate/review-only/denied), risk explanation và EntrySnapshot. Execution availability là trạng thái riêng và disabled trong baseline.

1. **Scan → Classification → Review.** Hợp nhất observations theo entry hiện hành, áp dụng precedence; user chọn mục và keeper khi phù hợp.
2. **Preview.** preview(selection, scanID) chốt IDs, loại overlap, giữ keeper, lưu selection digest, root generation, policy/config versions, snapshot, expiry, lý do và estimate.
3. **Revalidation → Confirmation.** Preflight lọc item stale và tạo preview mới nếu scope đổi. Token nội bộ dùng một lần, gắn đúng preview, không tồn tại qua relaunch.
4. **Execute.** execute(confirmedPreview) tuần tự hóa một transaction và chỉ gọi adapter khi gate mở. Trước từng call kiểm expiry, eligibility, identity, ancestry, quyền và keeper ngoài selection. Cancel ngừng cấp item mới, chờ kết quả call in-flight.
5. **Result.** Outcome từng item là moved, skipped (lý do), failed (lỗi), pending (chưa chạy) hoặc indeterminate (crash/OS không rõ). Khi có mutation, ghi intent trước call, outcome sau call. Retry qua scan/preview/xác nhận mới, không auto replay hoặc rollback.

Potentially reclaimable và selected là estimate theo unique candidate có coverage. Successfully moved ghi số mục và bytes theo snapshot, không đồng nghĩa block đã được trả. Actually reclaimed mặc định Unknown; chênh free space nếu đo được là toàn volume và có thể chịu tác động từ clone, snapshot hoặc tiến trình khác.

**Empty Trash** nằm ngoài Smart Select, Scan Engine và transaction move-to-Trash. Baseline cho mở Trash để người dùng tự thao tác trong Finder. Thực thi tự động là **Blocked** cho tới khi xác minh API công khai, phạm vi và xác nhận vĩnh viễn riêng. Không dùng permanent deletion khi Trash thất bại.

## Baseline Phase 2

Direct Trash, directory/package mutation và Empty Trash do MacCare thực thi tiếp tục Blocked. Preview hoặc Safe chỉ mô tả eligibility; token thiết kế chưa cấp đường gọi adapter trong baseline. Finder handoff chỉ mở mục để review, không phát mutation, không ghi moved. Luồng execute ở trên là contract dự kiến nếu có sign-off mở capability. Khi mất root binding hoặc generation thay đổi làm snapshot stale, từ chối token cũ và yêu cầu preview mới từ evidence hợp lệ. [Security Model](SECURITY_MODEL.md) · [Phase 2 Gate](PHASE_2_ACCEPTANCE_CRITERIA.md).
