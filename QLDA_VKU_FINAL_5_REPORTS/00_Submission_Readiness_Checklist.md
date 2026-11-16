# BẢNG KIỂM TRA TÍNH SẴN SÀNG NỘP HỒ SƠ ĐỒ ÁN QLDA (SUBMISSION READINESS CHECKLIST)

**Dự án:** NutriLens V1.0 — Hệ thống Nhận diện Món ăn Việt Nam & Quản lý Dinh dưỡng On-Device  
**Học phần:** Quản trị Dự án Phần mềm (Software Project Management)  
**Lớp học phần:** 23ITB — Học kỳ I, Năm học 2026-2027  
**Cơ sở đào tạo:** Trường Đại học Công nghệ Thông tin và Truyền thông Việt - Hàn (VKU) • Khoa Kỹ thuật Phần mềm  
**Giảng viên hướng dẫn:** TS. Nguyễn Thanh Tuấn  
**Nhóm sinh viên thực hiện:**
- Văn Quyến (`@Quyens`) — Quản lý Dự án / iOS Architect (40%)
- Nguyễn Thanh Thuận (`@thuan5587`, Lớp 23ITB) — Technical Lead & Data Specialist (30%)
- Thái (`@Thai1123`) — AI & Mobile Engineer (30%)

---

## 1. TỔNG QUAN TÌNH TRẠNG BỘ 5 BÁO CÁO HỌC THUẬT VKU

| Báo Cáo | Tên Tệp Sản Phẩm | Định Dạng | Quy Mô / Số Trang | Tiêu Chuẩn Học Thuật | Trạng Thái Sẵn Sàng |
| :--- | :--- | :---: | :---: | :--- | :---: |
| **Báo cáo 1** | `01_Project_Charter_Draft.pdf` | PDF | 4 trang (120 KB) | Đầy đủ 13 mục PMBOK, SMART, RACI, Ngân sách | **HOÀN THÀNH (100%)** *(Chờ ký)* |
| **Báo cáo 2** | `02_WBS_and_WBS_Dictionary.pdf` | PDF | 4 trang (119 KB) | Quy tắc 100%, 26 gói công việc MECE, Acceptance Criteria | **HOÀN THÀNH (100%)** |
| **Báo cáo 3** | `03_Dynamic_Risk_Register.xlsx`<br/>`03_Dynamic_Risk_Register.pdf` | XLSX<br/>PDF | 3 tabs (11 KB)<br/>2 trang (111 KB) | Ma trận $P \times I = R$, Sổ tiến hóa rủi ro, Case study phục hồi mã nguồn | **HOÀN THÀNH (100%)** |
| **Báo cáo 4** | `04_Final_Report_and_Evidence.pdf` | PDF | **18 trang** (172 KB) | 7 Chương chuẩn học thuật VKU (15–25 trang), Ma trận truy xuất CLO 1:1 | **HOÀN THÀNH (100%)** *(Chờ ký)* |
| **Báo cáo 5** | `05_Defense_Slides_and_Rubric.pptx`<br/>`05_Defense_Slides_and_Rubric.pdf` | PPTX<br/>PDF | 10 slides (51 KB)<br/>10 trang (104 KB) | 10 Slides chuẩn 16:9, Tự chấm Rubric VKU, Kịch bản 16 phút | **HOÀN THÀNH (100%)** |

---

## 2. ĐỐI SOÁT BẰNG CHỨNG KỸ THUẬT & KHO LƯU TRỮ GITHUB (TRACEABILITY)

