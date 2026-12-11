# Test Strategy

Tất cả **Not Tested**. Cleanup test chỉ dùng temp fixture có manifest. TCC và provider cần profile riêng, volume test riêng, không thử dữ liệu thật.

| Lớp | Fixture và oracle |
|---|---|
| Unit | Policy precedence và protected roots, ownership/evidence, path/physical dedup, state machine, token expiry, keyset pagination, byte accounting. Assert classifications, issue kinds và totals theo manifest. |
| Filesystem integration | Wide/deep, package/hidden, symlink mọi cấp, alias, hard link, sparse, APFS clone, xattr/resource fork, deny, dataless, unmount/remount, file moved/removed, inode reuse. Verify bound root, coverage và zero content fetch với placeholder. |
| Race/read security | Barrier trước/sau open và lúc đọc, swap leaf/ancestor, root đổi mount, file thành special hoặc symlink. Assert mismatch bỏ evidence. Kiểm cancel khi chờ FD, I/O và commit. |
| Scanner integration | Theo scanner profiles; app ID trùng, inventory thiếu ổ, keeper mất, partial hash collision, ảnh exact/resize/recompress/burst, plist lỗi và adapter unknown/timeout. |
| Cleanup | Inject policy deny, stale preview, file đổi, keeper đổi, user cancel, lỗi OS, crash giữa intent/outcome. Call log phải chứng minh baseline không gọi mutation; indeterminate không replay, báo cáo khớp per-item. |
| Native Trash validation | Chỉ sau khi được giao prototype, đo behavior source/destination, quyền, race và lỗi với fixture tạm. Phát hiện move nhầm hoặc không xác minh được thì gate giữ Blocked; test qua chỉ ghi nhận tình huống đã chạy. |
| Performance | 10.000, 50.000, 100.000, 500.000 entries khi đủ điều kiện; file nhỏ/lớn, ảnh, package, denied, provider, spill/full disk và slow consumer. Ghi wall/CPU, RSS/slope, entries/s, bytes app đọc và physical I/O riêng, metadata ops và cancel latency. |

Đo precision/recall và FP/FN theo lớp/nhãn, đối chiếu similarity shortlist với exhaustive baseline. Tiêu chí cứng gồm zero mutation mục Protected/Unknown, hard link không cộng trùng khi identity khả dụng, terminal vẫn truy vấn được khi UI disconnect. Ghi số mẫu, OS, CPU, volume, budget, phương pháp cold/warm hoặc cache uncertain, median/p95 nếu đủ mẫu. Chốt ngưỡng latency/tốc độ sau khi có baseline.

Ma trận native gồm Intel và Apple Silicon, mỗi loại macOS 13 và một OS mới hơn được hỗ trợ. Xác minh minimum target, hai slices, availability/fallback và profile sạch/offline. Rosetta chỉ bổ sung. Thiếu môi trường đánh dấu Not Tested.
