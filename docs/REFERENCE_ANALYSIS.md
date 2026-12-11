# Nghiên cứu tham chiếu MacCare 2.0

## Phase 0 · Khảo sát môi trường

| Hạng mục | Kết quả quan sát |
|---|---|
| Workspace | `MacCareS/` có `AGENTS.md`, thư mục `MacCare/` trống và `References/MClean/` chứa source Swift cùng Xcode project |
| Tài liệu tham chiếu | Không tìm thấy ZIP trong workspace. Dùng cây nguồn MClean đã giải nén tại `References/MClean/` làm bản được cung cấp. Chưa đối chiếu với archive gốc |
| Máy và OS | arm64, macOS 26.2 (25C56) |
| Toolchain | Xcode 26.4.1 (17E202), Apple Swift 6.3.1, macOS SDK 26.4, developer directory `/Applications/Xcode.app/Contents/Developer` |
| Deployment | Project MClean khai báo macOS 13.0 và arm64 + x86_64. MacCare đặt cùng yêu cầu, hiện chưa có target |
| Giới hạn kiểm chứng | Truy vấn Xcode có cảnh báo FSEvents và đường dẫn cache trong sandbox. Chưa build, chạy ứng dụng, xác minh trên macOS 13 hay chạy trên Intel |

> Các liên kết MClean trỏ đến bản tham chiếu cục bộ bên cạnh repository MacCare. Xem [Architecture Gate](PHASE_2_ACCEPTANCE_CRITERIA.md) cho baseline hiện hành.

## Nguồn và giấy phép

[README](../../References/MClean/README.md) có cả phần mô tả ban đầu và ghi chú đồng bộ PureMac 3.1.0. Khi mô tả khác nhau, báo cáo dựa vào source local. [LICENSE](../../References/MClean/LICENSE) là MIT, ghi © 2026 PureMac Contributors và MClean Contributors, yêu cầu giữ thông báo bản quyền và giấy phép trong các bản sao hoặc phần đáng kể của mã. Khảo sát tên file không thấy NOTICE riêng. Có [giấy phép Sparkle](../../References/MClean/MClean/Resources/Sparkle-LICENSE.txt) kèm các thông báo bên thứ ba và [lockfile](../../References/MClean/MClean.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved) pin Sparkle 2.10.0. Vì vậy câu mô tả dung lượng và framework ở đầu README không đủ để xác nhận nội dung bản Release.

SHA-256 nhận diện hai file đã đọc:

| File | SHA-256 |
|---|---|
| LICENSE | `bdcc47119c5c330672abd78df0502357dbea32dde5a21769f1dbe0c93888b751` |
| MClean/Services/ScanEngine.swift | `3cc546ece0fb6a6c53a8b4392a044c4f21ee7014ea9841516d7dfabc311c4b5b` |

MacCare chọn thiết kế độc lập từ hành vi quan sát được. Thuật toán tổng quát như lọc theo kích thước trước khi hash sẽ được thiết kế và kiểm thử trên fixture riêng. Source, bảng luật, tài nguyên và dependency MClean nằm ngoài sản phẩm MacCare.

## Cấu trúc và scanner trong MClean

`Services/` chứa engine và tích hợp hệ điều hành. `Logic/Scanning/` chứa vị trí, điều kiện, nhận diện app và liên kết file. `Logic/Utilities/` chứa kiểm tra đường dẫn, bảo vệ file và tích hợp công cụ. `ViewModels/AppState.swift` phối hợp scan, lựa chọn và luồng gỡ ứng dụng, đồng thời chứa phần duyệt orphan. `MCleanTests/` có các bộ test cho scan safety, duplicate, similar photo, Space Lens, cleanup và managed uninstall. Đây là danh mục test đọc từ cây nguồn.

