# Trạng thái MacCare 2.0

| Hạng mục | Trạng thái | Bằng chứng | Việc còn thiếu |
|---|---|---|---|
| Phase 0 | Completed | Môi trường và cây MClean local đã khảo sát trong [Reference Analysis](REFERENCE_ANALYSIS.md) | Archive gốc chưa đối chiếu |
| Phase 1 | Completed | [Reference Analysis](REFERENCE_ANALYSIS.md) và [Scanner Benchmark](SCANNER_BENCHMARK.md) dựa trên source MClean và tài liệu công khai | Chưa có số đo sản phẩm |
| Architectural Review | Completed — Approved with Conditions | [Architectural Review](ARCHITECTURE_REVIEW.md) và 16 [ADR](ARCHITECTURE_DECISIONS.md) | Chấp thuận disposition Critical và kiểm chứng scope |
| Phase 2 Design Consolidation | In Progress | Hồ sơ, liên kết và checklist đã được cập nhật để đưa vào review | Review contract, disposition và thu bằng chứng theo plan |
| Phase 2 Acceptance | Not Accepted / Pending Gate | [Acceptance Criteria](PHASE_2_ACCEPTANCE_CRITERIA.md) | Prototype read-only, các quyết định bắt buộc và sign-off thực tế |
| Implementation | In Progress | Source SwiftPM và SwiftUI đã build; scanner read-only và review có fixture | Gate kiến trúc cho các capability chưa được nghiệm thu |
| Build / automated tests | Tested | Debug tests trên Apple Silicon, Release build hai kiến trúc; [Validation Results](VALIDATION_RESULTS.md) | Native Intel/macOS 13 và UI matrix |
| Scanner / cleanup tests | Tested / Blocked | Fixture scanner và review read-only đã chạy; mutation baseline khóa | Mount/provider/TCC và ownership matrix |
| Benchmarks | In Progress | Benchmark metadata với file nhỏ; [Validation Results](VALIDATION_RESULTS.md) | Cold-cache được kiểm soát, decoder/precision/recall trên corpus đại diện |

Baseline thiết kế khóa Direct Trash, Directory/Package Cleanup và Empty Trash. Finder handoff chỉ mở để người dùng review. Cleanup Engine là owner duy nhất của Trash adapter nếu capability được phê duyệt sau này.

### Post-push hardening

APFS adversarial regressions now cover scope invalidation on early exit and after a previously visited branch closes. Directory observation capacity and image budgets produce explicit coverage issues. Personal-file content reads are excluded by shared protection rules. These changes do not constitute approval of ADR-001–003 or runtime validation on Intel or macOS 13. See [Validation Results](VALIDATION_RESULTS.md).
