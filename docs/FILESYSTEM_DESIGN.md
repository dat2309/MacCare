# Filesystem Design

## Contract

| API | Input | Output và ownership |
|---|---|---|
| walk(root, policy) | Root lease, quyền read, cutoff về độ sâu, volume, package, provider và quota | Pull batch gồm metadata hoặc FilesystemIssue, kết thúc với coverage. Consumer chậm tạo backpressure. Lease và cursor đóng khi kết thúc hoặc hủy. |
| snapshot(at) | Root lease + path components tương đối | EntrySnapshot tươi đọc theo root, hoặc issue có phase, domain/code và phạm vi bị ảnh hưởng. |
| openVerified(snapshot) | Snapshot, root lease còn hiệu lực, purpose đã được scanner capability cho phép | Handle read-only có lifetime giới hạn, metadata thực của handle và bước verify khi kết thúc đọc. Scanner dùng closure/lifetime scopes và không giữ handle trong result. |

Path identity là RootID + components và tên hiển thị tại lúc quét. Physical identity là device + inode trong mount epoch của phiên. EntrySnapshot ghi cả hai, parent/root binding, file type, logical bytes, allocated bytes có thể thiếu, mtime/ctime độ phân giải hệ thống, link count, owner, flags, symlink state, nguồn metadata và thời gian. Dùng birth time hoặc generation khi backend cung cấp đáng tin để củng cố so sánh. File ID có thể tái sử dụng, thay mount hoặc có semantics khác ở filesystem ngoài; đối chiếu metadata chỉ phát hiện các thay đổi quan sát được. Unknown identity chỉ hỗ trợ hiển thị với độ tin cậy thấp.

## Traversal và verified reads

- Platform access adapter giữ lease gắn với root được chọn. Cân bằng start/stop cho security-scoped URL nếu thực sự lấy scope. TCC, sandbox và quyền POSIX là các lớp riêng; báo access denied với mã gốc, chỉ gán nguyên nhân TCC khi có chứng cứ. Stale bookmark hoặc remount yêu cầu bind lại và phiên mới. [Apple App Sandbox file access](https://developer.apple.com/documentation/security/accessing-files-from-the-macos-app-sandbox?changes=_4).
- Duyệt theo descriptor thư mục và từng tên tương đối, không chấp nhận absolute path, thành phần . hoặc .. từ caller. Thẩm định ancestry từ anchor đến root và từng directory, kiểm tra lại root binding trước khi xuất/chấp nhận evidence nhạy cảm. Kiểm qua metadata no-follow và descriptor thực sau open; no-follow riêng trên leaf không bảo vệ ancestor. Dùng root mount context và device; volume identity tùy backend, prune qua mount boundary hoặc khi chưa chứng minh được boundary. Root ngoài được cấp quyền là scan riêng; mất mount đánh dấu coverage thiếu.
- Duyệt theo cursor giới hạn, bounded depth/FD và tập directory ID theo mount để tránh vòng/lặp root, dùng spill hoặc trả Partial khi hết budget. Không giữ mảng con toàn thư mục. Symlink và Finder alias là mục quan sát, không resolve target để quét. Package mặc định opaque; Space Lens chỉ đo nội dung theo policy read riêng với cùng ranh giới, thiếu quyền trả subtotal có cờ incomplete. Mount relocation/ancestor move có thể làm descriptor còn trỏ đúng object nhưng lệch vị trí ban đầu; khi phát hiện thì bỏ evidence cleanup.
- Chỉ đọc nội dung regular local file sau metadata filter, khi hash, ảnh hoặc parse bounded thật sự cần. Mở qua directory đã kiểm với no-follow, tránh block ở special file và đối chiếu fstat trước khi đọc. Kiểm lại fstat và path binding sau lượt đọc; mismatch/replaced/removed loại khỏi kết luận. Đọc các chunk qua handle đó. Cơ chế này chưa chứng minh snapshot bất biến trước concurrent writers; digest và evidence chỉ có giá trị trong phạm vi phiên. NEEDS VALIDATION cho semantics Darwin trên APFS và external filesystems.
- Placeholder/dataless và provider-managed đánh dấu riêng từ flags/resource metadata đã xác minh theo OS. Cloud state unknown trong root provider thì chỉ dùng metadata đã có và bỏ content read; tuyệt đối tránh fetch để scan. Giữ missing allocated size là unknown. Sparse file có logical size lớn hơn blocks. Hard links dùng một physical ID cho accounting và bị từ chối cleanup ban đầu. APFS clones có thể là nhiều inode chia sẻ block; allocated là số báo theo file, không đo block duy nhất.

## Coverage

FilesystemIssue có phase, reason, native code, root, scope leaf/subtree, count và mẫu path giới hạn. Phân biệt policy skip dự kiến với mất coverage do denied, vanished, metadata bất nhất, volume detached, quota hoặc OS error. Child lỗi cho phép đi tiếp, root không mở được kết thúc failed nếu không có kết quả usable. Coverage partial giữ subtotal và snapshot đã commit, cùng lý do. Không insert một file bị thay đổi giữa các bước như kết quả đã xác minh.

## Làm rõ contract · chờ ADR-001–003

Lease là quyền đọc theo phiên gắn với root anchor, root descriptor, binding của các ancestor, mount identity do backend xác định và mount epoch của lần bind. Device/inode hỗ trợ nhận diện trong epoch. Mount identity dùng để kiểm tra ranh giới volume; epoch là generation nội bộ của lần bind, mất hiệu lực khi detach, remount, root replacement hoặc không xác minh được continuity. Hai root chỉ dùng chung physical key khi backend chứng minh chung mount instance trong phiên. Cấp lease mới qua request mới; không tự chuyển sang object trùng tên.

Kiểm binding trước/sau content read và trước khi publish evidence. Mỗi component được kiểm qua descriptor, kể cả ancestry của root; prefix hoặc kiểm leaf riêng không đủ. Handle đã mở có thể sống sau rename hoặc unlink, vì vậy dữ liệu đọc được vẫn bị loại khỏi evidence khi path ancestry hoặc mount binding không còn chứng minh được. Ngừng cấp việc cho nhánh/root tương ứng khi binding mất, giữ batch đã commit dưới trạng thái lịch sử, đánh dấu coverage thiếu và vô hiệu evidence liên quan cho selection. Nếu metadata quan sát được nhưng identity chưa đáng tin thì item Unknown; subtree bị mất tạo Partial hoặc Failed theo contract phiên. [Validation A/B](PHASE_2_VALIDATION_PLAN.md).
