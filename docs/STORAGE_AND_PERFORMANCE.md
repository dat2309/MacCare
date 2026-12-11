# Storage and Performance

Các con số là budget khởi điểm **Needs Validation**.

- Một foreground scan. Hai worker tối đa toàn phiên, một worker I/O/volume, một workload CPU nặng và một decode in-flight, đều trong trần chung. Trần 64 FD, traversal tối đa 48; depth vượt budget làm subtree Partial. Content token bucket 64 MiB/s/volume, burst 4 MiB; metadata đếm ops riêng.
- 32 MiB hoặc 20.000 observations cho result/index, chạm mốc nào trước. Tính cả maps, strings và dedup. Batch 256 entry hoặc 512 KiB, hai batch chờ tối đa. UI page 100 rows với keyset (sort key, row ID, generation), ba page cache. Progress tối đa 5 Hz, terminal và generation giữ trong store.
- Dùng SQLite hệ thống khi gần budget RAM hoặc index nhóm cần spill. Một writer, transaction theo batch; index session/scanner + sort key + row ID, path/physical ID, size/digest chỉ cho duplicate. Migration spill theo generation nguyên tử, cursor stale yêu cầu refresh. Giữ batch committed và báo Partial khi SQLite/quota lỗi, không fallback sang RAM vô hạn.
- Cache app-private có quota khởi điểm 512 MiB kể cả journal/WAL, giữ tối đa ba phiên trong 24 giờ. Dọn hết hạn sau khi reader đóng và lúc startup. Partial đã spill xem lại read-only sau relaunch; RAM-only có thể mất. Receipt tách khỏi cache, retention đề xuất 7 ngày, trạng thái không xác định không replay. Confirmation token không persist.

## Duplicate

Metadata filter → group theo size và physical ID → partial prefix/suffix 64 KiB mỗi vùng, không overlap → SHA-256 chunk 256 KiB đến 1 MiB → byte compare bằng verified handles → identity/path revalidation sau mỗi lượt → user chọn keeper và review. Bucket digest có khác biệt thì partition bằng byte evidence trong budget; timeout/quota trả Partial. Scope là data fork; resource fork/xattr khác biệt cần hiển thị và chặn suy luận rằng hai file thay thế nhau an toàn. Kiểm keeper lại ở execute.

## Similar Images

Giới hạn đề xuất 32 MiB source, 40 MP, chỉ single still, thumbnail 256 px, LRU 16 MiB và một source buffer. Đọc qua verified handle thành bounded data, không mở lại URL sau verify. Thumbnail cap không giới hạn chắc chắn memory nội bộ decoder; đo theo format, tắt format không đạt hoặc review isolation. Dùng EXIF orientation, aspect, pHash/dHash/aHash và bucket shortlist với cap đề xuất 64 comparisons/ảnh/pass. Đo recall so với exhaustive corpus nhỏ. Histogram chỉ giữ khi có cải thiện. Exact từ duplicate byte verify, resized/recompressed là suy luận, burst-like thêm thời gian/EXIF có độ tin cậy. Hiển thị quan hệ theo representative, không suy luận bắc cầu; khi cap cắt candidates, ghi coverage Partial. [Apple ImageIO CGImageSource](https://developer.apple.com/documentation/imageio/cgimagesource?changes=_5).

## Đo

Đo wall/CPU time, peak RSS và slope, throughput, metadata ops, app content bytes, physical I/O riêng và cancellation latency. Ghi cold/warm cache, fixture và budget. Kiểm tra Release cùng format, cấu hình và CPU; đo từng thành phần gói. Dùng framework OS tương thích 13+ và profile sạch, chỉ đóng gói tài nguyên cần chạy.

## Ranh giới ngân sách

Giới hạn 32 MiB áp dụng cho result/index. Báo riêng RSS toàn tiến trình, bao gồm read buffers, decoder, SQLite và page cache. Queue tạo backpressure khi đầy. Nếu batch đã ở trong transaction lúc cancel, hoặc commit toàn batch hoặc rollback toàn batch; generation chỉ đổi khi commit visible. Keyset page gắn generation, stale cursor refresh từ committed view. [Validation D](PHASE_2_VALIDATION_PLAN.md).
