# Tổng Hợp Kiểm Định Chất Lượng (QA) & Số Liệu Hiệu Năng — NutriLens V1.0

**Ngày cập nhật:** 2026-12-09  
**Môi trường kiểm thử:** iPhone 17 Simulator (iOS), Apple Silicon MPS (PyTorch `2.8.0`, Core ML Tools `9.0`)

---

## 1. Kết Quả Kiểm Thử Tự Động (XCTest & XCUITest)

| Bộ kiểm thử | Số lượng | Đạt (Pass) | Lỗi (Fail) | Bỏ qua (Skip) | Ghi chú |
| :--- | :---: | :---: | :---: | :---: | :--- |
| `NutriLensTests` (Unit & Integration) | 187 | **186** | **0** | 1 | 1 test OpenFoodFacts live-network gated |
| `NutriLensUITests` (UI Smoke Tests) | 2 | **2** | **0** | 0 | `testTabBarNavigation`, `testPhase08MultiFoodRecognitionUXFlow` |

---

## 2. Hiệu Năng Mô Hình AI Nhận Diện Đa Món (`FoodDetector`)

Đánh giá trên tập test độc lập **60 ảnh / 122 ground-truth boxes** (`phase08_2_remediated/test`, IoU ≥ 0.50):

| Phiên bản | Precision | Recall | F1-Score | TP / 122 | Recall ảnh 3+ món (35 boxes) |
| :--- | :---: | :---: | :---: | :---: | :---: |
| **v1 (`thresh = 0.50`)** | 90.12% | 59.84% | 71.92% | 73 | 11 / 35 (31.43%) |
| **v2 (`thresh = 0.50`)** | 88.89% | 65.57% | 75.47% | 80 | 13 / 35 (37.14%) |
| **v2 (`thresh = 0.40`)** | 89.42% | 76.23% | **82.30%** | 93 | 16 / 35 (45.71%) |
| **v2 + Missed-Only 2×2 SAHI (`0.40 / 0.60`)** | 80.31% | **83.61%** | 81.93% | **102** | **22 / 35 (62.86%)** |

---

## 3. Lịch Sử Các Mốc Commit Quan Trọng Trên `origin/main`

- `7fb01c3`: Merge `feature/phase02-meal-logging` — Hoàn tất nhật ký bữa ăn & hydration.
- `a8195e3`: Đồng bộ bản nâng cấp `FoodDetector` v2 + SAHI, `PrivacyInfo.xcprivacy`, OpenFoodFacts, Face ID, Export CSV/JSON & Việt hóa UI.
- `113897a`: Bổ sung `NutriLensWidget` (Small & Medium) kèm `WidgetSnapshotService` và deep link `nutrilens://scan`.