| Scanner hoặc điều phối | Cách làm, ưu điểm, giới hạn |
|---|---|
| Smart Scan | AppState nạp dần category vào task group giới hạn, mỗi task có engine riêng. Tiến độ dựa trên số category hoàn thành. Cộng tổng category sau lọc, nên hai category cùng nhận một file hoặc thư mục lồng nhau có thể cộng trùng. |
| System Junk | Quét trực tiếp các root cache/log hệ thống, log người dùng và thư mục tạm; prefetch metadata rồi đo các thư mục con. Có thể bỏ qua lỗi metadata; phạm vi đo khác phạm vi có quyền xử lý. |
| User Cache | Duyệt Library/Caches, cache trong app/group container và một số root dev; loại trừ File Provider và một số root đã giao cho category riêng. HTTPStorages bỏ chọn mặc định vì có dữ liệu phiên đăng nhập. Việc nằm trong thư mục cache chưa đủ làm bằng chứng có thể tái tạo. |
| AI Apps | Danh sách vị trí Ollama, LM Studio và Hugging Face. Lịch sử prompt, hội thoại và các mục tải Hugging Face để tùy chọn; cache/log hay dữ liệu WebKit cần chính sách riêng theo vòng đời và loại dữ liệu. |
| Mail Attachments | Kiểm tra hai root Mail Downloads truyền thống và trong container Apple Mail. Root gợi ý nguồn, chưa đủ để kết luận đồng bộ hay bản gốc an toàn. |
| Trash Bins | Duyệt ~/.Trash; phạm vi này không đại diện thùng rác trên mọi volume. |
| Large Files | Duyệt Downloads, Documents, Desktop, prefetch metadata, xét dung lượng hoặc tuổi với ngưỡng tối thiểu, bỏ chọn mặc định. Loại provider, package descendant và thư mục người dùng loại trừ. Giữ danh sách kết quả để sort; phạm vi nhỏ hơn quét Home. |
| Xcode Junk | Đo DerivedData, Archives, DeviceSupport, simulator caches, XCTestDevices, previews và SwiftPM; thêm DerivedData do MCP quản lý và inventory runtime qua simctl. Nhiều root thường được dựng với cờ chọn sẵn, gồm Archives; runtime và MCP DerivedData bỏ chọn mặc định. Chính sách MacCare cần bảo vệ archive, project và dữ liệu simulator đang dùng. |
| Brew Cache | Vị trí mặc định và phát hiện root qua brew với danh sách root chấp nhận. Cần tách trạng thái công cụ khỏi quyền xóa và xử lý cấu hình tuỳ biến. |
| Node Cache | Kiểm tra npm, Yarn Classic, pnpm và cache dev định trước; thẩm định root, bỏ cache Yarn theo project. Phụ thuộc công cụ/cấu hình cục bộ, không nên coi mọi output CLI là danh sách ứng viên. |
| Docker Cache | Đo root cache/log cụ thể của Docker và OrbStack; mục ảo ước lượng qua Docker CLI. Dung lượng ước lượng có thể chồng với file đã đo; thao tác trên đối tượng daemon khác với chuyển file vào Trash. |
| Purgeable / Universal Binaries / Language Files | Dispatch có category nhưng trả danh sách rỗng. Purgeable được ước lượng riêng từ capacity; ba nhánh này không phải scanner cleanup đang hoạt động. |
| App inventory và related files | AppInfoFetcher đọc bundle; AppPathFinder dò theo độ sâu, mức nhạy, bundle ID và tên, kết hợp điều kiện riêng và lọc hậu duệ. AppUninstaller phân biệt liên quan mạnh, tên xung đột và dữ liệu dùng chung; có tích hợp vendor, Homebrew và pkg receipt. Khớp tên hoặc receipt cần chứng cứ bổ sung trước khi cấp quyền dọn. |
| Orphan | Tải bundle ID/tên app từ inventory nếu cần, duyệt các root ngược và áp dụng OrphanSafetyPolicy. Không khớp danh sách ứng dụng hiện thấy chỉ là bằng chứng âm; app trên volume tháo rời, inventory thiếu quyền và helper dùng ID khác làm giảm độ tin cậy. |
| Duplicate | Duyệt metadata, bỏ package/symlink/cloud và dedup theo device/inode. Gom theo size, đọc SHA-256 tăng dần cho các nhóm đụng size, kiểm lại identity sau đọc. Có kiểm tra keeper và mục được chọn khi Trash. Không thấy bước partial hash hoặc byte-compare; chỉ mục và danh sách skip tăng theo số entry. |
| Similar Photo | ImageIO thumbnail 256 px, dHash, aHash, màu trung bình và aspect ratio. Giới hạn mặc định 500 ảnh/10.000 entry; so cặp quanh ảnh đại diện rồi loại thành viên đã nhóm. Chi phí xấu nhất bậc hai, nhóm phụ thuộc thứ tự và giống ảnh đại diện chưa bảo đảm giống nhau từng cặp. |
| Space Lens | Đo allocated bytes, đếm hard link một lần, đánh dấu thư mục lỗi, đo bên trong package để trình bày thành một nút. Giới hạn task ở root nhưng cấp phát mảng con và measurement trong đệ quy; đường duyệt đã xem không đối chiếu device với root trước khi xuống nhánh. |
| Startup / Maintenance | PerformanceInspector đọc plist trong các domain launch có thể đọc, gom lỗi parse và liệt kê snapshot Time Machine bằng công cụ hệ thống. Plist chỉ phản ánh cấu hình nhìn thấy; danh sách này không chứng minh mục đã chạy hoặc bao phủ toàn bộ Login/Background Items. |
| Protection | ProtectionAudit đọc Gatekeeper, FileVault, Firewall, SIP và metadata XProtect; parser có trạng thái unknown, runner có timeout và cancellation. Format output và quyền đọc có thể thay đổi giữa các OS. |
| System / Process monitoring | SystemMonitor lấy mẫu CPU/RAM/đĩa theo số consumer. ProcessResourceMonitor so chênh CPU giữa hai mẫu và gom theo app. Chi phí polling phụ thuộc số process và độ dài phiên. MenuBarController cung cấp popover và lối mở app. |

