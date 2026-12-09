# Bảng Phân Rã Công Việc (WBS) & Tiến Độ Dự Án NutriLens V1.0

**Môn học:** Quản trị dự án phần mềm — VKU (Giảng viên hướng dẫn: TS. Nguyễn Thanh Tuấn)  
**Nhóm thực hiện (5 thành viên):**  
- `@Quyens` (Trần Văn Quyền — PM / Tech Lead — Chức năng chính & kiến trúc lõi)  
- `@thuan5587` (Nguyễn Thanh Thuận — Data & Backend Lead / QA)  
- `@Thai1123` (Thái — Mobile UI/UX & AI Engineer)  
- `@levantien266` (Lê Văn Tiến — Support UI & Feature Engineer — Chức năng phụ trợ & fixtures)  
- `@thien2407` (Thiện — QA & Support Engineer — Kiểm thử mở rộng, Privacy & Việt hóa UI)  
**Cập nhật lần cuối:** 2026-12-09

---

## Tổng Quan Trạng Thái Các Giai Đoạn (WBS)

| Mã WBS | Giai đoạn / Hạng mục | Người phụ trách | Trạng thái | Sản phẩm bàn giao chính |
| :--- | :--- | :--- | :---: | :--- |
| **1.0** | **Phase 00 — Kiến trúc nền & Design System** | `@Quyens`, `@Thai1123` | ✅ Hoàn thành | Clean Architecture + MVVM, Botanical Design System, `AppRouter`, `SwiftDataStack` |
| **2.0** | **Phase 01 — Xác thực & Bảo mật Sinh trắc học** | `@Quyens`, `@thuan5587` | ✅ Hoàn thành | Guest Mode, Supabase Auth, `KeychainSupabaseAuthStorage`, `BiometricAuthService` (Face ID) |
| **3.0** | **Phase 02 — Nhật ký Bữa ăn & Hydration** | `@Quyens`, `@Thai1123` | ✅ Hoàn thành | `LogMealView`, `MealHistoryView`, `HydrationRecord`, xuất CSV/JSON (`NutritionDataExportService`) |
| **4.0** | **Phase 03 — Món ăn tự tạo & Công thức** | `@thuan5587`, `@Thai1123` | ✅ Hoàn thành | `CustomFood`, `Recipe`, `MyFoodsAndRecipesView`, `CalculateRecipeNutritionUseCase` |
| **5.0** | **Phase 04 — Thực đơn Tuần (Weekly Meal Planner)** | `@Thai1123`, `@Quyens` | ✅ Hoàn thành | `WeeklyMealPlan`, `PlannedMeal`, `CopyDayPlanUseCase`, `LogPlannedMealToDiaryUseCase` |
| **6.0** | **Phase 05 — Gợi ý Thông minh & Khám phá Món Việt** | `@thuan5587`, `@Thai1123` | ✅ Hoàn thành | `SmartMealSuggestionsUseCase`, `FoodExplorerView`, `WikimediaFoodImageService` |
| **7.0** | **Phase 06 — Quét Mã vạch 3 tầng (Barcode Scanner)** | `@Quyens`, `@thuan5587` | ✅ Hoàn thành | `BarcodeCaptureService`, `PackagedFoodRepository`, `OpenFoodFactsService` (API v2) |
| **8.0** | **Phase 07–08 — AI Nhận diện Đa món Core ML v1** | `@Quyens`, `@Thai1123`, `@levantien266`, `@thien2407` | ✅ Hoàn thành | `FoodDetector.mlmodelc`, `FoodClassifier.mlmodelc`, `MultiFoodBoundingBoxOverlayView`, `MultiFoodReviewSheet`, bộ ảnh `EvaluationImages` & `ExpandedEvaluation` |
| **9.0** | **Phase 09 — Supabase Offline-First Sync & CI** | `@Quyens`, `@thuan5587` | ✅ Hoàn thành | `SyncEngine`, `SyncMutationQueue`, 4 SQL migrations (RLS), `.github/workflows/ios-ci.yml` |
| **10.0** | **Phase 10 — Nâng cấp AI v2 (SAHI), WidgetKit & App Store Polish** | `@Quyens`, `@Thai1123` | ✅ Hoàn thành | **Chi tiết bên dưới (WBS 10.1 – 10.5)** |

---

## Chi Tiết Giai Đoạn Mới Nhất (WBS 10.0 — Phase 10)

| Mã WBS | Công việc | Tệp / Module chính | Trạng thái |
| :--- | :--- | :--- | :---: |
| **10.1** | Huấn luyện lại `FoodDetector` v2 (`SSDLite320-MobileNetV3`) trên tập `phase09_detector_v2` (1.619 train / 300 val, zero-leakage) và export `Float32` Core ML | `NutriLens/AI/Models/FoodDetector.mlmodelc` | ✅ Hoàn thành |
| **10.2** | Tích hợp **Missed-Only 2×2 SAHI** & giải mã `Float16`/`Float32` an toàn + nút gạt trong Cài đặt (`tiledSAHIEnabled`) | `CoreMLMultiFoodPipeline.swift`, `SettingsView.swift`, `SettingsViewModel.swift` | ✅ Hoàn thành |
| **10.3** | Bổ sung Privacy Manifest chuẩn App Store & chuẩn hóa tiếng Việt DesignSystem + `.gitignore` (`*.zip`) | `NutriLens/Resources/PrivacyInfo.xcprivacy`, `SearchField.swift`, `ConfirmationSheet.swift`, `LoadingView.swift` (`@thien2407`, `@levantien266`) | ✅ Hoàn thành |
| **10.4** | Xây dựng **Home Screen Widget (`NutriLensWidget`)** cỡ Nhỏ & Vừa, đồng bộ snapshot qua `WidgetSnapshotService` & deep link `nutrilens://scan` | `NutriLensWidget/NutriLensWidget.swift`, `WidgetSnapshotService.swift`, `HomeViewModel.swift`, `NutriLensApp.swift`, `AppRouter.swift` (`@Quyens`) | ✅ Hoàn thành |
| **10.5** | Kiểm thử toàn diện `NutriLensTests` (187 tests) + UI Smoke Tests (`NutriLensUITests`) và đồng bộ `origin/main` (`a8195e3`, `113897a`) | `RealImageMultiFoodEvaluationTests.swift`, `NutriLensUITests.swift` (`@Quyens`, `@thuan5587`, `@thien2407`) | ✅ Hoàn thành |
