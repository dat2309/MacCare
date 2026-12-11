# Trạng thái MacCare 2.0

| Trạng thái | Phạm vi |
|---|---|
| Completed | Phase 0 khảo sát workspace/toolchain; Phase 1 đọc bản MClean local, đối chiếu tài liệu CleanMyMac X, lập ma trận scanner và đề xuất kiến trúc |
| In Progress | Architectural review là mốc tiếp theo; đề xuất API và policy nằm trong báo cáo nghiên cứu |
| Blocked | Các bước thiết kế chi tiết và implementation chờ architecture review theo brief |
| Not Tested | Chưa build, chạy scanner, test cleanup, benchmark, xác minh macOS 13/Intel hay kiểm chứng Release |
| Known Limitations | Workspace có MClean đã giải nén; chưa xác minh archive gốc. Đối chiếu CleanMyMac X dựa trên tài liệu công khai. Xử lý TOCTOU qua Trash theo URL, Empty Trash và độ phủ kiểm tra hệ thống cần quyết định trong thiết kế |

- [REFERENCE_ANALYSIS.md](docs/REFERENCE_ANALYSIS.md)
- [SCANNER_BENCHMARK.md](docs/SCANNER_BENCHMARK.md)
