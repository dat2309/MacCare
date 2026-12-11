# Security Model

Threat model gồm tiến trình ngoài app có thể đổi file, ancestor hay mount đồng thời, metadata/manifest không đáng tin, cloud provider, lỗi quyền và gián đoạn do cancel hoặc crash. Kernel compromise ngoài scope. Finder, Platform Integration và filesystem read capability không cấp quyền cleanup.

| Vùng | Policy |
|---|---|
| /System, /Library, /usr, /bin, /sbin, /private/var/db | Protected, kể cả đường dẫn tương đương qua mount/root aliases; inventory theo scope đọc riêng |
| Documents, Desktop, Downloads | Review để người dùng xem, chặn in-app cleanup theo policy ban đầu |
| Photos Library, Mail, iCloud, provider | Protected hoặc Unknown khi thiếu trạng thái, không hydrate |
| Time Machine, backup volumes, shared containers, databases, MacCare và store app | Protected; chưa rõ vai trò volume hoặc owner thì Unknown |
| Symlink, hard link, special, directory/package | Denied cho mutation baseline |

Protected thắng mọi rule khác. Thiếu snapshot/root/owner/local state hoặc chứng cứ vòng đời dẫn đến Unknown. Review/Safe chỉ có thể thành candidate nếu rule version khớp loại, ownership, provenance và chứng cứ tái tạo. TCC, sandbox và POSIX độc lập. Quyền UI không vượt quyền OS.

Scan tạo snapshot lịch sử. Preview bind ID và versions. Preflight trước confirmation và final revalidation trước call kiểm root/mount, ancestor, file identity, quyền, policy và keeper. Descriptor ràng buộc đối tượng lúc đọc nhưng API Trash nhận URL, không có tham số expected inode. Từ final revalidation tới OS resolve vẫn có race; kiểm lại path, lock nội bộ, NSFileCoordinator và kiểm tra sau move chưa đủ bảo đảm. Rename staging theo tên cũng cần chứng minh ngữ nghĩa identity. [Apple FileManager.trashItem](https://developer.apple.com/documentation/foundation/filemanager/trashitem%28at%3Aresultingitemurl%3A%29?changes=_1).

**Direct Trash Blocked**, mặc định khóa trong production, gồm cả regular file khi chưa có phương án đáp ứng threat model. Handoff mở Finder là thao tác xem, không ghi nhận moved. Prototype trên fixture Phase sau xác minh hành vi từng OS và xem xét scope đủ chứng cứ. Directory/package chỉ xem xét mở sau khi có inventory đầy đủ, policy từng descendant và cơ chế ràng buộc cây đã review với lúc thực thi; snapshot cây đơn lẻ chưa đủ. Không sudo/root, SIP bypass, rm -rf, permanent fallback hoặc retry mù.

Invariants gồm quyền mutate chỉ nằm tại Cleanup Engine sau Policy và confirmation, không bypass qua scanner/UI. Missing, denied, replaced và ambiguous tạo kết quả có lý do, không suy ra thành công từ path biến mất. Log mặc định chỉ ghi count/reason, store và receipts app-private.
