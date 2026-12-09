---
name: WBS User Story / Task
about: Tạo Issue theo chuẩn WBS & Acceptance Criteria (Project Charter Mục 7)
title: "[WBS X.X] [Phase XX] <Mô tả ngắn gọn công việc>"
labels: enhancement, wbs
assignees: ''
---

## 1. Thông Tin Quản Trị (Traceability)
- **Mã WBS:** `WBS X.X` (tham chiếu `reports/qlda/01_wbs_and_schedule.md`)
- **Sprint / Milestone:** `Sprint X`
- **Story Points:** `1 / 2 / 3 / 5 / 8 / 13`
- **Người phụ trách (Assignee):** `@Quyens` / `@Thai1123` / `@thuan5587` / `@levantien266` / `@thien2407`
- **Cột GitHub Projects:** `Backlog` → `Ready` → `In Progress` → `In Review` → `Done`

---

## 2. Mô Tả User Story
> **Với vai trò là** `<người dùng / hệ thống>`,  
> **Tôi muốn** `<tính năng / cải tiến>`,  
> **Để** `<giá trị nghiệp vụ mang lại>`.

---

## 3. Tiêu Chí Chấp Nhận (Acceptance Criteria & DoD)
- [ ] Triển khai đúng kiến trúc Clean Architecture + MVVM (Domain độc lập UI/SwiftData).
- [ ] Không hardcode secrets / API keys; tuân thủ Conventional Commits.
- [ ] Biên dịch thành công `0 errors` trên iOS Simulator (bao gồm `NutriLens` + `NutriLensWidget`).
- [ ] Unit / Integration Tests liên quan vượt qua 100% (`xcodebuild test -only-testing:NutriLensTests`).
- [ ] Đã mở Pull Request vào `main`, vượt qua GitHub Actions CI và có tối thiểu 01 Peer Review Approval.
