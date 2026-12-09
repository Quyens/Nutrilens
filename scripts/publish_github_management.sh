#!/usr/bin/env bash
#
# publish_github_management.sh
# Script đồng bộ hóa Hệ sinh thái GitHub (Project Charter Mục 7):
# - Branch Protection trên nhánh main (PR + 1 Peer Review + CI Checks)
# - Milestones (Sprint 1 -> Sprint 5)
# - Labels chuẩn QLDA & 10 WBS Issues có Acceptance Criteria
# CHỈ CHẠY KHI NGƯỜI DÙNG XÁC NHẬN CHÍNH THỨC.
#

set -e

REPO="Quyens/Nutrilens"

echo "================================================================="
echo "  NUTRILENS V1.0 — GITHUB ECOSYSTEM AUTOMATION (CHARTER SEC. 7)  "
echo "================================================================="
echo "Kho đích: https://github.com/${REPO}"
echo ""
read -p "Xác nhận thực thi ghi lên GitHub? (nhập 'yes' để tiếp tục): " CONFIRM

if [ "$CONFIRM" != "yes" ]; then
    echo "Đã hủy bỏ. Không có thay đổi nào được gửi lên GitHub."
    exit 0
fi

if ! command -v gh &> /dev/null; then
    echo "GitHub CLI (gh) chưa được cài đặt. Cài đặt bằng: brew install gh && gh auth login"
    exit 1
fi

echo ">> 1. Tạo các Labels chuẩn QLDA..."
gh label create "wbs" --color "1E5631" --description "Work Breakdown Structure task" -R "$REPO" --force || true
gh label create "ai-ml" --color "5319E7" --description "Core ML / Multi-Food AI & SAHI" -R "$REPO" --force || true
gh label create "widgetkit" --color "0E8A16" --description "Home Screen Widget extension" -R "$REPO" --force || true
gh label create "backend" --color "0052CC" --description "Supabase Sync, Auth & RLS" -R "$REPO" --force || true
gh label create "qa" --color "FBCA04" --description "Unit/UI Testing & UAT" -R "$REPO" --force || true
gh label create "change-request" --color "D93F0B" --description "CCB Approved Scope Change (CR)" -R "$REPO" --force || true

echo ">> 2. Tạo 5 Sprint Milestones..."
for SP in "Sprint 1 (Phase 00-02)" "Sprint 2 (Phase 03-05)" "Sprint 3 (Phase 06-07)" "Sprint 4 (Phase 08-09)" "Sprint 5 (Phase 10 - CR01 & CR02)"; do
    gh api -X POST "repos/${REPO}/milestones" -f title="$SP" -f state="closed" >/dev/null 2>&1 || true
done

echo ">> 3. Tạo các WBS User Story Issues (đối chiếu reports/qlda/04_github_projects_backlog.md)..."
gh issue create -R "$REPO" --title "[WBS 1.0-3.0] Core Clean Architecture, Auth (Face ID) & Meal Logging" \
  --label "wbs,enhancement" --assignee "Quyens" \
  --body "Hoàn thiện Clean Architecture + MVVM, Botanical Design System, Guest/Supabase Auth, Face ID, Nhật ký bữa ăn nhiều món, Hydration, Export CSV/JSON & Nhắc nhở. (Done — commit 7fb01c3)" || true

gh issue create -R "$REPO" --title "[WBS 4.0-6.0] Custom Foods, Recipes, Weekly Planner & Smart Suggestions" \
  --label "wbs,enhancement" --assignee "Thai1123" \
  --body "Xây dựng Món ăn tự tạo, Công thức, Thực đơn tuần (CopyDayPlanUseCase), Gợi ý thông minh & Khám phá món Việt kèm ảnh Wikimedia Commons. (Done)" || true

gh issue create -R "$REPO" --title "[WBS 7.0] 3-Tier Barcode Scanner (SwiftData -> Catalogue -> OpenFoodFacts v2)" \
  --label "wbs,backend" --assignee "thuan5587" \
  --body "Triển khai AVFoundation BarcodeCaptureService và tra cứu dinh dưỡng 3 tầng có fallback ngoại tuyến. (Done — BarcodeScannerTests 100% pass)" || true

gh issue create -R "$REPO" --title "[WBS 8.0] Two-Stage Core ML Multi-Food Pipeline v1 & Review UX" \
  --label "wbs,ai-ml" --assignee "levantien266" \
  --body "Tích hợp FoodDetector + FoodClassifier 30 món Việt, MultiFoodBoundingBoxOverlayView, MultiFoodReviewSheet (+ Thêm món) & EvaluationImages. (Done — commit dcf154f, 167b439)" || true

gh issue create -R "$REPO" --title "[WBS 9.0] Supabase Offline-First SyncEngine, RLS & ExpandedEvaluation QA" \
  --label "wbs,backend,qa" --assignee "thien2407" \
  --body "Hoàn thiện SyncMutationQueue theo userId, 4 SQL migrations RLS và bộ kiểm định 39 ảnh ExpandedEvaluation. (Done — commit 2025cd5, 6097ad7)" || true

gh issue create -R "$REPO" --title "[WBS 10.1-10.2] [CR-01] Retrain FoodDetector v2 & Missed-Only 2x2 SAHI" \
  --label "wbs,ai-ml,change-request" --assignee "Quyens" \
  --body "Huấn luyện lại SSDLite320 v2 trên 1.619 ảnh zero-leakage, hỗ trợ Float16/Float32, tích hợp Missed-Only 2x2 SAHI & nút gạt Settings. Recall tăng 59.84% -> 83.61%, 3+ món 31.43% -> 62.86%. (Done — commit 61d039c, a8195e3)" || true

gh issue create -R "$REPO" --title "[WBS 10.3-10.5] [CR-02] NutriLensWidget, PrivacyInfo.xcprivacy & Final QA" \
  --label "wbs,widgetkit,qa,change-request" --assignee "Quyens" \
  --body "Tạo target NutriLensWidget (Small/Medium + nutrilens://scan), PrivacyInfo.xcprivacy (CA92.1, C617.1), Việt hóa DesignSystem & 186/186 Unit Tests + 2/2 UI Smoke Tests PASS. (Done — commit 113897a, c497ee7)" || true

echo ">> 4. Bật Branch Protection trên nhánh main (yêu cầu PR + 1 Approval + CI Checks)..."
gh api -X PUT "repos/${REPO}/branches/main/protection" \
  -H "Accept: application/vnd.github+json" \
  --input - << 'JSON' || echo "Lưu ý: Branch Protection cần quyền Admin repo (và gói GitHub phù hợp nếu repo Private)."
{
  "required_status_checks": {
    "strict": true,
    "contexts": [
      "Lint, Formatting & Commit Conventions",
      "Build, SwiftLint & XCTest (macOS)"
    ]
  },
  "enforce_admins": false,
  "required_pull_request_reviews": {
    "required_approving_review_count": 1,
    "require_code_owner_reviews": true,
    "dismiss_stale_reviews": true
  },
  "restrictions": null
}
JSON

echo ">> Hoàn tất đồng bộ GitHub Ecosystem!"
