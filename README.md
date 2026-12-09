# NutriLens iOS

Ứng dụng iOS bản địa (SwiftUI) nhận diện đồng thời nhiều món ăn Việt Nam bằng Core ML on-device, ước tính dinh dưỡng, quản lý nhật ký bữa ăn ngoại tuyến (SwiftData) và đồng bộ đám mây Offline-First với Supabase.

## Tính năng chính
- **Nhận diện Đa món AI (Two-Stage Core ML On-Device + SAHI):**
  - Stage 1: `FoodDetector.mlmodelc` v2 (`SSDLite320-MobileNetV3`, `320×320`, 3.234 anchors, NMS IoU `0.45` / IoMin `0.75`, ngưỡng `0.40`, kèm **Missed-Only 2×2 SAHI** có thể bật/tắt trong Cài đặt).
  - Stage 2: `FoodClassifier.mlmodelc` (`EfficientNet-B0`, `224×224`, 30 món ăn Việt Nam) kèm ngưỡng cảnh báo OOD, Top-K gợi ý và chỉnh khẩu phần theo gram.
- **Home Screen Widget (`NutriLensWidget`):** WidgetKit cỡ Nhỏ & Vừa hiển thị vòng tròn Calo, Đạm/Carb/Béo, lượng nước uống trong ngày và chạm mở nhanh tab Quét AI (`nutrilens://scan`).
- **Nhật ký & Quản lý Dinh dưỡng:** Home Dashboard, Nhật ký bữa ăn, Khám phá món Việt (kèm ảnh Wikimedia Commons), Món tự tạo & Công thức, Thực đơn tuần, Gợi ý thông minh, Thống kê Swift Charts.
- **Quét Mã vạch (Barcode Scanner):** Tra cứu 3 tầng (Kho cá nhân SwiftData → Danh mục chuẩn Việt Nam → OpenFoodFacts API v2).
- **Xác thực & Đồng bộ Offline-First:**
  - Chế độ Khách (offline hoàn toàn) và tài khoản Supabase Auth (`KeychainSupabaseAuthStorage`, deep link `nutrilens://auth-callback`, khóa Face ID).
  - Hàng đợi `SyncMutationQueue` theo `userId`, `SyncEngine` tự động đẩy/kéo dữ liệu khi có mạng và cô lập bằng PostgreSQL Row Level Security (RLS).
- **Xuất dữ liệu, Nhắc nhở & Quyền riêng tư:** Xuất nhật ký bữa ăn ra CSV / JSON, đặt nhắc nhở bữa ăn hàng ngày qua `UNUserNotificationCenter`, kèm `PrivacyInfo.xcprivacy` chuẩn App Store.

## Tech Stack
| Layer | Công nghệ |
|---|---|
| Platform | iOS 17.0+ (Swift 6, SwiftUI) |
| Architecture | Clean Architecture + MVVM |
| AI On-Device | Apple Core ML (`FoodDetector` v2 + SAHI, `FoodClassifier`), Vision |
| Widget | WidgetKit (`NutriLensWidget` Small & Medium, App Group snapshot) |
| Local Persistence | SwiftData, Apple Keychain, LocalAuthentication |
| Backend & Sync | Supabase (`supabase-swift` `2.55.8`, PostgreSQL 17, RLS, Private Storage) |
| Testing | XCTest, XCUITest (`NutriLensTests`, `NutriLensUITests`) |

## Cấu trúc chính
- `NutriLens/App/` — Điểm khởi chạy, `AppEnvironment`, `AppRouter`, `MainTabView`
- `NutriLens/AI/` — Pipeline Core ML 2 giai đoạn và model `.mlmodelc`
- `NutriLens/Core/` — `Backend/` (`SupabaseClientProvider`, `NetworkMonitorService`), `Persistence/`, `Security/`, `Utilities/`
- `NutriLens/Domain/` — Entities, UseCases, Repository Protocols
- `NutriLens/Data/` — SwiftData Repositories, `SyncEngine`, `SyncMutationQueue`, `AuthenticationRepository`
- `NutriLens/Features/` — Các màn hình SwiftUI theo từng module
- `NutriLensWidget/` — Home Screen Widget (`WidgetKit`) cỡ Nhỏ & Vừa
- `supabase/migrations/` — 4 migration SQL (16 bảng, RLS, bucket `food-images`, seed 35 món)

> NutriLens cung cấp thông tin ước tính dinh dưỡng tham khảo, không phải công cụ chẩn đoán hay thay thế tư vấn y tế chuyên môn.