Đọc trực tiếp [ScanEngine](../../References/MClean/MClean/Services/ScanEngine.swift), [AppState](../../References/MClean/MClean/ViewModels/AppState.swift), [AppPathFinder](../../References/MClean/MClean/Logic/Scanning/AppPathFinder.swift), [DuplicateFinder](../../References/MClean/MClean/Services/DuplicateFinder.swift), [SimilarPhotoFinder](../../References/MClean/MClean/Services/SimilarPhotoFinder.swift), [SpaceLensEngine](../../References/MClean/MClean/Services/SpaceLensEngine.swift), [PerformanceInspector](../../References/MClean/MClean/Services/PerformanceInspector.swift), [ProtectionAudit](../../References/MClean/MClean/Services/ProtectionAudit.swift) và các service theo dõi/gỡ ứng dụng.

## Cleanup và các quyết định an toàn

[CleaningEngine](../../References/MClean/MClean/Services/CleaningEngine.swift) kiểm tra đường dẫn, loại trừ mục được bảo vệ, phân giải lại trước thao tác và ưu tiên Trash cho file thường. Empty Trash, runtime và Docker có nhánh tác động riêng. Duplicate và [AppUninstaller](../../References/MClean/MClean/Services/AppUninstaller.swift) có luồng kiểm tra riêng. Scan directory và Space Lens có thể giới hạn hoặc bỏ qua nội dung, trong khi thao tác trên thư mục bao trùm cả cây. Lặp kiểm tra pathname giúp thu hẹp cửa sổ TOCTOU nhưng API Trash theo URL vẫn còn khoảng cách giữa kiểm tra và thao tác. MacCare cần đánh giá rủi ro này trước khi bật cleanup trên root có thể bị thay đổi đồng thời.

