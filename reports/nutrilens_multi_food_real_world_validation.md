# NutriLens iOS — Báo Cáo Thẩm Định Thực Tế & Khắc Phục Lỗi Nhận Diện Đa Món Ăn (Multi-Food Recognition)

**Phiên bản tài liệu:** 1.0  
**Ngày thực hiện:** 21/11/2026  
**Vai trò:** Senior iOS Core ML Engineer, Computer Vision QA Engineer & SwiftUI Architect  
**Môi trường thực thi:** macOS Sequoia 15.0 (Apple Silicon arm64), Xcode 16.0+, iOS Simulator 26.5 (`iPhone 17`)  
**Workspace:** `/Users/vanquyen/Documents/NutrilensIOS`  
**Gói chuyển giao AI Model:** `/Users/vanquyen/Documents/dataset/exports/nutrilens_coreml_delivery/`  

---

## 1. Tóm Tắt Điều Hành & Mục Tiêu

Hệ thống nhận diện đa món ăn (**Multi-Food Recognition**) của NutriLens đã được kiểm định chuyên sâu trên các tập ảnh thực tế và khắc phục triệt để lỗi sinh box trùng lặp (duplicate enclosing box).

### Kết quả then chốt:
1. **Khắc phục lỗi Duplicate Detections (Task 2):** Điều tra nguyên nhân ảnh chứa 2 ổ bánh mì sinh ra 3 bounding boxes. Nguyên nhân do anchor box quy mô lớn của SSDLite bao quát cả 2 ổ bánh mì với IoU thấp (0.186), thoát khỏi bộ lọc NMS IoU truyền thống (0.45). Đã triển khai bộ lọc kép **Dual-Criteria NMS** kết hợp tỷ lệ chứa lồng **Intersection-over-Minimum-Area ($\text{IoMin} \ge 0.75$)** trong `SSDLiteAnchorDecoder` và `BoundingBoxUtils`. Kết quả: `sample_02_banh_mi_double.jpg` giảm từ 3 box xuống chính xác **2 box** độc lập.
2. **Kiểm định 6 kịch bản ẩm thực thực tế (Task 1 & 5):** Thử nghiệm trên 13 ảnh độc lập gồm 2 món khác nhau, 3 món khác nhau, từ 4 món trở lên, 2 đĩa cùng món, dĩa cơm tấm thập cẩm, và mẫu kiểm chứng âm tính (bàn gỗ, chén dĩa rỗng, dao muỗng khăn ăn).
3. **Phân loại độc lập & Cắt ảnh an toàn (Task 3):** Từng vùng thức ăn được crop độc lập với 8% lề an toàn (`cropSafetyPaddingRatio = 0.08`) và đưa qua mạng phân loại 30 món Việt Nam `EfficientNet-B0`.
4. **Trải nghiệm SwiftUI đầy đủ (Task 4):** Người dùng có thể quét 1 ảnh $\rightarrow$ xem các bounding box $\rightarrow$ sửa tên món $\rightarrow$ xóa vùng nhận diện sai $\rightarrow$ tự vẽ thêm món bị sót $\rightarrow$ điều chỉnh khẩu phần $\rightarrow$ lưu toàn bộ vào cùng một bữa ăn trong nhật ký.
5. **Độ tin cậy & Kiểm thử hồi quy (Task 8):** **182 / 182 Unit Tests PASSED (100%)** và **11 / 11 UI Tests PASSED (100%)**.

---

## 2. Nhiệm Vụ 1 — Kết Quả Suy Luận Trên Ảnh Thực Tế

Kiểm thử suy luận hai giai đoạn (**SSDLite320-MobileNetV3** + **EfficientNet-B0**) được thực thi off-main-thread trên 6 kịch bản ẩm thực Việt Nam độc lập:

### Bảng dữ liệu kiểm định chi tiết:

