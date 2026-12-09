# GitHub Projects Backlog & User Stories — NutriLens V1.0

Tài liệu danh sách Epic và User Stories phục vụ đồng bộ GitHub Issues / Project Board (tương thích `scripts/publish_github_management.sh`).

---

## Epic 1: On-Device Multi-Food AI Recognition (WBS 8.0 & 10.1–10.2)
- **[FEAT] [Phase 07–08] Two-Stage Core ML Multi-Food Pipeline** (`@Quyens`, `@Thai1123`, `@levantien266`, `@thien2407`) — `Done`
  - Stage 1 (`FoodDetector.mlmodelc`) + Stage 2 (`FoodClassifier.mlmodelc`), dual NMS (IoU `0.45`, IoMin `0.75`), `MultiFoodBoundingBoxOverlayView`, `MultiFoodReviewSheet` kèm nút `+ Thêm món` thủ công, bộ ảnh `EvaluationImages` & `ExpandedEvaluation`.
- **[FEAT] [Phase 10] FoodDetector v2 Retraining & Missed-Only 2×2 SAHI** — `Done`
  - Mở rộng tập huấn luyện lên `1.619` ảnh train / `300` ảnh val (zero-leakage với 60 ảnh test).
  - Tích hợp `runMissedOnlySAHI` (2×2 overlapping tiles) nâng recall trên 60 ảnh test từ `59.84%` lên `83.61%` (và ảnh 3+ món từ `31.43%` lên `62.86%`).
  - Thêm nút gạt **"Quét sâu nhiều món (SAHI)"** trong `SettingsView`.

## Epic 2: Nutrition Diary, Hydration & Analytics (WBS 3.0–6.0)
- **[FEAT] [Phase 02] Multi-Item Meal Logging, Hydration & Data Export** — `Done`
  - Ghi nhận bữa ăn nhiều món, theo dõi nước uống hàng ngày, xuất dữ liệu CSV / JSON (`NutritionDataExportService`), nhắc nhở hàng ngày (`NotificationReminderService`).
- **[FEAT] [Phase 03–05] Custom Foods, Recipes, Weekly Planner & Smart Suggestions** — `Done`
  - Quản lý món riêng, công thức nấu ăn, lập thực đơn tuần (`CopyDayPlanUseCase`) và gợi ý món thông minh theo mục tiêu calo/dinh dưỡng.

## Epic 3: Barcode Scanner & OpenFoodFacts (WBS 7.0)
- **[FEAT] [Phase 06] 3-Tier Barcode Lookup (Local → Catalogue → OpenFoodFacts v2)** — `Done`
  - Quét mã vạch bằng AVFoundation (`BarcodeCaptureService`), tra cứu 3 tầng và cho phép lưu sản phẩm đóng gói mới vào SwiftData.

## Epic 4: Offline-First Cloud Sync & Security (WBS 2.0 & 9.0)
- **[FEAT] [Phase 09] Supabase Offline-First Sync & Face ID Lock** — `Done`
  - `SyncEngine` + `SyncMutationQueue` cô lập theo `userId`, 4 SQL migrations PostgreSQL 17 với Row Level Security (RLS), khóa Face ID (`BiometricAuthService`).

## Epic 5: Home Screen WidgetKit & App Store Readiness (WBS 10.3–10.5)
- **[FEAT] [Phase 10] NutriLensWidget Home Screen Extension (Small & Medium)** — `Done`
  - Hiển thị tiến độ Calo, Đạm/Carb/Béo, nước uống hôm nay và deep link `nutrilens://scan` mở thẳng tab Quét AI.
- **[CHORE] [Phase 10] PrivacyInfo.xcprivacy & Vietnamese UI Localization** (`@thien2407`, `@levantien266`) — `Done`
  - Bổ sung Privacy Manifest (`CA92.1`, `C617.1`), Việt hóa các chuỗi mặc định trong DesignSystem (`SearchField`, `ConfirmationSheet`, `LoadingView`).