Các điểm lấy làm chuẩn hành vi sản phẩm gồm Smart Scan có review theo nhóm, System Junk có loại trừ rõ ràng, Large Files cần chọn thủ công, Uninstaller có mục leftovers và Space Lens hỗ trợ drill-down. Báo cáo đối chiếu phiên bản X và ghi khác biệt theo edition khi tài liệu nêu. Duplicate/Similar được đối chiếu thêm với Gemini 2 của MacPaw, sản phẩm riêng. Đây là khảo sát tài liệu công khai, chưa đo độ phủ, tỷ lệ lỗi hay tốc độ CleanMyMac X trên cùng máy. [CleanMyMac X Knowledge Base](https://macpaw.com/support/cleanmymac-x/knowledgebase) · [Smart Scan](https://macpaw.com/support/cleanmymac-x/knowledgebase/start-smart-scan) · [Khác biệt giữa các edition](https://macpaw.com/support/cleanmymac-x/knowledgebase/missing-features) · [Gemini 2](https://macpaw.com/support/gemini/knowledgebase/start-scanning-for-duplicates).

## Kiến trúc đề xuất để review

| Tầng | Trách nhiệm và API dự kiến |
|---|---|
| Core | Composition root tiêm cấu hình, clock, logging và quyền truy cập. Quyền theo root được yêu cầu và báo lỗi tại thao tác thực tế. |
| Filesystem | `walk(root, policy)` phát metadata và issue theo batch; `snapshot(at)` đọc identity; `openVerified(snapshot)` kiểm chứng handle trước khi đọc nội dung. Boundary theo thành phần path, device và thư mục tổ tiên; chặn symlink, package và placeholder theo policy. |
| Scan | `scan(request)` phát sự kiện tiến độ/partial và trạng thái kết thúc; mỗi scanner chỉ nhận metadata reader/walker hoặc adapter hệ thống phù hợp. Coordinator giới hạn job và I/O theo volume, hợp nhất kết quả bằng identity, truyền cancellation tới đọc theo chunk. |
| Storage | Tuần tự hóa batch kết quả, phân trang UI. Khi tập dữ liệu vượt budget RAM, đánh giá spill ra SQLite hệ thống; kết quả bị giới hạn phải ghi partial và lý do. |
| Policy và cleanup | `preview(selection, scanID)` tạo kế hoạch có lý do, đối tượng giữ lại và `snapshot`. `execute(confirmedPreview)` xác minh mới rồi gọi Trash adapter tuần tự; đóng dấu kết quả từng mục thành moved/skipped/failed/pending. Quét không cấp quyền thay đổi file. |
| UI | SwiftUI/AppKit lấy snapshot và sự kiện đã giới hạn tần suất từ ViewModel. ViewModel phát intent scan/review/confirm và giữ token phiên để loại sự kiện cũ. |

Identity dự kiến gồm device, inode, loại, size, mtime, ctime, link count và trạng thái symlink. Path và physical identity phục vụ mục đích riêng. Logical bytes, allocated bytes ước lượng và dung lượng OS thực sự thu hồi phải hiển thị riêng. APFS clone, snapshot và việc chuyển vào Trash ảnh hưởng dung lượng thực giải phóng.

Policy mặc định fail-closed theo scanner. Giai đoạn đầu chỉ xét regular file trong root được phép. Directory/package cần cơ chế xác minh cây và một luồng review riêng trước khi bật xử lý. Empty Trash thuộc thao tác vĩnh viễn riêng; cần review cách chuyển thao tác cho hệ điều hành, với xác nhận tách khỏi Smart Scan. Xác minh lại policy, quyền và identity trước mỗi lần Trash; file thay đổi hoặc tình huống pathname không kiểm soát được phải bỏ qua. Lỗi Trash phải được báo theo item; giữ kết quả xử lý dở khi hủy.

Ưu tiên Foundation, Darwin, AppKit, CryptoKit, ImageIO, CoreGraphics và Unified Logging theo tính khả dụng trên macOS 13. Service Management dùng trong phạm vi mục do app quản lý và chuyển người dùng đến System Settings cho quản lý toàn hệ thống. Không yêu cầu runtime ngoài OS cho luồng cốt lõi. [Apple SMAppService](https://developer.apple.com/documentation/servicemanagement/smappservice).

Thiết kế Phase 2 cần chốt semantics của root trên APFS/volume ngoài, phần rủi ro còn lại của Trash theo URL, quy tắc chứng cứ cho cache và orphan, và ngân sách I/O/RAM qua fixture. Build Release cần kiểm tra cả hai slice, minimum OS, signing, Hardened Runtime, DMG và SHA-256. Việc chạy native Intel và Apple Silicon, kể cả macOS 13, là các cổng QA riêng.