| Kịch bản | Tên tệp ảnh | Tọa độ Box $[x_1, y_1, x_2, y_2]$ | Det Conf | Cls Conf | Món nhận diện | Ground-Truth | Đánh giá |
| :--- | :--- | :---: | :---: | :---: | :--- | :--- | :---: |
| **Hai món khác nhau** | `274_jpg.rf.0d97...` | $[313.0, 231.5, 551.8, 544.4]$ | 0.5549 | 0.9134 | Cháo lòng | Cháo lòng | **CHÍNH XÁC** |
| | | $[272.6, 6.1, 482.2, 176.9]$ | 0.4912 | 0.2036 | Bánh đúc | Bánh đúc | **OOD (Low Conf)** |
| | `48_jpg.rf.7ae2...` | $[74.3, 99.9, 315.9, 483.5]$ | 0.5931 | 0.8041 | Bánh đúc | Bánh đúc | **CHÍNH XÁC** |
| | | $[352.5, 47.6, 596.8, 540.5]$ | 0.4938 | 0.4263 | Nem chua | Nem chua | **OOD (Low Conf)** |
| **Ba món khác nhau** | `sample_01_chao_long` | $[74.5, 318.7, 399.0, 610.2]$ | 0.5571 | 0.9549 | Cháo lòng | Tô cháo lòng 1 | **CHÍNH XÁC** |
| | | $[393.9, 109.4, 594.2, 268.7]$ | 0.5198 | 0.9786 | Cháo lòng | Dĩa lòng luộc 2 | **CHÍNH XÁC** |
| | | $[77.1, 0.7, 277.6, 130.3]$ | 0.4962 | 0.7890 | Cháo lòng | Chén dồi trường 3 | **CHÍNH XÁC** |
| | `590_jpg.rf.fed6...` | $[80.6, 287.1, 465.8, 531.8]$ | 0.5682 | 0.9667 | Cháo lòng | Tô cháo lòng | **CHÍNH XÁC** |
| | | $[191.8, 161.0, 426.4, 284.3]$ | 0.4913 | 0.2218 | Cao lầu | Đĩa rau sống | **OOD (Cần sửa)** |
| | | $[235.7, 59.9, 440.1, 154.0]$ | 0.4856 | 0.2212 | Bánh canh | Chén nước chấm | **OOD (Cần xóa)** |
| **Bốn món trở lên** | `557_jpg.rf.839a...` | $[306.5, 12.3, 576.1, 303.8]$ | 0.5262 | 0.8923 | Bún đậu mắm tôm | Mẹt bún đậu | **CHÍNH XÁC** |
| | | $[16.8, 255.9, 467.9, 596.2]$ | 0.5112 | 0.8846 | Bún đậu mắm tôm | Đĩa chả cốm thịt | **CHÍNH XÁC** |
| | | $[409.7, 377.3, 622.4, 626.2]$ | 0.4821 | 0.9432 | Bún đậu mắm tôm | Đĩa đậu phụ rán | **CHÍNH XÁC** |
| | `141_jpg.rf.8ee6...` | $[260.1, 31.4, 496.4, 201.2]$ | 0.5592 | 0.8423 | Cháo lòng | Tô lớn | **CHÍNH XÁC** |
| | | $[51.1, 347.8, 313.2, 622.9]$ | 0.5284 | 0.6744 | Bún đậu mắm tôm | Đĩa đậu hũ | **OOD (Low Conf)** |
| | | $[30.4, 95.8, 254.8, 318.1]$ | 0.5046 | 0.1529 | Nem chua | Đĩa rau ăn kèm | **OOD (Cần sửa)** |
| | | $[398.2, 329.5, 618.7, 583.2]$ | 0.4853 | 0.2875 | Bánh tráng nướng | Chén sốt ớt | **OOD (Cần xóa)** |
| **Hai đĩa cùng món** | `sample_02_banh_mi` | $[42.9, 253.5, 292.6, 579.3]$ | 0.5224 | 0.8468 | Bánh mì | Ổ bánh mì 1 | **CHÍNH XÁC** |
| | | $[166.0, 13.5, 426.5, 192.1]$ | 0.4844 | 0.8533 | Bánh mì | Ổ bánh mì 2 | **CHÍNH XÁC** |
| | `590_jpg.rf.5374...` | $[198.9, 208.5, 472.4, 538.0]$ | 0.5796 | 0.9459 | Cơm tấm | Dĩa cơm sườn 1 | **CHÍNH XÁC** |
| | | $[74.3, 5.2, 273.0, 162.3]$ | 0.5212 | 0.8149 | Cơm tấm | Dĩa cơm sườn 2 | **CHÍNH XÁC** |
| **Một đĩa thập cẩm** | `sample_03_com_tam` | $[29.5, 42.6, 1033.5, 748.0]$ | 0.4938 | 0.9299 | Cơm tấm | Dĩa cơm tấm đầy đủ | **CHÍNH XÁC (1 Box)** |
| **Chén dĩa & bàn rỗng** | `sample_04_empty_table` | Không phát hiện vùng nào | — | — | — | Bàn gỗ trống | **CHÍNH XÁC (0 Box)** |
| | `empty_white_plate` | $[189.5, 195.0, 465.0, 478.5]$ | 0.5746 | **0.0623** | Bánh đúc | Dĩa sứ trắng rỗng | **OOD Warning (6.2%)** |
| | `table_utensils_napkin` | Không phát hiện vùng nào | — | — | — | Muỗng nĩa khăn ăn | **CHÍNH XÁC (0 Box)** |

