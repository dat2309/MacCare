# Phase 2 Acceptance Criteria

**Phase 2 chưa nghiệm thu.** Architectural Review hoàn tất hồ sơ để đưa vào review thiết kế. Sign-off cần ghi reviewer, ngày, ADR status, contract version và disposition cho mọi gate còn mở.

- Hồ sơ bắt buộc gồm review này và [Architectural Review](ARCHITECTURE_REVIEW.md), [ADR](ARCHITECTURE_DECISIONS.md), [Filesystem](FILESYSTEM_DESIGN.md), [Scan](SCAN_ENGINE_DESIGN.md), [Security](SECURITY_MODEL.md), [Cleanup](CLEANUP_POLICY.md), [Storage/Performance](STORAGE_AND_PERFORMANCE.md), [Tests](TEST_STRATEGY.md).
- Giải quyết Critical F01 ở mức thiết kế bằng việc duyệt baseline direct Trash khóa và handoff chỉ mở Finder, hoặc phê duyệt contract khác có bằng chứng đạt threat model. Với F02, chốt ADR-001/002/003 và validation fixture ancestry, mount, identity. Critical chưa có disposition làm gate đóng.
- Chốt ADR-004/005/006/007/010/013/014/015 trước core implementation. Chốt pipeline input/output và budget ADR-011/012 trước scanner tương ứng. ADR-008/009/016 có thể giữ Blocked trong thiết kế đã nghiệm thu nếu có gate fail-closed rõ, mục write không được bật.
- Needs Validation được phép cho throughput, budget tuning, image recall/decoder, TCC/volume/APFS semantics và availability. Nếu coverage boundary chưa chứng minh, chỉ chạy prototype trên fixture, chưa bật capability trên dữ liệu người dùng.
- Thống nhất root lease/snapshot/verified read, session termination/backpressure/issue, canonical IDs và logical/allocated accounting, storage generation, classification/evidence, preview/authorization và per-item outcomes. Dependency graph phải giữ cleanup ownership duy nhất, scanner read-only và UI qua ViewModel.
- Lượt review chỉ được viết Markdown. Task tiếp theo có thể thiết kế validation hoặc prototype theo scope được giao. Trước khi gate đạt, chưa triển khai scanner/UI production hay kích hoạt cleanup. Empty Trash và directory/package giữ gate riêng. Maintenance mutation cần phạm vi riêng.