| Hạng Mục Kiểm Toán | Bằng Chứng Thực Tế Đã Kiểm Chứng | Đường Dẫn URL / Mã Tham Chiếu | Trạng Thái Kiểm Toán |
| :--- | :--- | :--- | :---: |
| **Kho lưu trữ chính thức** | Kho GitHub NutriLens (public) | `https://github.com/Quyens/Nutrilens` | **VERIFIED** |
| **Mã nguồn nhánh `main`** | 224 tệp Swift Clean Architecture | Sáp nhập qua Pull Request #2 (Merge commit `3fb9ac6`) | **VERIFIED** |
| **Bản phát hành chính thức** | Release v1.0.0 chính thức | `https://github.com/Quyens/Nutrilens/releases/tag/v1.0.0` | **VERIFIED** |
| **Hệ thống GitHub Issues** | 16 Issues đại diện 26 gói WBS | `https://github.com/Quyens/Nutrilens/issues` (#3 đến #18) | **VERIFIED** *(Hồi cố)* |
| **Cột mốc Sprints (Milestones)**| 5 Milestones (Sprint 0 đến 4) | `https://github.com/Quyens/Nutrilens/milestones` | **VERIFIED** |
| **Kiểm thử tự động** | 149/149 Automated Tests (100% PASS) | 139 Unit Tests + 10 UI Tests hoàn tất trong 19.1 giây | **VERIFIED (LOCAL)** |
| **Thử nghiệm UAT người dùng** | 10/10 kịch bản PASS với 3 sinh viên VKU | `08_stakeholder_uat_plan.md` | **VERIFIED (UAT)** |
| **Pull Request sửa lỗi CI** | PR #19: Đề xuất chuyển sang `macos-15` | `https://github.com/Quyens/Nutrilens/pull/19` | **VERIFIED (OPEN)** |

---

## 3. DANH MỤC HẠNG MỤC CHỜ PHÊ DUYỆT & GIẢI TRÌNH MINH BẠCH (PENDING & TRANSPARENCY)

Nhóm cam kết tính trung thực học thuật tuyệt đối theo chuẩn mực nghiên cứu khoa học của VKU:

1. **Chữ ký xác nhận học thuật (Pending Sign-offs):**
   - Chữ ký Giảng viên Hướng dẫn: **TS. Nguyễn Thanh Tuấn** (được để trống định dạng `[PENDING SIGN-OFF]` chờ thầy xem xét và ký duyệt chính thức tại buổi chấm).
   - Chữ ký Quản lý Dự án: **Văn Quyến** và Technical Lead: **Nguyễn Thanh Thuận** sẵn sàng ký tươi khi in ấn nộp khoa.
2. **Quy trình Peer Review độc lập trên PR #19:**
   - PR #19 đã được tạo và yêu cầu đánh giá chính quy từ 2 thành viên: `@thuan5587` và `@Thai1123`.
   - Nhóm **không tự ý approve hoặc giả lập review**, giữ nguyên trạng thái chờ đánh giá thực tế của con người trước khi sáp nhập.
3. **Minh bạch hạ tầng CI/CD đám mây GitHub Actions:**
   - GitHub khai tử `macos-14` từ ngày 02/11/2026. Nhóm đã kịp thời cập nhật workflow sang `macos-15` (macOS Sequoia) qua PR #19.
   - Tài khoản GitHub cá nhân gặp hạn chế billing định mức runner macOS đám mây (hệ số 10x của Apple Silicon). Nhóm công khai trung thực nguyên nhân kỹ thuật trong báo cáo kỹ thuật mà không làm sai lệch trạng thái check xanh.
   - Toàn bộ chất lượng phần mềm được bảo chứng độc lập 100% bằng bộ bài test tự động 149 tests chạy trên Xcode giả lập.
4. **Bản chất dữ liệu Sprint Backlog:**
   - Dữ liệu 16 Issues và 5 Milestones được xuất bản và xác nhận hồi cố (reconstructed evidence) khớp 1:1 với lịch sử phát triển commit thực tế trên kho lưu trữ.

---

## 4. KẾT LUẬN TÍNH SẴN SÀNG NỘP HỒ SƠ (FINAL SUBMISSION VERDICT)

> ### **KẾT LUẬN: ĐỦ ĐIỀU KIỆN NỘP HỒ SƠ CHÍNH THỨC (READY FOR SUBMISSION)**
> 
> Toàn bộ 5 báo cáo chuyên đề và bằng chứng kỹ thuật đã được biên soạn chỉn chu, đồng bộ nhận diện thương hiệu **Fresh Premium Botanical (Xanh lá - Trắng)**, chuẩn hóa font tiếng Việt Unicode và đáp ứng toàn diện 15 Chuẩn đầu ra (CLO) môn học Quản trị Dự án Phần mềm tại VKU. Hồ sơ đã sẵn sàng cho buổi bảo vệ đồ án trước Hội đồng chấm thi!