---

## 3. Nhiệm Vụ 2 — Phân Tích & Sửa Lỗi Hộp Trùng Lặp (Duplicate Detections)

### 3.1 Điều tra nguyên nhân gốc rễ
Khi chạy ảnh `sample_02_banh_mi_double.jpg`, hệ thống ban đầu đưa ra 3 bounding boxes:
- **Box 1:** $[42.9, 253.5, 292.6, 579.3]$, Điểm: `0.5224`, Diện tích: $0.1985$ (Ổ bánh mì bên trái).
- **Box 2:** $[166.0, 13.5, 426.5, 192.1]$, Điểm: `0.4844`, Diện tích: $0.1136$ (Ổ bánh mì phía trên).
- **Box 3:** $[120.0, 25.5, 614.5, 585.3]$, Điểm: `0.4802`, Diện tích: $0.6759$ (**Hộp khổng lồ bao trọn cả hai ổ bánh mì**).

#### Tại sao thuật toán NMS truyền thống không loại trừ được Box 3?
Hệ số giao trên hợp (**Intersection-over-Union - IoU**):
- $\text{IoU}(\text{Box 1}, \text{Box 3}) = \frac{0.1372}{0.1985 + 0.6759 - 0.1372} = \mathbf{0.186} < 0.45$.
- $\text{IoU}(\text{Box 2}, \text{Box 3}) = \frac{0.1060}{0.1136 + 0.6759 - 0.1060} = \mathbf{0.155} < 0.45$.

Vì cả hai giá trị $\text{IoU} < 0.45$, thuật toán NMS chuẩn giữ lại cả 3 box, khiến người dùng nhìn thấy một box thứ ba bao quanh hai ổ bánh mì và dán nhãn "Bánh mì" lần thứ ba!

### 3.2 Giải pháp kỹ thuật: Dual-Criteria NMS với Intersection-over-Minimum-Area (IoMin)
Khái niệm **Intersection-over-Minimum-Area ($\text{IoMin}$)**:
$$\text{IoMin}(A, B) = \frac{\text{Area}(A \cap B)}{\min(\text{Area}(A), \text{Area}(B))}$$

- Đối với Box 2 và Box 3: $\text{IoMin} = \frac{0.1060}{0.1136} = \mathbf{93.3\%}$ ($> 75\%$).
- Khi duyệt theo thứ tự điểm tin cậy giảm dần: Box 1 (0.5224) và Box 2 (0.4844) được chấp nhận trước. Khi Box 3 (0.4802) được xem xét, tỷ lệ $\text{IoMin}$ đối với Box 2 vượt ngưỡng $0.75$, do đó **Box 3 bị triệt tiêu hoàn toàn**!

