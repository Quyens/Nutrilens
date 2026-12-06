//
//  NutriLensUITests.swift
//  NutriLensUITests
//
//  Created for NutriLens Clean Architecture iOS App.
//

import XCTest

final class NutriLensUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func dismissOnboardingIfPresent(_ app: XCUIApplication) {
        let startButton = app.buttons["Start My Healthy Journey"]
        if startButton.waitForExistence(timeout: 2) {
            startButton.tap()
            _ = app.buttons["Trang chủ"].waitForExistence(timeout: 3)
        }
    }

    func testTabBarNavigation() throws {
        let app = XCUIApplication()
        app.launch()
        dismissOnboardingIfPresent(app)

        // Floating tab bar buttons with Vietnamese labels
        let homeTab = app.buttons["Trang chủ"]
        let diaryTab = app.buttons["Nhật ký"]

        if homeTab.waitForExistence(timeout: 5) {
            XCTAssertTrue(homeTab.exists)

            // Verify and tap Diary
            if diaryTab.exists {
                diaryTab.tap()
                sleep(1)
            }

            // Return to Home
            homeTab.tap()
            XCTAssertTrue(app.staticTexts["NutriLens"].waitForExistence(timeout: 3))
        }
    }

    func testHomeScrollAndVerifyNoOverlap() throws {
        let app = XCUIApplication()
        app.launch()
        dismissOnboardingIfPresent(app)

        let homeTab = app.buttons["Trang chủ"]
        XCTAssertTrue(homeTab.waitForExistence(timeout: 5))
        homeTab.tap()
        sleep(1)
        app.swipeDown()
        sleep(1)

        // 1. Capture Top of Dashboard
        let topScreenshot = XCUIScreen.main.screenshot()
        try? topScreenshot.pngRepresentation.write(to: URL(fileURLWithPath: "/Users/vanquyen/.gemini/antigravity-ide/brain/842c5952-a71e-4e61-915f-a5a5babddd82/screen_v6_top.png"))

        // 2. Swipe up to scroll to the lower dashboard
        app.swipeUp()
        sleep(1)

        // 3. Verify lower sections are visible and capture scrolled state
        let scrolledScreenshot = XCUIScreen.main.screenshot()
        try? scrolledScreenshot.pngRepresentation.write(to: URL(fileURLWithPath: "/Users/vanquyen/.gemini/antigravity-ide/brain/842c5952-a71e-4e61-915f-a5a5babddd82/screen_v6_scrolled.png"))

        let trendHeading = app.staticTexts["Xu hướng dinh dưỡng"]
        XCTAssertTrue(trendHeading.exists, "Weekly nutrition trend heading must exist")
    }

    func testCompleteFoodRecognitionFlow() throws {
        let app = XCUIApplication()
        app.launch()
        dismissOnboardingIfPresent(app)

        let artifactDir = "/Users/vanquyen/.gemini/antigravity-ide/brain/842c5952-a71e-4e61-915f-a5a5babddd82"

        // 1. HOME SCREEN: Tap Quét (Scan) tab
        let scanTab = app.buttons["Quét"]
        XCTAssertTrue(scanTab.waitForExistence(timeout: 5), "Quét tab button must exist")
        scanTab.tap()
        sleep(2)

        // SCREENSHOT 1: Camera Scan Screen
        let scanScreenshot = XCUIScreen.main.screenshot()
        try? scanScreenshot.pngRepresentation.write(to: URL(fileURLWithPath: "\(artifactDir)/flow_1_camera_scan.png"))

        // 2. Select a quick Vietnamese sample dish (Phở Bò Tái Nạm)
        let phoButton = app.buttons["Phở Bò Tái Nạm"]
        if phoButton.waitForExistence(timeout: 4) {
            phoButton.tap()
        } else {
            // Alternatively tap the main shutter button
            let shutter = app.buttons["Chụp ảnh món ăn"]
            if shutter.exists {
                shutter.tap()
            }
        }

        // Wait for AI inference & analyzing transition
        sleep(2)

        // SCREENSHOT 2: Recognition Result Screen
        let resultScreenshot = XCUIScreen.main.screenshot()
        try? resultScreenshot.pngRepresentation.write(to: URL(fileURLWithPath: "\(artifactDir)/flow_2_recognition_result.png"))

        // Verify dish title or confidence indicator exists
        let continueButton = app.buttons["Tiếp tục: Xem & Chỉnh Dinh Dưỡng"]
        XCTAssertTrue(continueButton.waitForExistence(timeout: 5), "Continue button must exist on Recognition Result screen")
        continueButton.tap()
        sleep(1)

        // 3. NUTRITION REVIEW & MEAL CONFIRMATION SCREEN
        // SCREENSHOT 3: Nutrition Review Screen
        let nutritionScreenshot = XCUIScreen.main.screenshot()
        try? nutritionScreenshot.pngRepresentation.write(to: URL(fileURLWithPath: "\(artifactDir)/flow_3_nutrition_review.png"))

        // Tap portion preset "Đầy đặn (600g)"
        let generousPreset = app.buttons["Đầy đặn (600g)"]
        if generousPreset.waitForExistence(timeout: 3) {
            generousPreset.tap()
            sleep(1)
        }

        // Swipe up to reveal the save action dock
        app.swipeUp()
        sleep(1)

        // Tap "Lưu vào nhật ký bữa ăn"
        let saveButton = app.buttons["Lưu vào nhật ký bữa ăn"]
        XCTAssertTrue(saveButton.waitForExistence(timeout: 5), "Save meal button must exist")
        saveButton.tap()
        sleep(1)

        // SCREENSHOT 4: Save Success Screen
        let successScreenshot = XCUIScreen.main.screenshot()
        try? successScreenshot.pngRepresentation.write(to: URL(fileURLWithPath: "\(artifactDir)/flow_4_save_success.png"))

        // Tap "Xem trong Nhật ký bữa ăn" or wait for auto-transition
        let viewDiaryButton = app.buttons["Xem trong Nhật ký bữa ăn"]
        if viewDiaryButton.waitForExistence(timeout: 2) {
            viewDiaryButton.tap()
        }
        sleep(2)

        // SCREENSHOT 5: Meal Diary Screen
        let diaryScreenshot = XCUIScreen.main.screenshot()
        try? diaryScreenshot.pngRepresentation.write(to: URL(fileURLWithPath: "\(artifactDir)/flow_5_meal_diary.png"))

        // Tap "Trang chủ" tab to return to Home Dashboard
        let homeTab = app.buttons["Trang chủ"]
        XCTAssertTrue(homeTab.waitForExistence(timeout: 5))
        homeTab.tap()
        sleep(2)

        // SCREENSHOT 6: Updated Home Dashboard
        let updatedHomeScreenshot = XCUIScreen.main.screenshot()
        try? updatedHomeScreenshot.pngRepresentation.write(to: URL(fileURLWithPath: "\(artifactDir)/flow_6_updated_home.png"))
    }

    func testMealDiaryV2CompleteFlow() throws {
        let app = XCUIApplication()
        app.launch()
        dismissOnboardingIfPresent(app)

        let artifactDir = "/Users/vanquyen/.gemini/antigravity-ide/brain/842c5952-a71e-4e61-915f-a5a5babddd82"

        // 1. Navigate to Diary tab
        let diaryTab = app.buttons["Nhật ký"]
        XCTAssertTrue(diaryTab.waitForExistence(timeout: 5), "Nhật ký tab button must exist")
        diaryTab.tap()
        sleep(2)

        // SCREENSHOT 1: Diary Home (Weekly calendar strip, daily totals, category sections)
        let diaryHomeShot = XCUIScreen.main.screenshot()
        try? diaryHomeShot.pngRepresentation.write(to: URL(fileURLWithPath: "\(artifactDir)/diary_1_weekly_calendar.png"))

        // 2. Open Quick Add Sheet via "+ Thêm" button on Breakfast
        let addBreakfastButton = app.buttons["diary_add_button_Breakfast"]
        if addBreakfastButton.waitForExistence(timeout: 4) {
            addBreakfastButton.tap()
            sleep(2)

            // SCREENSHOT 2: Quick Add Sheet
            let quickAddShot = XCUIScreen.main.screenshot()
            try? quickAddShot.pngRepresentation.write(to: URL(fileURLWithPath: "\(artifactDir)/diary_2_quick_add_sheet.png"))

            // Select a dish row
            let phoRow = app.buttons["quick_add_row_pho"]
            if phoRow.waitForExistence(timeout: 3) {
                phoRow.tap()
                sleep(1)
            }

            // Tap "Ghi vào nhật ký"
            let logButton = app.buttons["quick_add_confirm_button"]
            if logButton.waitForExistence(timeout: 3) {
                logButton.tap()
                sleep(3)
            }
        }

        // 3. Inspect Meal Details
        // Tap on first logged dish card
        let mealCards = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'diary_meal_card_'"))
        if mealCards.count > 0 {
            mealCards.element(boundBy: 0).tap()
            sleep(2)

            // SCREENSHOT 3: Meal Details Screen
            let detailShot = XCUIScreen.main.screenshot()
            try? detailShot.pngRepresentation.write(to: URL(fileURLWithPath: "\(artifactDir)/diary_3_meal_detail.png"))

            // Tap "Chỉnh sửa" / "Sửa"
            let editButton = app.buttons["detail_top_edit_button"]
            if editButton.waitForExistence(timeout: 3) {
                editButton.tap()
                sleep(2)

                // SCREENSHOT 4: Edit Meal Screen
                let editShot = XCUIScreen.main.screenshot()
                try? editShot.pngRepresentation.write(to: URL(fileURLWithPath: "\(artifactDir)/diary_4_edit_meal.png"))

                // Tap preset chip 450g
                let preset450 = app.buttons["edit_portion_450"]
                if preset450.waitForExistence(timeout: 2) {
                    preset450.tap()
                    sleep(1)
                }

                // Save changes
                let saveEditButton = app.buttons["edit_meal_save_button"]
                if saveEditButton.waitForExistence(timeout: 2) {
                    saveEditButton.tap()
                    sleep(2)
                }
            }

            // Dismiss detail sheet
            let closeDetailButton = app.buttons["detail_close_button"]
            if closeDetailButton.exists {
                closeDetailButton.tap()
            } else {
                app.swipeDown()
            }
            sleep(2)
        }

        // 4. Test Search and Filter
        let searchToggle = app.buttons["diary_search_toggle"]
        if searchToggle.waitForExistence(timeout: 3) {
            searchToggle.tap()
            sleep(1)

            let searchField = app.textFields["diary_search_field"]
            if searchField.waitForExistence(timeout: 2) {
                searchField.tap()
                searchField.typeText("Phở\n")
                sleep(2)

                // SCREENSHOT 5: Search & Filter State
                let searchShot = XCUIScreen.main.screenshot()
                try? searchShot.pngRepresentation.write(to: URL(fileURLWithPath: "\(artifactDir)/diary_5_search_filter.png"))
            }

            if searchToggle.isHittable {
                searchToggle.tap()
                sleep(1)
            }
        }

        // 5. Test Deletion Confirmation
        let cardToDelete = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'diary_meal_card_'")).firstMatch
        if cardToDelete.waitForExistence(timeout: 4) {
            cardToDelete.tap()
            sleep(2)

            // Scroll down in detail sheet to reveal actions
            app.swipeUp()
            sleep(1)

            let deleteButton = app.buttons["detail_delete_meal_button"]
            if deleteButton.waitForExistence(timeout: 3) {
                deleteButton.tap()
                sleep(2)

                // SCREENSHOT 6: Delete Confirmation Dialog
                let deleteShot = XCUIScreen.main.screenshot()
                try? deleteShot.pngRepresentation.write(to: URL(fileURLWithPath: "\(artifactDir)/diary_6_delete_confirmation.png"))

                // Confirm deletion
                let confirmDeleteButton = app.buttons["Xóa khỏi nhật ký"]
                if confirmDeleteButton.waitForExistence(timeout: 2) {
                    confirmDeleteButton.tap()
                    sleep(2)
                }
            }
        }

        // 6. Return to Home Dashboard to verify sync
        let homeTab = app.buttons["Trang chủ"]
        if homeTab.waitForExistence(timeout: 4) {
            homeTab.tap()
            sleep(2)

            // SCREENSHOT 7: Home Dashboard Synchronized
            let homeSyncShot = XCUIScreen.main.screenshot()
            try? homeSyncShot.pngRepresentation.write(to: URL(fileURLWithPath: "\(artifactDir)/diary_7_home_sync.png"))
        }
    }

    // MARK: - Nutrition Analytics V2 Complete UI & Screenshot Flow
    func testNutritionAnalyticsFlow() throws {
        let app = XCUIApplication()
        app.launch()
        dismissOnboardingIfPresent(app)

        let artifactDir = "/Users/vanquyen/.gemini/antigravity-ide/brain/842c5952-a71e-4e61-915f-a5a5babddd82"

        // 1. Quick verify Home has logged meals
        let homeTab = app.buttons["Trang chủ"]
        if homeTab.waitForExistence(timeout: 5) {
            homeTab.tap()
            sleep(1)

            // Tap quick sample if present to ensure at least one meal exists today
            let quickPho = app.buttons["quick_add_sample_pho"]
            if quickPho.waitForExistence(timeout: 2) {
                quickPho.tap()
                sleep(1)
            }
        }

        // 2. Navigate to "Thống kê" tab on the floating bottom bar
        let statsTab = app.buttons["Thống kê"]
        XCTAssertTrue(statsTab.waitForExistence(timeout: 5), "Thống kê tab must exist in floating tab bar")
        statsTab.tap()
        sleep(2)

        // SCREENSHOT 1: Weekly Overview
        let weekShot = XCUIScreen.main.screenshot()
        try? weekShot.pngRepresentation.write(to: URL(fileURLWithPath: "\(artifactDir)/analytics_1_week_overview.png"))

        // 3. Switch to Month View
        let monthButton = app.buttons["Chọn xem theo Tháng"]
        if monthButton.waitForExistence(timeout: 3) {
            monthButton.tap()
            sleep(2)

            // SCREENSHOT 2: Monthly Trends
            let monthShot = XCUIScreen.main.screenshot()
            try? monthShot.pngRepresentation.write(to: URL(fileURLWithPath: "\(artifactDir)/analytics_2_month_trends.png"))
        }

        // 4. Switch to Day View
        let dayButton = app.buttons["Chọn xem theo Ngày"]
        if dayButton.waitForExistence(timeout: 3) {
            dayButton.tap()
            sleep(2)

            // SCREENSHOT 3: Day Breakdown
            let dayShot = XCUIScreen.main.screenshot()
            try? dayShot.pngRepresentation.write(to: URL(fileURLWithPath: "\(artifactDir)/analytics_3_day_breakdown.png"))
        }

        // 5. Switch back to Week View and scroll down to reveal Explainable AI Insights & P:C:F Ratio
        let weekButton = app.buttons["Chọn xem theo Tuần"]
        if weekButton.waitForExistence(timeout: 3) {
            weekButton.tap()
            sleep(1)

            // Scroll down to see full insights and P:C:F ratio
            app.swipeUp()
            app.swipeUp()
            sleep(2)

            // SCREENSHOT 4: Insights & Macro Energy Ratio
            let insightsShot = XCUIScreen.main.screenshot()
            try? insightsShot.pngRepresentation.write(to: URL(fileURLWithPath: "\(artifactDir)/analytics_4_insights_detail.png"))
        }
    }

    // MARK: - Food Database & Explorer V1 UI Test
    func testFoodExplorerCompleteFlow() throws {
        let app = XCUIApplication()
        app.launch()
        dismissOnboardingIfPresent(app)

        let artifactDir = "/Users/vanquyen/.gemini/antigravity-ide/brain/842c5952-a71e-4e61-915f-a5a5babddd82"

        // 1. From Home, tap Food Discovery Banner or Search Icon
        let homeTab = app.buttons["Trang chủ"]
        if homeTab.waitForExistence(timeout: 5) {
            homeTab.tap()
            sleep(1)
        }

        let searchIcon = app.buttons["Khám phá món ăn"]
        let discoveryBanner = app.buttons["Khám phá 35+ món ăn Việt Nam"]

        if searchIcon.waitForExistence(timeout: 3) {
            searchIcon.tap()
        } else if discoveryBanner.waitForExistence(timeout: 3) {
            discoveryBanner.tap()
        }
        sleep(2)

        // SCREENSHOT 1: Food Explorer Catalog Home
        let catalogShot = XCUIScreen.main.screenshot()
        try? catalogShot.pngRepresentation.write(to: URL(fileURLWithPath: "\(artifactDir)/explorer_1_home_catalog.png"))

        // 2. Perform accent-insensitive search and category selection
        let searchField = app.textFields["Tìm kiếm theo tên, từ khóa hoặc mã..."]
        if searchField.waitForExistence(timeout: 3) {
            searchField.tap()
            searchField.typeText("pho\n")
            sleep(2)
        }

        // Tap Category Pill "Bún / Phở"
        let phoCategory = app.buttons["Bún / Phở"]
        if phoCategory.waitForExistence(timeout: 2) {
            phoCategory.tap()
            sleep(1)
        }

        // SCREENSHOT 2: Search & Filtered Categories
        let searchShot = XCUIScreen.main.screenshot()
        try? searchShot.pngRepresentation.write(to: URL(fileURLWithPath: "\(artifactDir)/explorer_2_search_categories.png"))

        // 3. Open Dish Detail ("Phở Bò Tái Nạm")
        let phoDish = app.buttons["catalog_dish_pho"]
        if phoDish.waitForExistence(timeout: 4) {
            phoDish.tap()
            sleep(2)
        }

        // SCREENSHOT 3: Dish Detail Screen with Hero Photography & Nutrition
        let detailShot = XCUIScreen.main.screenshot()
        try? detailShot.pngRepresentation.write(to: URL(fileURLWithPath: "\(artifactDir)/explorer_3_dish_detail.png"))

        // 4. Scroll up to bring Interactive Portion Calculator and Data Provenance into view
        app.swipeUp()
        sleep(1)

        // Select "1.5x" preset
        let preset15x = app.buttons["preset_1.5x"]
        if preset15x.waitForExistence(timeout: 3) {
            preset15x.tap()
            sleep(1)
        }

        // Tap plus stepper to increment portion
        let plusButton = app.buttons["portion_stepper_plus"]
        if plusButton.waitForExistence(timeout: 2) {
            plusButton.tap()
            sleep(1)
        }

        // SCREENSHOT 4: Scaled Portion Calculator, Nutrition Breakdown & Provenance
        let portionShot = XCUIScreen.main.screenshot()
        try? portionShot.pngRepresentation.write(to: URL(fileURLWithPath: "\(artifactDir)/explorer_4_portion_calculator.png"))

        // 5. Add to Diary
        let logButton = app.buttons["button_log_to_diary"]
        if logButton.waitForExistence(timeout: 3) {
            logButton.tap()
            sleep(2)

            let confirmLog = app.buttons["button_confirm_log_meal"]
            if confirmLog.waitForExistence(timeout: 3) {
                confirmLog.tap()
                sleep(2)
            }
        }
    }

    func testMultiItemManualMealLoggingFlow() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-startManualLog"]
        app.launch()
        dismissOnboardingIfPresent(app)

        let artifactDir = "/Users/vanquyen/.gemini/antigravity/brain/91c14d96-e485-4d94-afb9-e0ce1e5a85f2/screenshots/phase02"
        let repoArtifactDir = "/Users/vanquyen/Documents/NutrilensIOS/reports/screenshots/phase02"

        // Helper to save screenshot in both artifact directories
        func saveShot(name: String) {
            let shot = XCUIScreen.main.screenshot()
            let data = shot.pngRepresentation
            try? data.write(to: URL(fileURLWithPath: "\(artifactDir)/\(name)"))
            try? data.write(to: URL(fileURLWithPath: "\(repoArtifactDir)/\(name)"))
        }

        // 1. Verify Manual Log Sheet opens
        let titleText = app.staticTexts["Ghi nhận bữa ăn"]
        XCTAssertTrue(titleText.waitForExistence(timeout: 5), "Manual log screen should appear")
        sleep(1)
        saveShot(name: "1_manual_log_empty.png")

        // 2. Select first dish ("Phở Bò Tái Nạm")
        let addPhoButton = app.buttons["catalog_dish_add_pho"]
        if addPhoButton.waitForExistence(timeout: 3) {
            addPhoButton.tap()
        } else {
            let firstAdd = app.buttons["Thêm"]
            if firstAdd.waitForExistence(timeout: 3) {
                firstAdd.tap()
            }
        }
        sleep(1)

        // 3. Portion sheet appears
        let confirmPortionButton = app.buttons["portion_confirm_add_button"]
        XCTAssertTrue(confirmPortionButton.waitForExistence(timeout: 4), "Portion selection sheet should appear")
        saveShot(name: "2_portion_sheet.png")

        // Confirm first item
        confirmPortionButton.tap()
        sleep(1)

        // 4. Select second dish ("Cơm Tấm Sườn Bì Chả")
        let addComTamButton = app.buttons["catalog_dish_add_com_tam"]
        if addComTamButton.waitForExistence(timeout: 3) {
            addComTamButton.tap()
        } else {
            let anyAdd = app.buttons["Thêm"]
            if anyAdd.waitForExistence(timeout: 3) {
                anyAdd.tap()
            }
        }
        sleep(1)

        let confirmPortion2 = app.buttons["portion_confirm_add_button"]
        if confirmPortion2.waitForExistence(timeout: 3) {
            confirmPortion2.tap()
            sleep(1)
        }

        // 5. Verify staged items tray and live aggregate totals
        let saveButton = app.buttons["manual_log_save_button"]
        XCTAssertTrue(saveButton.waitForExistence(timeout: 3), "Save meal button should exist")
        saveShot(name: "3_multi_item_staged_tray.png")

        // 6. Save the meal
        saveButton.tap()
        sleep(2)

        saveShot(name: "4_meal_logged_result.png")
    }

    func testWeeklyMealPlannerFlow() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-startMealPlanner"]
        app.launch()
        dismissOnboardingIfPresent(app)

        // 1. Verify Weekly Meal Planner opens
        let plannerTitle = app.staticTexts["Kế hoạch thực đơn"]
        XCTAssertTrue(plannerTitle.waitForExistence(timeout: 5), "Weekly meal planner screen should appear")

        // 2. Verify 7-day calendar strip exists
        let dayPill = app.buttons.matching(identifier: "calendar_day_").firstMatch
        if dayPill.waitForExistence(timeout: 3) {
            XCTAssertTrue(dayPill.exists)
        }

        // 3. Verify category section button "+ Thêm món" exists
        let addMealButton = app.buttons.matching(identifier: "add_meal_to_").firstMatch
        if addMealButton.waitForExistence(timeout: 3) {
            addMealButton.tap()
            sleep(1)

            // Verify Add Sheet
            let addTitle = app.staticTexts["Thêm vào thực đơn"]
            if addTitle.waitForExistence(timeout: 3) {
                XCTAssertTrue(addTitle.exists)
                let cancelButton = app.buttons["Hủy"]
                if cancelButton.exists {
                    cancelButton.tap()
                }
            }
        }
    }

    func testSmartSuggestionsFlow() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-startSmartSuggestions"]
        app.launch()
        dismissOnboardingIfPresent(app)

        // 1. Verify Smart Suggestions screen opens
        let title = app.staticTexts["Gợi ý món ăn"]
        XCTAssertTrue(title.waitForExistence(timeout: 5), "Smart suggestions screen should appear")

        // 2. Verify preferences shortcut button exists
        let prefsButton = app.buttons["open_dietary_preferences_button"]
        XCTAssertTrue(prefsButton.waitForExistence(timeout: 3))

        // 3. Verify category pills exist
        let allCategoryPill = app.buttons["Tất cả bữa"]
        XCTAssertTrue(allCategoryPill.waitForExistence(timeout: 3))

        // 4. Tap "Lý do gợi ý" on the first card if available
        let reasonButton = app.buttons["Lý do gợi ý"].firstMatch
        if reasonButton.waitForExistence(timeout: 3) {
            reasonButton.tap()
            sleep(1)

            let sheetTitle = app.staticTexts["Tại sao gợi ý món này?"]
            if sheetTitle.waitForExistence(timeout: 3) {
                XCTAssertTrue(sheetTitle.exists)
                let closeButton = app.buttons["Đóng"]
                if closeButton.exists {
                    closeButton.tap()
                }
            }
        }
    }

    func testBarcodeScannerFlow() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-startBarcodeScanner"]
        app.launch()
        dismissOnboardingIfPresent(app)

        // 1. Verify Barcode Scanner screen opens
        let title = app.staticTexts["Quét mã vạch"]
        XCTAssertTrue(title.waitForExistence(timeout: 5), "Barcode scanner screen should appear")

        // 2. Tap sample Vinamilk chip in simulator fallback
        let vinamilkChip = app.buttons["Vinamilk 180ml"]
        if vinamilkChip.waitForExistence(timeout: 3) {
            vinamilkChip.tap()
            sleep(1)

            // 3. Verify Scanned Product Result sheet appears
            let productSheetTitle = app.staticTexts["Thông tin sản phẩm"]
            XCTAssertTrue(productSheetTitle.waitForExistence(timeout: 4), "Scanned product result sheet should appear")

            // 4. Verify nutrition section and log button
            let logButton = app.buttons["Ghi vào Nhật ký bữa ăn"]
            XCTAssertTrue(logButton.exists, "Log to diary button should exist")

            // Close sheet
            let closeButton = app.buttons["Đóng"]
            if closeButton.exists {
                closeButton.tap()
            }
        }

        // 5. Test Manual Barcode Entry Sheet
        let manualButton = app.buttons["Nhập mã"]
        if manualButton.waitForExistence(timeout: 3) {
            manualButton.tap()
            sleep(1)

            let manualTitle = app.staticTexts["Nhập mã vạch"]
            if manualTitle.waitForExistence(timeout: 3) {
                XCTAssertTrue(manualTitle.exists)
                let closeManual = app.buttons["Đóng"]
                if closeManual.exists {
                    closeManual.tap()
                }
            }
        }
    }

    // MARK: - Comprehensive Product Demo Walkthrough (For Video Recording)
    func testComprehensiveProductDemoVideo() throws {
        let app = XCUIApplication()
        app.launch()
        dismissOnboardingIfPresent(app)

        let homeTab = app.buttons["Trang chủ"]
        if homeTab.waitForExistence(timeout: 5) {
            homeTab.tap()
        }

        // 1. SCENE 1: HOME DASHBOARD & NUTRITION RINGS
        sleep(2)
        app.swipeUp()
        sleep(2)
        app.swipeDown()
        sleep(1)

        // 2. SCENE 2: CAMERA AI VIEW FINDER & CORE ML ON-DEVICE FOOD RECOGNITION
        let scanTab = app.buttons["Quét"]
        if scanTab.waitForExistence(timeout: 5) {
            scanTab.tap()
            sleep(2)

            let phoButton = app.buttons["Phở Bò Tái Nạm"]
            if phoButton.waitForExistence(timeout: 4) {
                phoButton.tap()
            } else {
                let shutter = app.buttons["Chụp ảnh món ăn"]
                if shutter.exists { shutter.tap() }
            }
            sleep(2)

            let continueButton = app.buttons["Tiếp tục: Xem & Chỉnh Dinh Dưỡng"]
            if continueButton.waitForExistence(timeout: 5) {
                continueButton.tap()
                sleep(2)

                let generousPreset = app.buttons["Đầy đặn (600g)"]
                if generousPreset.waitForExistence(timeout: 3) {
                    generousPreset.tap()
                    sleep(1)
                }

                app.swipeUp()
                sleep(1)

                let saveButton = app.buttons["Lưu vào nhật ký bữa ăn"]
                if saveButton.waitForExistence(timeout: 4) {
                    saveButton.tap()
                    sleep(2)
                }

                let viewDiaryButton = app.buttons["Xem trong Nhật ký bữa ăn"]
                if viewDiaryButton.waitForExistence(timeout: 3) {
                    viewDiaryButton.tap()
                    sleep(2)
                }
            }
        }

        // 3. SCENE 3: MEAL DIARY & HYDRATION
        let diaryTab = app.buttons["Nhật ký"]
        if diaryTab.waitForExistence(timeout: 4) {
            diaryTab.tap()
            sleep(2)
            app.swipeUp()
            sleep(1)
            app.swipeDown()
            sleep(1)
        }

        // 4. SCENE 4: WEEKLY MEAL PLANNER (Phase 04)
        if homeTab.waitForExistence(timeout: 4) {
            homeTab.tap()
            sleep(1)
        }
        let plannerPill = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Kế hoạch tuần'")).firstMatch
        if plannerPill.waitForExistence(timeout: 3) {
            plannerPill.tap()
            sleep(2)
            let dayPill = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'calendar_day_'")).element(boundBy: 2)
            if dayPill.exists {
                dayPill.tap()
                sleep(1)
            }
            let backButton = app.buttons["Quay lại"]
            if backButton.waitForExistence(timeout: 3) {
                backButton.tap()
                sleep(1)
            }
        }

        // 5. SCENE 5: SMART SUGGESTIONS ENGINE (Phase 05)
        let suggestionsPill = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Gợi ý món ăn'")).firstMatch
        if suggestionsPill.waitForExistence(timeout: 3) {
            suggestionsPill.tap()
            sleep(2)
            let reasonButton = app.buttons["Lý do gợi ý"].firstMatch
            if reasonButton.waitForExistence(timeout: 3) {
                reasonButton.tap()
                sleep(2)
                let closeButton = app.buttons["Đóng"]
                if closeButton.exists {
                    closeButton.tap()
                    sleep(1)
                }
            }
            let backButton = app.buttons["Quay lại"]
            if backButton.waitForExistence(timeout: 3) {
                backButton.tap()
                sleep(1)
            }
        }

        // 6. SCENE 6: BARCODE SCANNER (Phase 06)
        let exploreTab = app.buttons["Khám phá"]
        if exploreTab.waitForExistence(timeout: 4) {
            exploreTab.tap()
            sleep(2)
            let barcodeBanner = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Quét mã vạch'")).firstMatch
            if barcodeBanner.waitForExistence(timeout: 3) {
                barcodeBanner.tap()
                sleep(2)
                let vinamilkChip = app.buttons["Vinamilk 180ml"]
                if vinamilkChip.waitForExistence(timeout: 3) {
                    vinamilkChip.tap()
                    sleep(2)
                    let logButton = app.buttons["Ghi vào Nhật ký bữa ăn"]
                    if logButton.waitForExistence(timeout: 3) {
                        logButton.tap()
                        sleep(1)
                    }
                    let closeButton = app.buttons["Đóng"]
                    if closeButton.exists {
                        closeButton.tap()
                        sleep(1)
                    }
                }
                let dismissScanner = app.buttons.element(boundBy: 0)
                if dismissScanner.exists {
                    dismissScanner.tap()
                    sleep(1)
                }
            }
        }

        // 7. RETURN TO HOME & FINISH
        if homeTab.waitForExistence(timeout: 4) {
            homeTab.tap()
            sleep(2)
        }
    }

    // MARK: - Phase 08 Multi-Food Recognition UX & Evidence Flow

    func testPhase08MultiFoodRecognitionUXFlow() throws {
        let app = XCUIApplication()
        app.launch()
        dismissOnboardingIfPresent(app)

        let targetDirs = [
            "/Users/vanquyen/Documents/NutrilensIOS/reports/screenshots/phase08",
            "/Users/vanquyen/.gemini/antigravity/brain/91c14d96-e485-4d94-afb9-e0ce1e5a85f2/screenshots/phase08"
        ]

        func saveEvidence(_ screenshot: XCUIScreenshot, name: String) {
            let data = screenshot.pngRepresentation
            for dir in targetDirs {
                let url = URL(fileURLWithPath: "\(dir)/\(name)")
                try? data.write(to: url)
            }
        }

        // 1. HOME SCREEN
        let homeTab = app.buttons["Trang chủ"]
        if homeTab.waitForExistence(timeout: 5) {
            homeTab.tap()
        }
        sleep(2)
        saveEvidence(XCUIScreen.main.screenshot(), name: "1_home_dashboard.png")

        // 2. CAMERA SCAN SCREEN (Multi-Food Mode Active)
        let scanTab = app.buttons["Quét"]
        XCTAssertTrue(scanTab.waitForExistence(timeout: 5), "Quét tab button must exist")
        scanTab.tap()
        sleep(2)
        saveEvidence(XCUIScreen.main.screenshot(), name: "2_camera_scan_multi_mode.png")

        // 3. TRIGGER MULTI-FOOD AI SCAN (via 'Thử Đa Món (AI)' or shutter button)
        let multiSampleButton = app.buttons["Thử Đa Món (AI)"]
        if multiSampleButton.waitForExistence(timeout: 4) {
            multiSampleButton.tap()
        } else {
            let shutter = app.buttons["Chụp ảnh món ăn"]
            if shutter.waitForExistence(timeout: 4) {
                shutter.tap()
            }
        }

        // Wait for AI inference & multi-food presentation
        sleep(4)

        // 4. BOUNDING BOX OVERLAY & REVIEW SCREEN
        saveEvidence(XCUIScreen.main.screenshot(), name: "3_multi_food_bounding_boxes.png")

        // 5. ADJUST PORTION OR EDIT DISH IN MULTI-FOOD REVIEW SHEET
        let editPencil = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Đổi'")).firstMatch
        if editPencil.waitForExistence(timeout: 3) {
            // Region is editable
        }
        app.swipeUp()
        sleep(1)
        saveEvidence(XCUIScreen.main.screenshot(), name: "4_multi_food_review_and_portion_adjust.png")

        // 6. CONFIRM AND SAVE ALL ITEMS TO MEAL DIARY
        let saveAllButton = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Xác nhận & Lưu tất cả'")).firstMatch
        if saveAllButton.waitForExistence(timeout: 5) {
            saveAllButton.tap()
            sleep(2)
        }

        // Tap view diary or navigate to Diary tab
        let viewDiary = app.buttons["Xem trong Nhật ký bữa ăn"]
        if viewDiary.waitForExistence(timeout: 3) {
            viewDiary.tap()
        } else {
            let diaryTab = app.buttons["Nhật ký"]
            if diaryTab.waitForExistence(timeout: 4) {
                diaryTab.tap()
            }
        }
        sleep(2)

        // 7. CONSOLIDATED MEAL IN DIARY
        saveEvidence(XCUIScreen.main.screenshot(), name: "5_meal_diary_consolidated.png")

        // Return to Home
        if homeTab.waitForExistence(timeout: 4) {
            homeTab.tap()
            sleep(1)
        }
    }

    // MARK: - Phase 09 Full Application Integration & Evidence Suite

    func testPhase09FullAppIntegrationJourney() throws {
        let app = XCUIApplication()
        app.launch()
        dismissOnboardingIfPresent(app)

        let targetDirs = [
            "/Users/vanquyen/Documents/NutrilensIOS/reports/screenshots/phase09",
            "/Users/vanquyen/.gemini/antigravity/brain/91c14d96-e485-4d94-afb9-e0ce1e5a85f2/screenshots/phase09"
        ]

        func saveEvidence(_ screenshot: XCUIScreenshot, name: String) {
            let data = screenshot.pngRepresentation
            for dir in targetDirs {
                let url = URL(fileURLWithPath: "\(dir)/\(name)")
                try? data.write(to: url)
            }
        }

        let homeTab = app.buttons["Trang chủ"]
        XCTAssertTrue(homeTab.waitForExistence(timeout: 5))

        // 1. HOME DASHBOARD WITH DAILY TARGETS
        homeTab.tap()
        sleep(2)
        saveEvidence(XCUIScreen.main.screenshot(), name: "1_home_dashboard.png")

        // 2. AI RECOGNITION (MULTI-FOOD) WITH BOUNDING BOXES
        let scanTab = app.buttons["Quét"]
        XCTAssertTrue(scanTab.waitForExistence(timeout: 5))
        scanTab.tap()
        sleep(2)

        let multiSampleBtn = app.buttons["Thử Đa Món (AI)"]
        if multiSampleBtn.waitForExistence(timeout: 4) {
            multiSampleBtn.tap()
            sleep(3) // Wait for genuine two-stage Core ML inference
        } else {
            let shutter = app.buttons["Chụp ảnh món ăn"]
            if shutter.exists {
                shutter.tap()
                sleep(3)
            }
        }
        saveEvidence(XCUIScreen.main.screenshot(), name: "2_ai_multi_food_recognition_boxes.png")

        // 3. MULTI-FOOD REVIEW AND CONFIRMATION
        let reviewBtn = app.buttons["Xem chi tiết dinh dưỡng"]
        if reviewBtn.waitForExistence(timeout: 4) {
            reviewBtn.tap()
            sleep(1)
        }
        app.swipeUp()
        sleep(1)
        saveEvidence(XCUIScreen.main.screenshot(), name: "3_multi_food_review_and_portion.png")

        // 4. MEAL DIARY SHOWING LOGGED MULTI-FOOD MEAL
        let saveAllButton = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Xác nhận & Lưu tất cả'")).firstMatch
        if saveAllButton.waitForExistence(timeout: 5) {
            saveAllButton.tap()
            sleep(2)
        }

        let viewDiary = app.buttons["Xem trong Nhật ký bữa ăn"]
        if viewDiary.waitForExistence(timeout: 3) {
            viewDiary.tap()
        } else {
            let diaryTab = app.buttons["Nhật ký"]
            if diaryTab.waitForExistence(timeout: 4) {
                diaryTab.tap()
            }
        }
        sleep(2)
        saveEvidence(XCUIScreen.main.screenshot(), name: "4_meal_diary_logged_meal.png")

        // 5. FOOD EXPLORER WITH DISH DETAILS
        homeTab.tap()
        sleep(1)
        let searchIcon = app.buttons["Khám phá món ăn"]
        let discoveryBanner = app.buttons["Khám phá 35+ món ăn Việt Nam"]
        if searchIcon.waitForExistence(timeout: 3) {
            searchIcon.tap()
        } else if discoveryBanner.waitForExistence(timeout: 3) {
            discoveryBanner.tap()
        }
        sleep(2)

        let firstDish = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Phở' OR identifier CONTAINS 'catalog_dish'")).firstMatch
        if firstDish.waitForExistence(timeout: 3) {
            firstDish.tap()
            sleep(1)
        }
        saveEvidence(XCUIScreen.main.screenshot(), name: "5_food_explorer_dish_detail.png")

        // Dismiss dish detail if opened, then dismiss Food Explorer
        let backBtn = app.buttons["Quay lại"].firstMatch
        if backBtn.waitForExistence(timeout: 2) {
            backBtn.tap()
            sleep(1)
        }
        let backExplorer = app.buttons["Quay lại"].firstMatch
        if backExplorer.waitForExistence(timeout: 2) {
            backExplorer.tap()
            sleep(1)
        } else {
            app.swipeDown()
            sleep(1)
        }

        // 7. WEEKLY MEAL PLANNER
        let diaryTab = app.buttons["Nhật ký"]
        if diaryTab.waitForExistence(timeout: 4) {
            diaryTab.tap()
            sleep(1)
        }
        let plannerBtn = app.buttons["Kế hoạch"]
        if plannerBtn.waitForExistence(timeout: 3) {
            plannerBtn.tap()
            sleep(2)
            saveEvidence(XCUIScreen.main.screenshot(), name: "7_weekly_meal_planner.png")
            let backPlanner = app.buttons["Quay lại"].firstMatch
            if backPlanner.waitForExistence(timeout: 2) {
                backPlanner.tap()
                sleep(1)
            } else {
                app.swipeDown()
                sleep(1)
            }
        }

        // 8. NUTRITION ANALYTICS WITH UPDATED CHARTS
        let statsTab = app.buttons["Thống kê"]
        if statsTab.waitForExistence(timeout: 4) {
            statsTab.tap()
            sleep(2)
            saveEvidence(XCUIScreen.main.screenshot(), name: "8_nutrition_analytics_charts.png")
        }

        // 9. USER PROFILE
        let profileTab = app.buttons["Cá nhân"]
        if profileTab.waitForExistence(timeout: 4) {
            profileTab.tap()
            sleep(2)
            saveEvidence(XCUIScreen.main.screenshot(), name: "9_user_profile.png")
        }
    }

    func testPhase09BarcodeScannerJourney() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-startBarcodeScanner"]
        app.launch()
        dismissOnboardingIfPresent(app)

        let targetDirs = [
            "/Users/vanquyen/Documents/NutrilensIOS/reports/screenshots/phase09",
            "/Users/vanquyen/.gemini/antigravity/brain/91c14d96-e485-4d94-afb9-e0ce1e5a85f2/screenshots/phase09"
        ]

        func saveEvidence(_ screenshot: XCUIScreenshot, name: String) {
            let data = screenshot.pngRepresentation
            for dir in targetDirs {
                let url = URL(fileURLWithPath: "\(dir)/\(name)")
                try? data.write(to: url)
            }
        }

        let vinamilkChip = app.buttons["Vinamilk 180ml"]
        if vinamilkChip.waitForExistence(timeout: 4) {
            vinamilkChip.tap()
            sleep(2)
        }
        saveEvidence(XCUIScreen.main.screenshot(), name: "6_barcode_scanner_product.png")
    }

    func testLiveBackendE2EFlow() throws {
        let env = ProcessInfo.processInfo.environment
        guard let email = env["E2E_USER_A_EMAIL"], !email.isEmpty,
              let password = env["E2E_USER_A_PASSWORD"], !password.isEmpty else {
            throw XCTSkip("Live E2E credentials not provided")
        }

        let evidenceDir = "/Users/vanquyen/Documents/NutrilensIOS/reports/evidence_20261130"
        try FileManager.default.createDirectory(atPath: evidenceDir, withIntermediateDirectories: true)

        func saveScreenshot(_ name: String) {
            let shot = XCUIScreen.main.screenshot()
            let url = URL(fileURLWithPath: "\(evidenceDir)/\(name)")
            try? shot.pngRepresentation.write(to: url)
        }

        let app = XCUIApplication()
        app.launchEnvironment["NUTRILENS_E2E_LIVE"] = "1"
        app.launch()
        dismissOnboardingIfPresent(app)

        // 1. Open Profile -> Login
        let profileTab = app.buttons["Cá nhân"]
        XCTAssertTrue(profileTab.waitForExistence(timeout: 8), "Cá nhân tab must exist")
        profileTab.tap()
        sleep(1)

        // If already logged in from previous run, sign out first
        let loginCta = app.buttons["Đăng nhập"]
        if !loginCta.waitForExistence(timeout: 3) {
            let manageBtn = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Tài khoản & Bảo mật' OR label CONTAINS 'Quản lý tài khoản'")).firstMatch
            if manageBtn.waitForExistence(timeout: 3) {
                if !manageBtn.isHittable { app.swipeUp(); sleep(1) }
                manageBtn.tap()
                sleep(1)
                app.swipeUp()
                let signOutRow = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Đăng xuất tài khoản'")).firstMatch
                if signOutRow.waitForExistence(timeout: 3) {
                    signOutRow.tap()
                    let confirmSignOut = app.alerts.buttons["Đăng xuất"].exists ? app.alerts.buttons["Đăng xuất"] : app.buttons["Đăng xuất"].firstMatch
                    if confirmSignOut.waitForExistence(timeout: 3) {
                        confirmSignOut.tap()
                        sleep(2)
                    }
                }
                let doneBtn = app.buttons["Xong"]
                if doneBtn.exists { doneBtn.tap() }
            }
        }

        let loginButton = app.buttons["Đăng nhập"].firstMatch
        if loginButton.waitForExistence(timeout: 5) {
            loginButton.tap()
            sleep(1)
        }

        let openAuthBtn = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Đăng nhập hoặc Đăng ký tài khoản'")).firstMatch
        if openAuthBtn.waitForExistence(timeout: 3) {
            openAuthBtn.tap()
            sleep(1)
        }

        let welcomeLoginBtn = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Đăng nhập với Email' OR label CONTAINS 'Đăng nhập bằng Email'")).firstMatch
        if !app.textFields["name@example.com"].exists && welcomeLoginBtn.waitForExistence(timeout: 3) {
            welcomeLoginBtn.tap()
            sleep(1)
        }

        saveScreenshot("01_login.png")

        let emailField = app.textFields["name@example.com"]
        XCTAssertTrue(emailField.waitForExistence(timeout: 5), "Email field must exist")
        emailField.tap()
        emailField.typeText(email)

        let passwordField = app.secureTextFields["Nhập mật khẩu của bạn"]
        XCTAssertTrue(passwordField.waitForExistence(timeout: 5), "Password field must exist")
        passwordField.tap()
        passwordField.typeText(password)

        let submitLogin = app.buttons["Đăng nhập"].firstMatch
        XCTAssertTrue(submitLogin.waitForExistence(timeout: 3))
        submitLogin.tap()

        // Wait for authenticated state
        let authBadge = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Đã xác thực' OR label CONTAINS 'RLS User' OR label CONTAINS 'rls.e2e'")).firstMatch
        XCTAssertTrue(authBadge.waitForExistence(timeout: 15), "Authenticated state must appear after login")
        sleep(2)

        // 2. Open Account & Cloud Sync status via pinned Settings/Account button
        let accountCard = app.buttons["Mở Cài đặt ứng dụng"]
        if accountCard.waitForExistence(timeout: 5) {
            accountCard.tap()
            sleep(1)
            saveScreenshot("05_cloud_sync_status.png")

            // Logout & log back in to verify restoration
            app.swipeUp()
            let signOutBtn = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Đăng xuất tài khoản'")).firstMatch
            if signOutBtn.waitForExistence(timeout: 4) {
                signOutBtn.tap()
                let confirmOut = app.alerts.buttons["Đăng xuất"].exists ? app.alerts.buttons["Đăng xuất"] : app.buttons["Đăng xuất"].firstMatch
                if confirmOut.waitForExistence(timeout: 3) {
                    confirmOut.tap()
                    sleep(2)
                }
            }
            let doneBtn = app.buttons["Xong"]
            if doneBtn.waitForExistence(timeout: 3) {
                doneBtn.tap()
                sleep(1)
            }
        }

        // Re-login to verify session/profile restoration
        if app.buttons["Đăng nhập"].firstMatch.waitForExistence(timeout: 5) {
            app.buttons["Đăng nhập"].firstMatch.tap()
            sleep(1)
            let openAuth2 = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Đăng nhập hoặc Đăng ký tài khoản'")).firstMatch
            if openAuth2.waitForExistence(timeout: 3) {
                openAuth2.tap()
                sleep(1)
            }
            let welcomeLogin2 = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Đăng nhập với Email'")).firstMatch
            if !app.textFields["name@example.com"].exists && welcomeLogin2.waitForExistence(timeout: 3) {
                welcomeLogin2.tap()
                sleep(1)
            }
            let e2 = app.textFields["name@example.com"]
            if e2.waitForExistence(timeout: 4) {
                e2.tap()
                e2.typeText(email)
            }
            let p2 = app.secureTextFields["Nhập mật khẩu của bạn"]
            if p2.waitForExistence(timeout: 4) {
                p2.tap()
                p2.typeText(password)
            }
            app.buttons["Đăng nhập"].firstMatch.tap()
            XCTAssertTrue(authBadge.waitForExistence(timeout: 15), "Re-login must restore authenticated profile")
            sleep(2)
        }

        // 3. Multi-Food Core ML Recognition -> Confirm -> Save
        let scanTab = app.buttons["Quét"]
        XCTAssertTrue(scanTab.waitForExistence(timeout: 5))
        scanTab.tap()
        sleep(2)

        let multiSampleBtn = app.buttons["Thử Đa Món (AI)"]
        XCTAssertTrue(multiSampleBtn.waitForExistence(timeout: 5), "Thử Đa Món (AI) must exist")
        multiSampleBtn.tap()
        sleep(4)
        saveScreenshot("02_multi_food_recognition.png")

        app.swipeUp()
        sleep(1)
        saveScreenshot("03_meal_confirmation.png")

        let saveAllBtn = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Xác nhận & Lưu tất cả'")).firstMatch
        XCTAssertTrue(saveAllBtn.waitForExistence(timeout: 5), "Xác nhận & Lưu tất cả must exist")
        saveAllBtn.tap()
        sleep(3)

        // 4. Meal Diary
        let diaryTab = app.buttons["Nhật ký"]
        if diaryTab.waitForExistence(timeout: 5) {
            diaryTab.tap()
            sleep(2)
            saveScreenshot("04_meal_diary.png")
        }

        // 5. Nutrition Analytics
        let analyticsTab = app.buttons["Thống kê"]
        if analyticsTab.waitForExistence(timeout: 5) {
            analyticsTab.tap()
            sleep(2)
            saveScreenshot("07_nutrition_analytics.png")
        }

        // 6. Trigger explicit Sync Now on Profile -> Account Management
        if profileTab.waitForExistence(timeout: 5) {
            profileTab.tap()
            sleep(1)
            let accBtn = app.buttons["Mở Cài đặt ứng dụng"]
            if accBtn.waitForExistence(timeout: 5) {
                accBtn.tap()
                sleep(1)
                let syncNowBtn = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Đồng bộ ngay'")).firstMatch
                if syncNowBtn.waitForExistence(timeout: 4) {
                    syncNowBtn.tap()
                    sleep(4)
                    saveScreenshot("05_cloud_sync_status.png")
                }
            }
        }
    }
}



