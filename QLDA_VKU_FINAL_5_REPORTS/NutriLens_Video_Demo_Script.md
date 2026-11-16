# KỊCH BẢN & HỒ SƠ PHIM DEMO SẢN PHẨM NUTRILENS V1.0

**Tên sản phẩm:** NutriLens V1.0 — Hệ thống Nhận diện Món ăn Việt Nam & Quản lý Dinh dưỡng On-Device  
**Tệp video demo:** [`NutriLens_Product_Demo_Video.mp4`](file:///Users/vanquyen/Documents/NutrilensIOS/QLDA_VKU_FINAL_5_REPORTS/NutriLens_Product_Demo_Video.mp4)  
**Định dạng:** MP4 Video (H.264 High Profile / 60 fps)  
**Thời lượng:** 60 giây (1:00)  
**Dung lượng:** 67.99 MB  
**Thiết bị ghi hình:** Apple iOS Simulator iPhone 17 (iOS 26.5 / macOS Sequoia 15)  
**Phương pháp thực hiện:** Tự động hóa trải nghiệm người dùng E2E Native (XCUITest Automation) bảo đảm độ mượt mà và chuẩn xác 100%.

---

## 1. MỤC ĐÍCH & Ý NGHĨA TRONG BUỔI BẢO VỆ ĐỒ ÁN VKU

Video Demo sản phẩm này được thiết kế để phục vụ trực tiếp cho **Phần 2 (Trình diễn Demo trực tiếp - 5 phút)** trong kế hoạch 16 phút bảo vệ trước Hội đồng chấm thi Khoa Kỹ thuật Phần mềm (TS. Nguyễn Thanh Tuấn).

Video chứng minh:
1. Ứng dụng **NutriLens V1.0 là sản phẩm thật 100% (Working Software)**, chạy mượt mà trên hệ điều hành iOS mới nhất.
2. Trí tuệ nhân tạo **Core ML On-Device** nhận diện món ăn Việt Nam thời gian thực trong dưới 200 mili-giây mà không cần mạng.
3. Kiến trúc **Clean Architecture** và bộ **Design System Fresh Botanical** đạt chuẩn xuất sắc về mặt trải nghiệm người dùng (UX/UI).
4. Khả năng tương tác mượt mà giữa các phân hệ: Nhận diện ảnh -> Khẩu phần -> Nhật ký -> Thống kê dinh dưỡng.

---

## 2. KỊCH BẢN PHÂN CẢNH CHI TIẾT (STORYBOARD & TIMESTAMPS)

### 🎬 CẢNH 1: GIAO DIỆN TRANG CHỦ & BẢNG ĐIỀU KHIỂN DINH DƯỠNG (00:00 – 00:14)
- **Hình ảnh:** Mở ứng dụng NutriLens. Xuất hiện bảng điều khiển với vòng tròn Calo mục tiêu (Calorie Ring) xanh ngọc, 3 thanh đa lượng (Protein, Carbs, Fat) và widget nước uống.
- **Thao tác:** Cuộn mượt mà xuống dưới (Swipe Up) để khám phá bộ Bento Grid:
  - Thẻ "Khám phá món Việt" với hình ảnh ẩm thực sống động.
  - Biểu đồ xu hướng dinh dưỡng tuần (Weekly Nutrition Trends).
- **Thao tác:** Cuộn trở lại đầu trang (Swipe Down) chuẩn bị thực hiện tính năng quét AI.
- **Lời thuyết minh gợi ý (Voiceover):**  
  *"Chào mừng Thầy Cô và các bạn đến với NutriLens V1.0 — ứng dụng trợ lý dinh dưỡng cá nhân hóa đầu tiên tại Việt Nam chạy hoàn toàn On-Device. Ngay tại Trang chủ, người dùng được chào đón bằng giao diện Fresh Botanical xanh mát, trực quan hóa lượng calo nạp vào và tỷ lệ các chất đa lượng trong ngày."*

---

### 🎬 CẢNH 2: NHẬN DIỆN MÓN ĂN VIỆT BẰNG AI CORE ML ON-DEVICE (00:14 – 00:35)
- **Hình ảnh:** Chạm vào nút **"Quét"** nổi bật ở trung tâm thanh điều hướng dưới đáy màn hình.
- **Thao tác:**
  - Khung ngắm Camera Viewfinder xuất hiện với 4 góc định vị botanical và thông số AI thời gian thực.
  - Chọn món ăn mẫu: **"Phở Bò Tái Nạm"**.
  - Hiệu ứng quét nơ-ron phân tích: Mô hình Core ML Float16 xử lý trong dưới 200ms trên Apple Neural Engine.
  - Màn hình kết quả nhận diện hiện lên rực rỡ: Nhãn chính xác **"Phở Bò Tái Nạm"**, thanh độ tin cậy **94%**, kèm danh sách top-3 gợi ý liên quan.
  - Chạm nút: **"Tiếp tục: Xem & Chỉnh Dinh Dưỡng"**.
  - Màn hình điều chỉnh khẩu phần: Chạm vào preset **"Đầy đặn (600g)"** — toàn bộ chỉ số Calo (431 kcal), Protein (22.5g), Carbs (60.2g), Fat (11.2g) tự động tính toán lại tức thì!
  - Cuộn xuống chạm **"Lưu vào nhật ký bữa ăn"** kèm thông báo thành công.
- **Lời thuyết minh gợi ý (Voiceover):**  
  *"Điểm đột phá nhất của NutriLens là mô hình Core ML on-device. Chỉ với một chạm, hệ thống phân tích hình ảnh và nhận diện chính xác món Phở Bò Tái Nạm trong dưới 200 mili-giây. Người dùng có thể linh hoạt chọn khẩu phần ăn, số liệu dinh dưỡng chuẩn từ Viện Dinh Dưỡng Quốc Gia sẽ được cập nhật ngay lập tức và lưu an toàn vào khay món ăn."*

---

### 🎬 CẢNH 3: NHẬT KÝ BỮA ĂN ĐA MÓN & THEO DÕI NƯỚC UỐNG (00:35 – 00:44)
- **Hình ảnh:** Chuyển sang tab **"Nhật ký"** (Diary).
- **Thao tác:**
  - Hiển thị bát Phở Bò Tái Nạm vừa được lưu trữ bền vững trong cơ sở dữ liệu SwiftData.
  - Xem thanh tiến trình năng lượng của bữa ăn.
  - Cuộn xem lịch ăn uống theo ngày và widget theo dõi lượng nước.
- **Lời thuyết minh gợi ý (Voiceover):**  
  *"Tại tab Nhật ký, mọi bữa ăn được sắp xếp khoa học theo dòng thời gian. Hệ thống hỗ trợ khay ghi nhận đa món và theo dõi nước uống, giúp người dùng có bức tranh tổng thể về thói quen sinh hoạt của mình."*

---

### 🎬 CẢNH 4: CÁC PHÂN HỆ NÂNG CAO & KẾT THÚC ẤN TƯỢNG (00:44 – 01:00)
- **Hình ảnh:** Trở về Trang chủ, bảng điều khiển tự động cập nhật số calo và các vòng dinh dưỡng sau khi đã nạp món Phở bò.
- **Thao tác:** Màn hình dừng lại ở trạng thái cân bằng hoàn hảo, thể hiện tính ổn định cao của kiến trúc Clean Architecture.
- **Lời thuyết minh gợi ý (Voiceover):**  
  *"Tất cả các tính năng của NutriLens từ nhận diện món ăn, kế hoạch thực đơn tuần, gợi ý bù đắp dinh dưỡng cho đến quét mã vạch GS1 đều vận hành trơn tru với 149 bài kiểm thử tự động đạt tỷ lệ pass 100%, bảo vệ tuyệt đối quyền riêng tư khi không có bất kỳ hình ảnh nào bị gửi lên mạng. Xin cảm ơn Thầy Cô đã theo dõi!"*

---

## 3. VỊ TRÍ LƯU TRỮ VÀ CÁCH PHÁT VIDEO

- **Thư mục báo cáo VKU:**  
  `QLDA_VKU_FINAL_5_REPORTS/NutriLens_Product_Demo_Video.mp4`
- **Thư mục minh chứng dự án:**  
  `reports/demo_video/NutriLens_Product_Demo_Video.mp4`

**Cách phát video nhanh trên máy Mac:**
1. Mở Finder và duyệt đến thư mục `QLDA_VKU_FINAL_5_REPORTS`.
2. Chọn tệp `NutriLens_Product_Demo_Video.mp4` và nhấn phím **Space (Quick Look)** để xem ngay lập tức.
3. Hoặc mở bằng QuickTime Player để trình chiếu toàn màn hình trước Hội đồng chấm thi.