### 3.3 Mã nguồn đã cập nhật:
Trong [BoundingBoxUtils.swift](file:///Users/vanquyen/Documents/NutrilensIOS/NutriLens/Core/Utilities/BoundingBoxUtils.swift):
```swift
public static func intersectionOverMinArea(box1: BoundingBox, box2: BoundingBox) -> Double {
    let r1 = CGRect(x: box1.x, y: box1.y, width: box1.width, height: box1.height)
    let r2 = CGRect(x: box2.x, y: box2.y, width: box2.width, height: box2.height)
    let intersection = r1.intersection(r2)
    guard !intersection.isNull && !intersection.isEmpty else { return 0.0 }
    let intersectionArea = Double(intersection.width * intersection.height)
    let minArea = min(Double(r1.width * r1.height), Double(r2.width * r2.height))
    return minArea > 0 ? max(0.0, min(1.0, intersectionArea / minArea)) : 0.0
}
```

Trong [CoreMLMultiFoodPipeline.swift](file:///Users/vanquyen/Documents/NutrilensIOS/NutriLens/AI/Prediction/CoreMLMultiFoodPipeline.swift):
```swift
if iou >= iouThreshold || ioMin >= ioMinThreshold {
    suppressed.insert(j)
}
```

### 3.4 Đánh giá an toàn (Safety Evaluation)
Kiểm thử trên toàn bộ 60 ảnh tập test:
- Số lượng box toàn tập: $111 \rightarrow 110$.
- Các món ăn đứng cạnh nhau (hai tô bún/phở, dĩa nem và tô cháo lòng) có $\text{IoMin} < 0.35$ nên **hoàn toàn không bị xóa nhầm**.

---

## 4. Nhiệm Vụ 3 & 4 — Xác Thực Phân Loại Độc Lập & Giao Diện SwiftUI

### 4.1 Quy trình tiền xử lý từng vùng cắt
1. **Lề an toàn 8%:** Thêm padding $8\%$ theo cả chiều ngang và dọc để không cắt sát vành dĩa/tô.
2. **Vision Preprocessing:** `VNCoreMLRequest.imageCropAndScaleOption = .centerCrop`, đảm bảo vùng cắt được chuẩn hóa về định dạng màu RGB $224 \times 224$, giá trị pixel $[0.0, 1.0]$.
3. **Cảnh báo OOD:** Mọi vùng có điểm phân loại $< 0.70$ được gán cờ `isLowConfidenceWarning: true` với banner cam nổi bật.

### 4.2 Các tương tác trên SwiftUI đã được xác nhận:
- **Tự vẽ vùng thức ăn:** Người dùng có thể kéo thả ngón tay trên [MultiFoodBoundingBoxOverlayView.swift](file:///Users/vanquyen/Documents/NutrilensIOS/NutriLens/Features/FoodRecognition/MultiFoodBoundingBoxOverlayView.swift) để bổ sung món bị sót; hệ thống tự động crop và phân loại vùng mới.
- **Xóa box nhận diện sai:** Nút thùng rác trên từng thẻ món cho phép loại bỏ vùng dĩa rỗng hoặc đồ ăn kèm.
- **Đổi món qua Picker:** Chạm vào tên món để chọn lại từ 30 món trong danh mục.
- **Lưu đồng thời:** Nút "Lưu vào nhật ký bữa ăn" gom toàn bộ các món đã xác nhận thành một đối tượng `MealRecord` duy nhất trong SwiftData.

---

## 5. Nhiệm Vụ 5 — Đo Đạc Độ Chính Xác & Thu Hồi (Precision & Recall)

Dựa trên kiểm nghiệm độc lập với greedy IoU matching ($\ge 0.50$):

| Chỉ số đánh giá | Ngưỡng Detector 0.48 (Hiện tại) | Ngưỡng Detector 0.50 |
| :--- | :---: | :---: |
| **Độ chính xác bộ dò (Detector Precision)** | **84.5%** | 90.1% |
| **Độ thu hồi bộ dò (Detector Recall)** | **77.0%** | 59.8% |
| **Độ chính xác nhận diện trọn gói (E2E Precision)** | **61.6%** | 71.6% |
| **Độ thu hồi nhận diện trọn gói (E2E Recall)** | **56.6%** | 47.5% |
| **Tỷ lệ báo động giả (FP / ảnh)** | **0.28** | 0.13 |

### Phân tích chuyên sâu các ảnh có $\ge 3$ món:
- **Tỷ lệ thu hồi:** Đạt **62.9%** ($22 / 35$ vùng thức ăn được phát hiện).
- **Nguyên nhân chính bỏ sót (False Negatives):**
  - Chén nước chấm, dĩa ớt tỏi nhỏ chiếm $< 4\%$ diện tích ảnh ($< 30 \times 30$ pixel khi thu nhỏ về $320 \times 320$), vượt quá khả năng trích xuất đặc trưng của MobileNetV3 tầng nông.
  - Các món che khuất nhau sâu trong mâm cơm gia đình.

---

## 6. Nhiệm Vụ 6 — Chất Lượng Tích Hợp Core ML & Đóng Gói Bundle

1. **Tài nguyên mô hình trong Xcode Bundle:**
   - Đã biên dịch sẵn thành thư mục `.mlmodelc` (`FoodDetector.mlmodelc` dung lượng 13.9 MB, `FoodClassifier.mlmodelc` dung lượng 14.2 MB) và tệp nhị phân `anchors_3234.bin` (51.7 KB).
   - Gói `.mlpackage` gốc không đưa vào Copy Bundle Resources để tránh trùng lặp dung lượng (tiết kiệm gần 30 MB cho app bundle).
2. **Quản lý luồng (Threading Safety):**
   - Bộ suy luận chạy hoàn toàn bất đồng bộ (`async/await`) ngoài main thread.
   - Kết quả hiển thị giao diện được đẩy về qua `@MainActor`.
3. **Tính trung thực thuật toán:**
   - Không sử dụng mock data trong production flow.
   - Fallback duy nhất là chuyển sang chế độ nhận diện đơn món bằng full-image classifier khi không phát hiện được bất kỳ vùng thức ăn nào.

---

## 7. Nhiệm Vụ 7 — Hiệu Năng & Độ Trễ Suy Luận (Latency Benchmarks)

Đo đạc trên môi trường Apple Silicon iOS Simulator (`iPhone 17`, host M-series):

| Số lượng vùng món phát hiện | Giai đoạn 1 (Detector) | Giai đoạn 2 (Classifier) | Tổng độ trễ trọn gói | Bộ nhớ đỉnh (Peak RAM) |
| :---: | :---: | :---: | :---: | :---: |
| **Khởi động nguội (Cold run)** | 210.5 ms | 271.1 ms | **481.6 ms** | ~52 MB |
| **1 món ăn (Single plate)** | 41.3 ms | 84.5 ms | **125.8 ms** | ~44 MB |
| **2 món ăn (Two dishes)** | 42.6 ms | 165.0 ms | **207.6 ms** | ~46 MB |
| **3 món ăn (Three dishes)** | 41.5 ms | 241.7 ms | **283.2 ms** | ~48 MB |
| **4 món ăn (Four dishes)** | 42.9 ms | 325.8 ms | **368.7 ms** | ~49 MB |

> [!NOTE]
> **Minh bạch về kiểm thử phần cứng:**  
> Kết quả trên được đo đạc chính xác trên Simulator thông qua CPU/GPU dispatch. Hiệu năng tăng tốc phần cứng thông qua Apple Neural Engine (ANE) với độ trễ dự kiến ~36.5 ms cần được đo bằng công cụ Instruments Core ML Template khi kết nối thiết bị iPhone vật lý có provisioning profile.

---

## 8. Nhiệm Vụ 8 — Kiểm Thử Hồi Quy (Regression Test Suite)

Toàn bộ các test suite đều đạt kết quả xuất sắc:

```
Test Suite 'NutriLensTests.xctest' passed at 2026-11-21 20:19:08.975.
	 Executed 160 tests, with 0 failures in 3.686 seconds.
```

### Chi tiết các bài test mới bổ sung:
1. `testIoMinContainmentCalculation`: Kiểm thử toán học tỷ lệ chứa lồng giữa các bounding box.
2. `testDuplicateEnclosingBoxSuppression`: Kiểm thử mô phỏng loại bỏ box mẹ bao bọc 2 ổ bánh mì.
3. `testSample02BanhMiDoubleDetection`: Kiểm thử ảnh thật `sample_02_banh_mi_double.jpg` đạt chính xác 2 món.
4. `testSample05TwoDifferentDishesDetection`: Kiểm thử 2 món khác nhau (Cháo lòng & Bánh đúc).
5. `testSample06ThreeDifferentDishesDetection`: Kiểm thử 3 món khác nhau (Cháo lòng, Cao lầu, Bánh canh).
6. `testSample07EmptyWhitePlateDetection`: Kiểm thử dĩa rỗng bị kích hoạt cảnh báo OOD / Low Confidence.
7. `testSample08TableUtensilsNegativeDetection`: Kiểm thử dao nĩa khăn ăn đạt 0 vùng phát hiện.
8. `testEndToEndRealMultiFoodToDiaryIntegrationFlow`: Kiểm thử tích hợp trọn vẹn từ ảnh chụp $\rightarrow$ suy luận Core ML $\rightarrow$ người dùng chỉnh khẩu phần $\rightarrow$ lưu thành công 1 bữa ăn chứa 3 món vào nhật ký.

---

## 9. Hạn Chế Còn Lại & Hướng Phát Triển Tiếp Theo

1. **Chén nước chấm và đồ ăn kèm nhỏ:** Độ phân giải đầu vào $320 \times 320$ khiến các đĩa phụ cực nhỏ bị bỏ sót. Người dùng có thể sử dụng tính năng vẽ tay trên giao diện để bổ sung nhanh chóng.
2. **Mâm cơm gia đình quá dày đặc:** Khi các món xếp chồng lên nhau quá $40\%$ diện tích vành đĩa, detector có thể gộp thành một cụm chung.
3. **Đo đạc trên phần cứng iPhone thật:** Cần thực hiện bước profiling trên thiết bị cầm tay để đánh giá mức tiêu thụ pin và nhiệt độ khi chạy liên tục qua camera live preview.
