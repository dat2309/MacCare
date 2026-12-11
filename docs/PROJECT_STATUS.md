# Trạng thái MacCare 2.0

| Hạng mục | Trạng thái | Bằng chứng | Việc còn thiếu |
|---|---|---|---|
| Phase 0 | Completed | Môi trường và cây MClean local đã khảo sát trong [Reference Analysis](REFERENCE_ANALYSIS.md) | Archive gốc chưa đối chiếu |
| Phase 1 | Completed | [Reference Analysis](REFERENCE_ANALYSIS.md) và [Scanner Benchmark](SCANNER_BENCHMARK.md) dựa trên source MClean và tài liệu công khai | Chưa có số đo sản phẩm |
| Architectural Review | Completed — Approved with Conditions | [Architectural Review](ARCHITECTURE_REVIEW.md) và 16 [ADR](ARCHITECTURE_DECISIONS.md) | Chấp thuận disposition Critical và kiểm chứng scope |
| Phase 2 Design Consolidation | In Progress | Hồ sơ, liên kết và checklist đã được cập nhật để đưa vào review | Review contract, disposition và thu bằng chứng theo plan |
| Phase 2 Acceptance | Not Accepted / Pending Gate | [Acceptance Criteria](PHASE_2_ACCEPTANCE_CRITERIA.md) | Prototype read-only, các quyết định bắt buộc và sign-off thực tế |
| Production Implementation | Not Started | Cây tracked trên main chỉ chứa Markdown hồ sơ | Thiết kế phải qua gate trước production |
| Build / automated tests | Not Tested | Chưa có project hoặc binary MacCare | Build, CI và native matrix Intel/Apple Silicon từ macOS 13 |
| Scanner / cleanup tests | Not Tested | [Validation Plan](PHASE_2_VALIDATION_PLAN.md) mới là kế hoạch | Fixture, harness và evidence; mutation baseline khóa |
| Benchmarks | Not Tested | Budget chưa đo, [Storage and Performance](STORAGE_AND_PERFORMANCE.md) | Wall/CPU, RSS, throughput, bytes và cancel latency theo fixture |

Baseline thiết kế khóa Direct Trash, Directory/Package Cleanup và Empty Trash. Finder handoff chỉ mở để người dùng review. Cleanup Engine là owner duy nhất của Trash adapter nếu capability được phê duyệt sau này.
