import os, json, csv
import docx
from docx.shared import Inches, Pt, RGBColor
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.enum.table import WD_TABLE_ALIGNMENT
from docx.oxml import OxmlElement, parse_xml
from docx.oxml.ns import qn, nsdecls

DS = "/Users/vanquyen/Documents/dataset"
IOS = "/Users/vanquyen/Documents/NutrilensIOS"
EV = f"{IOS}/reports/NutriLens_Academic_Final/Evidence"
OUT_DOC = f"{IOS}/reports/NutriLens_Academic_Final/NutriLens_Academic_Report_v2.docx"

doc = docx.Document()

# Page setup matching BC_DACN1 (2 (1).docx: A4, 3cm left, 2cm top/bottom/right
sec = doc.sections[0]
sec.page_width = Inches(8.27)
sec.page_height = Inches(11.69)
sec.top_margin = Inches(0.79)
sec.bottom_margin = Inches(0.79)
sec.left_margin = Inches(1.18)
sec.right_margin = Inches(0.79)

# Configure styles
normal = doc.styles["Normal"]
normal.font.name = "Times New Roman"
normal.font.size = Pt(13)
normal.paragraph_format.line_spacing = 1.3
normal.paragraph_format.space_after = Pt(6)

for hname, size, color in [
    ("Heading 1", 16, RGBColor(0x1B, 0x5E, 0x20)),
    ("Heading 2", 14, RGBColor(0x1B, 0x3A, 0x24)),
    ("Heading 3", 13, RGBColor(0x2E, 0x5A, 0x36)),
]:
    st = doc.styles[hname]
    st.font.name = "Times New Roman"
    st.font.size = Pt(size)
    st.font.bold = True
    st.font.color.rgb = color
    st.paragraph_format.space_before = Pt(12)
    st.paragraph_format.space_after = Pt(6)
    st.paragraph_format.keep_with_next = True

# Add footer page numbers
footer = sec.footer
fp = footer.paragraphs[0]
fp.alignment = WD_ALIGN_PARAGRAPH.CENTER
r1 = fp.add_run("Trang ")
r1.font.name = "Times New Roman"; r1.font.size = Pt(10)
fld = parse_xml(r'<w:fldSimple %s w:instr="PAGE"/>' % nsdecls("w"))
fp._p.append(fld)

def add_field_paragraph(instr_text, placeholder_text):
    p = doc.add_paragraph()
    r_begin = parse_xml(r'<w:r %s><w:fldChar w:fldCharType="begin"/></w:r>' % nsdecls("w"))
    r_instr = parse_xml(r'<w:r %s><w:instrText xml:space="preserve"> %s </w:instrText></w:r>' % (nsdecls("w"), instr_text))
    r_sep = parse_xml(r'<w:r %s><w:fldChar w:fldCharType="separate"/></w:r>' % nsdecls("w"))
    r_txt = parse_xml(r'<w:r %s><w:t>%s</w:t></w:r>' % (nsdecls("w"), placeholder_text))
    r_end = parse_xml(r'<w:r %s><w:fldChar w:fldCharType="end"/></w:r>' % nsdecls("w"))
    for el in (r_begin, r_instr, r_sep, r_txt, r_end):
        p._p.append(el)
    return p

fig_counter = {}
tbl_counter = {}

def add_chapter(num, title):
    doc.add_page_break()
    p = doc.add_heading(f"CHƯƠNG {num}: {title}", level=1)
    p.alignment = WD_ALIGN_PARAGRAPH.LEFT
    return p

def add_h2(title):
    return doc.add_heading(title, level=2)

def add_h3(title):
    return doc.add_heading(title, level=3)

def add_body(text, bold_prefix=None):
    p = doc.add_paragraph()
    p.alignment = WD_ALIGN_PARAGRAPH.JUSTIFY
    if bold_prefix:
        rb = p.add_run(bold_prefix)
        rb.bold = True
        rb.font.name = "Times New Roman"; rb.font.size = Pt(13)
    r = p.add_run(text)
    r.font.name = "Times New Roman"; r.font.size = Pt(13)
    return p

def add_bullet(text, bold_prefix=None):
    p = doc.add_paragraph(style="List Bullet")
    p.alignment = WD_ALIGN_PARAGRAPH.JUSTIFY
    if bold_prefix:
        rb = p.add_run(bold_prefix)
        rb.bold = True
        rb.font.name = "Times New Roman"; rb.font.size = Pt(13)
    r = p.add_run(text)
    r.font.name = "Times New Roman"; r.font.size = Pt(13)
    return p

def add_figure(chap, img_path, caption_text, width_in=5.5):
    if not os.path.exists(img_path):
        print("MISSING_FIG:", img_path)
        return
    fig_counter[chap] = fig_counter.get(chap, 0) + 1
    num = fig_counter[chap]
    p_img = doc.add_paragraph()
    p_img.alignment = WD_ALIGN_PARAGRAPH.CENTER
    p_img.paragraph_format.keep_with_next = True
    p_img.add_run().add_picture(img_path, width=Inches(width_in))

    p_cap = doc.add_paragraph()
    p_cap.alignment = WD_ALIGN_PARAGRAPH.CENTER
    # Use Word SEQ Hình for automatic List of Figures support
    r_lbl = p_cap.add_run(f"Hình {chap}.")
    r_lbl.italic = True; r_lbl.bold = True; r_lbl.font.size = Pt(11); r_lbl.font.name = "Times New Roman"
    seq = parse_xml(r'<w:fldSimple %s w:instr="SEQ Hình_%d \* ARABIC"><w:r><w:t>%d</w:t></w:r></w:fldSimple>' % (nsdecls("w"), chap, num))
    p_cap._p.append(seq)
    r_txt = p_cap.add_run(f". {caption_text}")
    r_txt.italic = True; r_txt.font.size = Pt(11); r_txt.font.name = "Times New Roman"
    return f"Hình {chap}.{num}. {caption_text}"

def add_table_caption(chap, title):
    tbl_counter[chap] = tbl_counter.get(chap, 0) + 1
    num = tbl_counter[chap]
    p = doc.add_paragraph()
    p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    p.paragraph_format.keep_with_next = True
    r = p.add_run(f"Bảng {chap}.{num}. {title}")
    r.bold = True; r.font.size = Pt(11.5); r.font.name = "Times New Roman"
    return f"Bảng {chap}.{num}. {title}"

def add_styled_table(headers, rows, col_widths=None, font_pt=10.5):
    t = doc.add_table(rows=1 + len(rows), cols=len(headers))
    t.alignment = WD_TABLE_ALIGNMENT.CENTER
    t.style = "Table Grid"
    for j, h in enumerate(headers):
        cell = t.rows[0].cells[j]
        shading = parse_xml(f'<w:shd {nsdecls("w")} w:fill="1B5E20"/>')
        cell._tc.get_or_add_tcPr().append(shading)
        p = cell.paragraphs[0]
        p.alignment = WD_ALIGN_PARAGRAPH.CENTER
        r = p.add_run(h)
        r.bold = True; r.font.color.rgb = RGBColor(0xFF, 0xFF, 0xFF)
        r.font.size = Pt(font_pt); r.font.name = "Times New Roman"
    for i, row in enumerate(rows):
        for j, val in enumerate(row):
            cell = t.rows[i + 1].cells[j]
            if i % 2 == 1:
                shading = parse_xml(f'<w:shd {nsdecls("w")} w:fill="F1F8E9"/>')
                cell._tc.get_or_add_tcPr().append(shading)
            p = cell.paragraphs[0]
            r = p.add_run(str(val))
            r.font.size = Pt(font_pt); r.font.name = "Times New Roman"
    if col_widths:
        for row in t.rows:
            for j, w in enumerate(col_widths):
                row.cells[j].width = Inches(w)
    doc.add_paragraph()
    return t

all_figures_registry = []
all_tables_registry = []

def reg_fig(chap, img, cap, w=5.5):
    full = add_figure(chap, img, cap, w)
    if full:
        all_figures_registry.append(full)

def reg_tbl(chap, title, headers, rows, widths=None, font_pt=10.0):
    full = add_table_caption(chap, title)
    all_tables_registry.append(full)
    add_styled_table(headers, rows, widths, font_pt)

# ==============================================================================
# COVER PAGE (with editable placeholders — never reusing Video-Translator names)
# ==============================================================================
for txt, sz, bold in [
    ("[TÊN TRƯỜNG ĐẠI HỌC]", 14, True),
    ("[TÊN KHOA / BỘ MÔN]", 15, True),
    ("", 12, False),
    ("[LOẠI ĐỒ ÁN / KHÓA LUẬN TỐT NGHIỆP]", 16, True),
    ("", 12, False),
    ("NUTRILENS – ỨNG DỤNG NHẬN DIỆN MÓN ĂN VIỆT NAM VÀ ƯỚC TÍNH DINH DƯỠNG BẰNG AI TRÊN THIẾT BỊ DI ĐỘNG IOS", 20, True),
]:
    p = doc.add_paragraph()
    p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    r = p.add_run(txt)
    r.font.name = "Times New Roman"; r.font.size = Pt(sz); r.bold = bold
    if sz == 20:
        r.font.color.rgb = RGBColor(0x1B, 0x5E, 0x20)

for _ in range(4):
    doc.add_paragraph()

for line in [
    "Giảng viên hướng dẫn: [Họ và tên Giảng viên hướng dẫn]",
    "Sinh viên thực hiện: [Họ và tên Sinh viên] – [Mã số sinh viên]",
    "Lớp / Khóa: [Tên lớp / Khóa học]",
    "",
    "Đà Nẵng, Tháng 11 năm 2026"
]:
    p = doc.add_paragraph()
    p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    r = p.add_run(line)
    r.font.name = "Times New Roman"; r.font.size = Pt(13)
    if "Đà Nẵng" in line:
        r.bold = True

# ==============================================================================
# FRONT MATTER: LỜI CẢM ƠN, TÓM TẮT, QUY ƯỚC XÁC MINH, TOC, LOF, LOT
# ==============================================================================
doc.add_page_break()
doc.add_heading("LỜI CẢM ƠN", level=1)
add_body("Nhóm/tác giả xin gửi lời cảm ơn chân thành đến Quý Thầy/Cô [Tên Khoa / Trường] đã tận tình giảng dạy và định hướng phương pháp nghiên cứu khoa học, giúp hoàn thành đề tài NutriLens. Xin cảm ơn cộng đồng mã nguồn mở (PyTorch, Apple Core ML, SwiftUI, Supabase) và các tác giả bộ dữ liệu 30VNFoods, StreetFood-HF đã cung cấp nền tảng thực nghiệm quý báu.")

doc.add_heading("TÓM TẮT ĐỀ TÀI", level=1)
add_body("NutriLens là ứng dụng iOS bản địa (Native SwiftUI) kết hợp mô hình thị giác máy tính chạy trực tiếp trên thiết bị (On-Device Core ML) để nhận diện đồng thời nhiều món ăn Việt Nam, hỗ trợ ước tính năng lượng/đa lượng và đồng bộ nhật ký bữa ăn theo kiến trúc Offline-First với Supabase. Hệ thống sử dụng kiến trúc AI hai giai đoạn gồm SSDLite320-MobileNetV3 (phát hiện vùng món ăn phi lớp, Precision 90,12%, Recall 59,84%, F1 71,92% ở ngưỡng 0,50; F1 80,30% ở ngưỡng cân bằng 0,48) và EfficientNet-B0 (phân loại 30 món ăn Việt Nam, Validation Accuracy 83,48%, Macro-F1 83,31% trên 1.495 ảnh nội bộ; 91,57% trên 3.012 ảnh benchmark ngoài). Ứng dụng iOS tuân thủ Clean Architecture + MVVM, lưu trữ cục bộ SwiftData, bảo mật phiên bằng Apple Keychain và đồng bộ hai chiều với PostgreSQL/RLS trên Supabase (project gfkvbfqsaagnudpaygor).")

doc.add_heading("QUY ƯỚC XÁC MINH THÔNG TIN", level=1)
add_body("Nhằm đảm bảo tính trung thực học thuật tuyệt đối, mọi số liệu và nhận định trong báo cáo được phân loại rõ theo 4 mức xác minh:")
add_bullet("Xác minh trực tiếp từ mã nguồn, file cấu hình, manifest hoặc CSDL thực tế trong /Users/vanquyen/Documents/dataset và /Users/vanquyen/Documents/NutrilensIOS.", "Mức 1 (Verified Source): ")
add_bullet("Trích xuất từ log huấn luyện, báo cáo đánh giá JSON/CSV gốc hoặc log chạy kiểm thử tự động xcodebuild / Supabase API.", "Mức 2 (Verified Log): ")
add_bullet("Số liệu tổng hợp từ các pha đánh giá trước đã được đối chiếu lại tính nhất quán; các điểm chưa tái lập độc lập được nêu rõ bối cảnh.", "Mức 3 (Cross-Checked): ")
add_bullet("Hạng mục chưa thể đo trên phần cứng thực tế (như ANE FPS / nhiệt độ trên iPhone vật lý) được ghi nhận minh bạch là giới hạn hiện tại.", "Mức 4 (Gap / Limitation): ")

doc.add_page_break()
doc.add_heading("MỤC LỤC", level=1)
add_field_paragraph(r'TOC \o "1-3" \h \z \u', "[Cập nhật mục lục tự động trong Microsoft Word]")

doc.add_page_break()
doc.add_heading("DANH MỤC HÌNH ẢNH", level=1)
p_lof_note = add_body("Danh mục dưới đây liệt kê toàn bộ hình ảnh, biểu đồ và sơ đồ thực tế được nhúng tuần tự trong báo cáo (tạo từ nguồn dữ liệu và ảnh chụp Simulator xác thực).")
p_lof_placeholder = doc.add_paragraph("[[LOF_PLACEHOLDER]]")

doc.add_heading("DANH MỤC BẢNG BIỂU", level=1)
p_lot_placeholder = doc.add_paragraph("[[LOT_PLACEHOLDER]]")

# ==============================================================================
# CHƯƠNG 1
# ==============================================================================
add_chapter(1, "TỔNG QUAN VỀ ĐỀ TÀI VÀ CÔNG NGHỆ ÁP DỤNG")

add_h2("1.1. Giới thiệu NutriLens")
add_body("Việc theo dõi khẩu phần dinh dưỡng hàng ngày đóng vai trò thiết yếu trong quản lý cân nặng, phòng ngừa bệnh chuyển hóa và duy trì lối sống lành mạnh. Tuy nhiên, người dùng tại Việt Nam gặp nhiều rào cản khi sử dụng các ứng dụng đếm calo quốc tế do thiếu dữ liệu món ăn bản địa, sự phức tạp của mâm cơm nhiều món dùng chung và thao tác nhập liệu thủ công tốn thời gian.")
add_body("NutriLens được phát triển như một giải pháp toàn diện trên nền tảng iOS, kết hợp trí tuệ nhân tạo thị giác máy tính chạy trực tiếp trên thiết bị (On-Device AI) với hệ thống quản lý nhật ký bữa ăn và đồng bộ đám mây. Ứng dụng cho phép người dùng chụp ảnh bữa ăn có một hoặc nhiều món, tự động khoanh vùng từng món, phân loại vào 30 nhóm món ăn Việt Nam phổ biến, cho phép chỉnh sửa khẩu phần linh hoạt theo gram và lưu trữ an toàn ngay cả khi ngoại tuyến.")
reg_fig(1, f"{EV}/Chapter_01_Overview/Fig1_01_NutriLens_App_Overview.png", "Giao diện tổng quan ứng dụng NutriLens trên iPhone 17 Simulator.", 2.6)

add_h2("1.2. Vấn đề thực tiễn và động lực nghiên cứu")
add_body("Bài toán nhận diện món ăn Việt Nam đặt ra bốn thách thức kỹ thuật đặc thù: (1) Độ tương đồng thị giác cao giữa các món nước như Phở, Bún bò Huế, Hủ tiếu và Bún riêu; (2) Bối cảnh bữa ăn nhiều món (multi-dish) trên bàn ăn gia đình hoặc quán ăn, khiến mô hình phân loại đơn nhãn truyền thống thất bại khi nhận đầu vào là toàn cảnh; (3) Biến thiên lớn về ánh sáng, góc chụp và cách bày trí vùng miền; (4) Giới hạn tài nguyên tính toán và yêu cầu bảo mật riêng tư ảnh bữa ăn trên thiết bị di động.")

add_h2("1.3. Công trình liên quan và khoảng trống nghiên cứu")
add_body("Trong lĩnh vực nhận diện thực phẩm, Bossard và cộng sự [1] đã giới thiệu bộ dữ liệu Food-101 với 101.000 ảnh món ăn phương Tây sử dụng Random Forest và CNN, trong khi Matsuda và Yanai [2] phát triển bài toán phát hiện nhiều món ăn trên bộ UEC-FOOD. Về mặt kiến trúc mạng nơ-ron gọn nhẹ cho thiết bị di động, Tan và Le [3] đề xuất EfficientNet-B0 với cơ chế compound scaling đạt hiệu quả cao giữa độ chính xác và FLOPs; Howard và cộng sự [4] cùng Sandler và cộng sự [5] phát triển MobileNetV3 và SSDLite cho phát hiện đối tượng độ trễ thấp.")
add_body("Tuy nhiên, phần lớn các hệ thống học thuật hiện có tập trung vào món ăn phương Tây hoặc Đông Á (Nhật, Trung) hoặc chỉ giải quyết phân loại đơn món trên máy chủ đám mây. Khoảng trống thực tiễn đối với thị trường Việt Nam là một pipeline hai giai đoạn gọn nhẹ chạy hoàn toàn on-device trên iOS, có cơ chế phát hiện ngoài phân phối (OOD) và tích hợp chặt chẽ quy trình hiệu chỉnh của người dùng trước khi tính dinh dưỡng.")

reg_tbl(1, "So sánh tổng quan các hướng tiếp cận và công trình liên quan",
    ["Nghiên cứu / Hệ thống", "Bài toán giải quyết", "Kiến trúc / Dữ liệu", "Hạn chế đối với ngữ cảnh Việt Nam"],
    [
        ["Bossard et al. (2014) [1]", "Phân loại đơn món (101 lớp)", "Food-101, CNN / RF", "Không hỗ trợ món Việt và cảnh nhiều món"],
        ["Matsuda & Yanai (2012) [2]", "Phát hiện nhiều món", "UEC-FOOD, Region Proposal", "Tập dữ liệu món Nhật, chưa tối ưu Core ML"],
        ["EfficientNet-B0 (2019) [3]", "Phân loại ảnh gọn nhẹ", "Compound Scaling (ImageNet)", "Cần fine-tune và bổ sung bước tách vùng món"],
        ["SSDLite-MobileNetV3 [4][5]", "Phát hiện đối tượng di động", "320×320 Feature Pyramid", "Cần tinh chỉnh ngưỡng với món ăn Việt gần nhau"],
        ["NutriLens (Đề tài)", "Nhận diện đa món + Nhật ký iOS", "Two-Stage Core ML + SwiftData + Supabase", "Giới hạn 30 lớp món Việt, khẩu phần cần người dùng xác nhận"]
    ],
    widths=[1.4, 1.3, 1.5, 2.1]
)

add_h2("1.4. Công nghệ và framework áp dụng")
add_bullet("Ngôn ngữ Swift 6 / SwiftUI xây dựng giao diện thích ứng, hỗ trợ Dark Mode, Dynamic Type và Swift Charts.", "Frontend iOS: ")
add_bullet("Apple Core ML (.mlpackage / .mlmodelc) kết hợp Vision/Core Image chạy suy luận SSDLite320 và EfficientNet-B0 hoàn toàn ngoại tuyến.", "AI On-Device: ")
add_bullet("SwiftData cho lưu trữ quan hệ cục bộ và Apple Keychain lưu trữ phiên xác thực mã hóa phần cứng.", "Lưu trữ & Bảo mật: ")
add_bullet("Supabase (PostgreSQL 17, Row Level Security, GoTrue Auth, Private Storage bucket food-images) tích hợp qua supabase-swift SDK 2.55.8.", "Backend Cloud: ")

add_h2("1.5. Ưu điểm và hạn chế")
add_body("Ưu điểm nổi bật của hệ thống là tính riêng tư (ảnh không cần tải lên cloud để nhận diện), khả năng hoạt động ngoại tuyến liên tục (Offline-First) và cơ chế người dùng kiểm soát nhãn/khẩu phần trước khi lưu. Hạn chế chính là độ phủ hiện tại dừng ở 30 lớp món Việt phổ biến, recall phát hiện giảm ở các đĩa phụ nhỏ trong cảnh ≥ 3 món, và ước tính dinh dưỡng dựa trên khẩu phần tham chiếu chứ chưa đo trực tiếp thể tích 3D từ ảnh 2D.")

add_h2("1.6. Kết luận chương")
add_body("Chương 1 đã trình bày bối cảnh thực tiễn, tổng quan nghiên cứu và lý do lựa chọn kiến trúc hai giai đoạn on-device kết hợp hệ sinh thái SwiftUI–SwiftData–Supabase. Chương 2 sẽ đi sâu vào phân tích yêu cầu và thiết kế hệ thống chi tiết.")

# ==============================================================================
# CHƯƠNG 2
# ==============================================================================
add_chapter(2, "PHÂN TÍCH VÀ THIẾT KẾ HỆ THỐNG")

add_h2("2.1. Phân tích yêu cầu chức năng và phi chức năng")
add_body("Hệ thống NutriLens phục vụ hai nhóm tác nhân chính: Người dùng Khách (Guest — sử dụng ngoại tuyến hoàn toàn qua SwiftData) và Người dùng đã xác thực (Authenticated User — đồng bộ đa thiết bị qua Supabase). Yêu cầu phi chức năng tập trung vào độ trễ suy luận AI mượt mà, bảo mật dữ liệu đa người dùng bằng RLS, khả năng chịu lỗi mạng và khả năng mở rộng theo Clean Architecture.")

add_h2("2.2. Phân tích Use Case")
add_body("Các biểu đồ Use Case dưới đây tuân thủ chuẩn UML: chỉ mô hình hóa người dùng và hệ thống bên ngoài (Supabase Cloud, Apple Keychain) qua ranh giới hệ thống, không coi thư viện nội bộ như SwiftData hay Core ML là tác nhân con người.")

reg_fig(2, f"{EV}/Chapter_02_System_Design/Fig2_01_Overall_UseCase.png", "Biểu đồ Use Case tổng quát hệ thống NutriLens.", 5.5)
reg_fig(2, f"{EV}/Chapter_02_System_Design/Fig2_02_Authentication_UseCase.png", "Biểu đồ Use Case phân hệ Xác thực và Quản lý phiên.", 5.3)
reg_fig(2, f"{EV}/Chapter_02_System_Design/Fig2_03_MultiFood_UseCase.png", "Biểu đồ Use Case phân hệ Nhận diện Đa món AI.", 5.3)
reg_fig(2, f"{EV}/Chapter_02_System_Design/Fig2_04_MealDiary_UseCase.png", "Biểu đồ Use Case phân hệ Nhật ký Bữa ăn.", 5.3)
reg_fig(2, f"{EV}/Chapter_02_System_Design/Fig2_05_CloudSync_UseCase.png", "Biểu đồ Use Case phân hệ Đồng bộ Đám mây Offline-First.", 5.3)

reg_tbl(2, "Đặc tả các Use Case trọng tâm của hệ thống NutriLens",
    ["Mã UC", "Tên Use Case", "Tác nhân", "Tiền điều kiện", "Luồng chính & Hậu điều kiện", "Luồng ngoại lệ"],
    [
        ["UC-01", "Đăng nhập / Đăng ký Supabase", "Khách / Người dùng", "Có kết nối mạng & cấu hình Info.plist hợp lệ", "Nhập email/mật khẩu → GoTrue cấp JWT → lưu Keychain → tải profile. Hậu điều kiện: Đã xác thực.", "Sai mật khẩu / mất mạng → hiển thị lỗi tiếng Việt, giữ nguyên Chế độ Khách."],
        ["UC-02", "Nhận diện đa món AI", "Người dùng", "Đã cấp quyền Camera/Thư viện hoặc chọn ảnh mẫu", "Stage 1 phát hiện vùng → NMS → Crop → Stage 2 phân loại 30 lớp → tra VNDB → hiển thị Box + Top-K.", "Không có box đạt ngưỡng → fallback toàn ảnh; Confidence thấp → cảnh báo OOD."],
        ["UC-03", "Chỉnh sửa & Lưu bữa ăn", "Người dùng", "Có ít nhất 1 món trong danh sách duyệt", "Đổi nhãn từ Top-K, kéo slider gram, thêm/xóa món → nhấn Lưu → ghi MealRecord vào SwiftData.", "Danh sách rỗng → vô hiệu hóa nút Lưu."],
        ["UC-04", "Quản lý Nhật ký & Mục tiêu", "Người dùng", "Đã khởi tạo SwiftDataStack", "Xem bữa ăn theo ngày, thêm/sửa/xóa món, cập nhật mục tiêu calo/macro.", "Lỗi I/O SwiftData → báo AppError.dataPersistenceFailed."],
        ["UC-05", "Đồng bộ Offline-First", "Người dùng đã xác thực", "Đã đăng nhập & có hàng đợi SyncMutationQueue", "Offline ghi vào hàng đợi theo userId → Online NWPathMonitor kích hoạt SyncEngine đẩy lên Supabase và kéo thay đổi mới.", "Mất mạng / lỗi 5xx → retry giới hạn, giữ nguyên mutation trong hàng đợi."]
    ],
    widths=[0.65, 1.15, 0.85, 1.1, 1.45, 1.1], font_pt=9.5
)

add_h2("2.3. Thiết kế kiến trúc hệ thống")
add_body("Ứng dụng được tổ chức theo mô hình Clean Architecture kết hợp MVVM: (1) Tầng Presentation (SwiftUI Views + @MainActor ViewModels) chỉ xử lý hiển thị và điều phối hành động; (2) Tầng Domain chứa Entities thuần Swift, UseCases và Repository Protocols không phụ thuộc SwiftUI/SwiftData/Core ML; (3) Tầng Data & AI triển khai các Repository, CoreMLMultiFoodPipeline, SyncEngine và SupabaseClientProvider thông qua Dependency Injection trong AppEnvironment.")
reg_fig(2, f"{EV}/Chapter_02_System_Design/Fig2_08_Clean_Architecture_MVVM.png", "Sơ đồ kiến trúc Clean Architecture + MVVM của NutriLens.", 5.6)

add_h2("2.4. Luồng nhận diện nhiều món và Biểu đồ hành vi")
add_body("Luồng xử lý nhận diện đa món tách biệt rõ ràng giai đoạn định vị vùng thức ăn (SSDLite320-MobileNetV3) và giai đoạn phân loại món ăn (EfficientNet-B0), kết hợp cơ chế tương tác người dùng trước khi ghi nhận dinh dưỡng.")
reg_fig(2, f"{EV}/Chapter_02_System_Design/Fig2_06_Recognition_Activity.png", "Biểu đồ Hoạt động (Activity Diagram) luồng nhận diện đa món.", 5.3)
reg_fig(2, f"{EV}/Chapter_02_System_Design/Fig2_07_Recognition_Sequence.png", "Biểu đồ Tuần tự (Sequence Diagram) tương tác giữa UI, UseCase, Core ML và SwiftData.", 5.6)

add_h2("2.5. Thiết kế cơ sở dữ liệu và đồng bộ Offline-First")
add_body("Cơ sở dữ liệu PostgreSQL trên Supabase gồm 16 bảng được định nghĩa trong bộ migration 202611300001–202611300004: nhóm danh tính (profiles, user_preferences), danh mục hệ thống (food_catalog, food_nutrition với 35 món chuẩn), nhóm nhật ký người dùng (meals, meal_items, hydration_logs, custom_foods, recipes, recipe_ingredients, meal_plans, meal_plan_items, packaged_food_scans) và nhóm đồng bộ. Mọi bảng dữ liệu người dùng đều bật Row Level Security (RLS) theo auth.uid() = user_id và sử dụng cơ chế xóa mềm (deleted_at) để lan truyền tombstone đa thiết bị.")
reg_fig(2, f"{EV}/Chapter_02_System_Design/Fig2_10_Supabase_ERD.png", "Sơ đồ Thực thể Liên kết (ERD) 16 bảng PostgreSQL trên Supabase.", 5.7)
reg_fig(2, f"{EV}/Chapter_02_System_Design/Fig2_11_Offline_First_Sync.png", "Kiến trúc đồng bộ Offline-First (SwiftData + SyncMutationQueue + SyncEngine).", 5.6)

add_h2("2.6. Thiết kế giao diện người dùng (UI/UX)")
add_body("Giao diện theo phong cách Fresh & Healthy với màu xanh lá nhấn, phông chữ hệ thống SF hỗ trợ Dynamic Type, thanh điều hướng nổi 5 mục (Trang chủ, Nhật ký, Quét, Thống kê, Cá nhân) và đầy đủ trạng thái loading, empty, error và permission-denied.")

add_h2("2.7. Kết luận chương")
add_body("Chương 2 đã hoàn thiện phân tích Use Case, kiến trúc phân tầng, luồng xử lý AI và thiết kế dữ liệu Offline-First. Chương 3 trình bày chi tiết dữ liệu, huấn luyện và đánh giá các mô hình AI.")

# ==============================================================================
# CHƯƠNG 3
# ==============================================================================
add_chapter(3, "XÂY DỰNG BỘ DỮ LIỆU VÀ HUẤN LUYỆN MÔ HÌNH AI")

add_h2("3.1. Quy trình phát triển hai mô hình AI")
add_body("Dự án huấn luyện AI tại /Users/vanquyen/Documents/dataset tách biệt hoàn toàn với mã nguồn iOS, tuân theo quy trình khép kín: (1) Kiểm toán nguồn, loại bỏ trùng lặp theo SHA-256 và perceptual hash; (2) Chia tập theo group_id chống rò rỉ dữ liệu; (3) Huấn luyện và tối ưu EfficientNet-B0 (30 lớp); (4) Xây dựng tập nhãn bounding box và huấn luyện SSDLite320-MobileNetV3 (phi lớp); (5) Kiểm chứng sai số số học và đóng gói Core ML (.mlpackage / .mlmodelc) bàn giao sang iOS.")

add_h2("3.2. Bộ dữ liệu phân loại món ăn Việt Nam")
add_body("Kiểm toán trực tiếp file data/manifests/experiment_split.csv ghi nhận tổng cộng 11.081 bản ghi ảnh từ 2 nguồn chính: 30vnfoods (7.555 ảnh) và streetfood_hf (3.526 ảnh). Bộ dữ liệu được phân chia chặt chẽ theo split_group_id thành: 6.051 ảnh train, 1.495 ảnh validation (thuộc 30 lớp chuẩn), 3.148 ảnh external_eval (đánh giá độc lập không rò rỉ, gồm 3.012 ảnh thuộc 11 lớp giao nhau và 136 ảnh thuộc 3 lớp OOD ngoài phạm vi: com 51, com_rang 45, bun_cha 40) và 387 ảnh quarantined đã loại bỏ do chất lượng hoặc trùng lặp.")
reg_fig(3, f"{EV}/Chapter_03_Dataset_And_AI/Fig3_01_Representative_Training_Samples.png", "Ảnh mẫu đại diện 6 món ăn Việt Nam từ tập huấn luyện gốc.", 5.4)
reg_fig(3, f"{EV}/Chapter_03_Dataset_And_AI/Fig3_02_Class_Distribution_30_Dishes.png", "Biểu đồ phân bố số lượng ảnh 30 lớp món ăn Việt Nam (Train / Validation).", 5.6)

# Load all 30 classes + classification_report.txt dynamically from source!
with open(f"{DS}/data/manifests/experiment_split.csv") as f:
    srows = list(csv.DictReader(f))
from collections import defaultdict, Counter
cs = defaultdict(Counter)
for r in srows:
    if r["experiment_split"] in ("train", "val"):
        cs[r["canonical_class"]][r["experiment_split"]] += 1

rep_metrics = {}
with open(f"{DS}/models/phase4/experiment_b/classification_report.txt") as f:
    for line in f:
        parts = line.strip().split()
        if len(parts) == 5 and parts[0] in cs:
            rep_metrics[parts[0]] = (parts[1], parts[2], parts[3], parts[4])

rows_30 = []
for idx, (cls, cnts) in enumerate(sorted(cs.items(), key=lambda x: -(x[1]["train"] + x[1]["val"])), 1):
    pr, rc, f1, sup = rep_metrics.get(cls, ("-", "-", "-", "-"))
    rows_30.append([idx, cls, cnts["train"], cnts["val"], cnts["train"]+cnts["val"], pr, rc, f1])

reg_tbl(3, "Thống kê đầy đủ 30 lớp món ăn Việt Nam (Tập Train/Val & Kết quả Experiment B)",
    ["STT", "Lớp chuẩn (Slug)", "Train", "Val", "Tổng", "Precision", "Recall", "F1-score"],
    rows_30,
    widths=[0.4, 1.5, 0.55, 0.5, 0.55, 0.8, 0.75, 0.75], font_pt=8.5
)

add_h2("3.3. Tiền xử lý và tăng cường dữ liệu")
add_body("Theo configs/preprocessing.yaml và src/data/transforms.py, ảnh đầu vào cho EfficientNet-B0 được đưa về kích thước 224×224 bằng phép nội suy Bicubic và chuẩn hóa theo phân phối ImageNet (mean = [0,485; 0,456; 0,406], std = [0,229; 0,224; 0,225]). Trong quá trình huấn luyện (Experiment B), dữ liệu được tăng cường bằng RandomResizedCrop (scale 0,8–1,0), HorizontalFlip (p=0,5), RandomAffine (±10°, dịch/tỉ lệ 5%) và ColorJitter (0,15) nhằm tăng khả năng chống chịu với góc nghiêng điện thoại và ánh sáng quán ăn; ở pha validation/inference, ảnh chỉ thực hiện resize và center-crop tất định.")
reg_fig(3, f"{EV}/Chapter_03_Dataset_And_AI/Fig3_03_Preprocessing_Augmentation.png", "Minh họa tiền xử lý tất định (224×224) và các phép tăng cường dữ liệu huấn luyện.", 5.6)

add_h2("3.4. Thiết kế và huấn luyện EfficientNet-B0")
add_body("Mô hình phân loại sử dụng backbone EfficientNet-B0 tiền huấn luyện trên ImageNet-1K (4,04 triệu tham số, dropout 0,2), điều chỉnh lớp fully-connected cuối ra 30 lớp món ăn Việt Nam. Theo configs/model.yaml, quá trình huấn luyện chạy 5 epochs với batch size 32, hàm mất mát CrossEntropyLoss (label_smoothing = 0,1), bộ tối ưu AdamW (lr = 5×10⁻⁴, weight_decay = 0,01) và lịch trình CosineAnnealingLR trên Apple Silicon MPS.")
add_body("Nhằm tìm cấu hình tối ưu trên cùng một file chia tập cố định (SHA-256: 78f94da9...), bốn thử nghiệm có kiểm soát (Phase 4 Experiments A–D) đã được thực hiện: Experiment A (Baseline chuẩn), Experiment B (Tăng cường biến đổi hình học & màu sắc đặc thù món ăn), Experiment C (Class-Weighted CrossEntropy giảm lệch lớp) và Experiment D (Discriminative LR cho backbone 1e-4 / head 5e-4).")

add_h2("3.5. Kết quả huấn luyện Classifier qua từng Epoch")
add_body("Bảng dưới đây tổng hợp đầy đủ log từng epoch trích xuất trực tiếp từ models/phase4/experiment_b/metrics.json (mô hình đạt kết quả cao nhất) cùng so sánh với Baseline Experiment A:")

with open(f"{DS}/models/phase4/experiment_b/metrics.json") as f:
    mb = json.load(f)
with open(f"{DS}/models/phase4/experiment_a/metrics.json") as f:
    ma = json.load(f)

ep_rows = []
for i in range(len(mb["epoch"])):
    ep_rows.append([
        mb["epoch"][i],
        f"{ma['train_loss'][i]:.4f}", f"{ma['val_loss'][i]:.4f}", f"{ma['val_acc'][i]*100:.2f}%",
        f"{mb['train_loss'][i]:.4f}", f"{mb['val_loss'][i]:.4f}", f"{mb['train_acc'][i]*100:.2f}%", f"{mb['val_acc'][i]*100:.2f}%", f"{mb['val_macro_f1'][i]*100:.2f}%"
    ])
reg_tbl(3, "Diễn biến huấn luyện theo từng Epoch — Experiment A (Baseline) vs Experiment B (Best)",
    ["Epoch", "ExpA Tr.Loss", "ExpA Val.Loss", "ExpA Val.Acc", "ExpB Tr.Loss", "ExpB Val.Loss", "ExpB Tr.Acc", "ExpB Val.Acc", "ExpB Macro-F1"],
    ep_rows,
    widths=[0.48, 0.72, 0.72, 0.72, 0.72, 0.72, 0.72, 0.72, 0.78], font_pt=8.5
)
reg_fig(3, f"{EV}/Chapter_03_Dataset_And_AI/Fig3_04_EfficientNetB0_Baseline_Curves.png", "Đường cong huấn luyện EfficientNet-B0 Baseline (Experiment A: Val Acc 81,67%).", 5.4)
reg_fig(3, f"{EV}/Chapter_03_Dataset_And_AI/Fig3_05_ExperimentB_Training_Curves.png", "Đường cong Loss, Accuracy và Macro-F1 của mô hình tốt nhất (Experiment B: Val Acc 83,48%).", 5.5)
reg_fig(3, f"{EV}/Chapter_03_Dataset_And_AI/Fig3_11_Experiments_Comparison.png", "So sánh hiệu năng 4 thử nghiệm tối ưu Phase 4 (A, B, C, D) tại Epoch 5.", 5.3)

add_h2("3.6. Đánh giá Classifier và phân tích Benchmark ngoài")
add_body("Tại epoch 5, Experiment B đạt Validation Accuracy 83,48%, Macro-F1 83,31% và Weighted-F1 83,40% trên 1.495 ảnh thuộc đủ 30 lớp. Các lớp có hình thái đặc trưng rõ nét như bun_dau_mam_tom (F1 97,25%), banh_mi (F1 95,71%) và com_tam (F1 92,98%) đạt độ chính xác rất cao. Ngược lại, các món nước có sợi bún/phở trắng và nước dùng tương đồng như hu_tieu (F1 61,39%) và pho (F1 67,96%) vẫn có tỷ lệ nhầm lẫn cao nhất trong ma trận nhầm lẫn.")
add_body("Cần làm rõ sự khác biệt giữa hai chỉ số thường được nhắc tới: 83,48% là độ chính xác trên tập validation nội bộ 30 lớp (1.495 ảnh), trong khi 91,57% (Macro-F1 89,11%, Weighted-F1 94,04%) là độ chính xác trên tập benchmark độc lập ngoài streetfood_hf gồm 3.012 ảnh thuộc 11 lớp giao nhau. Do khác nhau về số lớp (30 so với 11) và phân bố nguồn ảnh, không thể coi 83,48% → 91,57% là mức tăng sau tối ưu; mức cải thiện thực sự của Experiment B so với Experiment A là +1,81% trên tập nội bộ (81,67% → 83,48%) và +0,73% trên benchmark ngoài (90,84% → 91,57%). Ngoài ra, đánh giá OOD trên 136 mẫu ngoài 30 lớp cho thấy Temperature-Scaled Softmax (T=1,5) đạt AUROC 87,23%.")
reg_fig(3, f"{EV}/Chapter_03_Dataset_And_AI/Fig3_06_ExperimentB_Confusion_Matrix.png", "Ma trận nhầm lẫn (Confusion Matrix) 30 lớp của Experiment B trên tập Validation.", 5.4)

add_h2("3.7. Bộ dữ liệu phát hiện nhiều món (Object Detection)")
add_body("Kiểm tra trực tiếp thư mục data/phase08_2_remediated/ xác nhận bộ dữ liệu phát hiện đa món gồm tổng cộng 400 ảnh và 837 nhãn bounding box: tập train có 280 ảnh (588 boxes), tập validation có 60 ảnh (127 boxes) và tập test độc lập có 60 ảnh (122 boxes). Từ 14 nhãn món ăn ban đầu (0–13), hệ thống gộp thành bài toán phát hiện phi lớp gồm 2 nhãn (0: background, 1: food) để tập trung định vị chính xác mọi vùng thức ăn và nhường việc phân loại 30 món cho EfficientNet-B0.")
add_body("Về chênh lệch 123 và 122 ground-truth boxes trên tập test được đề cập trong bản thảo cũ: đối chiếu nhãn gốc data/phase08_pilot/labels/test/538_jpg.rf.6903e78990865fb145d101ea0b649658.txt với bản làm sạch phase08_2_remediated cho thấy một nhãn nhiễu kích thước siêu nhỏ (7,0×8,5 px, diện tích 59,5 px² trên ảnh 640×640) đã được loại bỏ trong bước làm sạch dữ liệu, đưa tổng số GT boxes hợp lệ về đúng 122.")
reg_fig(3, f"{EV}/Chapter_03_Dataset_And_AI/Fig3_07_GroundTruth_BoundingBoxes_MultiFood.png", "Ví dụ nhãn Ground-Truth Bounding Box trên tập test Detector (phase08_2_remediated).", 5.3)

add_h2("3.8. Huấn luyện SSDLite320-MobileNetV3 Detector")
add_body("Mô hình phát hiện vùng thức ăn sử dụng kiến trúc SSDLite320-MobileNetV3-Large (tiền huấn luyện trên COCO, 2.206.520 tham số), đầu vào 320×320 RGB với 3.234 anchor boxes mặc định. Huấn luyện sử dụng AdamW (lr = 5×10⁻⁴, weight_decay = 5×10⁻⁴), batch size 16 và CosineAnnealingLR. Theo models/food_detector/metrics.json, quá trình chạy 10 epochs trên MPS hoàn tất trong 301,26 giây và chọn checkpoint tối ưu tại Epoch 4 (best_val_loss = 3,1387).")
reg_fig(3, f"{EV}/Chapter_03_Dataset_And_AI/Fig3_08_SSDLite320_Training_Curves.png", "Đường cong huấn luyện SSDLite320-MobileNetV3 Detector (10 epochs trên MPS).", 5.5)

add_h2("3.9. Đánh giá Detector và phân tích theo ngưỡng")
add_body("Đánh giá trên tập test độc lập (60 ảnh, 122 GT boxes) tại ngưỡng mặc định τ_det = 0,50 (models/food_detector/test_evaluation_report.json) đạt: Detector Precision 90,12% (73 TP, 8 FP), Recall 59,84% (49 FN), F1-score 71,92%, Mean IoU trên các cặp khớp là 0,7455 và độ trễ trung bình trên Apple Silicon MPS là 36,50 ms (P95 = 41,17 ms). Khi ghép nối End-to-End hai giai đoạn, độ chính xác phân loại trên vùng khớp đạt 79,45% (58/73), cho E2E Precision 71,60%, E2E Recall 47,54% và E2E F1 57,14%.")
add_body("Phân tích theo số lượng món trong ảnh tại τ_det = 0,50 cho thấy: ảnh 1 món đạt recall 8/11 (72,7%); ảnh 2 món đạt 54/76 (71,1%); ảnh ≥ 3 món đạt 11/35 (31,4%). Khi hạ ngưỡng xuống mức cân bằng τ_det = 0,48 (báo cáo multi_food_coreml_integration_readiness.md), Detector Recall tổng thể tăng lên 77,0% (F1 đạt 80,3%, Precision 83,9%) và recall nhóm ≥ 3 món tăng lên 22/35 (62,9%).")

reg_tbl(3, "Tổng hợp kết quả quét ngưỡng tin cậy (Threshold Sweep) của SSDLite320 Detector",
    ["Ngưỡng τ_det", "Det Precision", "Det Recall", "Det F1", "E2E Precision", "E2E Recall", "E2E F1", "FP / Ảnh"],
    [
        ["0.40", "18.2%", "89.3%", "30.2%", "12.8%", "63.1%", "21.3%", "8.18"],
        ["0.45", "65.2%", "84.4%", "73.6%", "46.8%", "60.7%", "52.9%", "0.92"],
        ["0.48 (Cân bằng)", "83.9%", "77.0%", "80.3%", "61.6%", "56.6%", "59.0%", "0.30"],
        ["0.50 (Độ chính xác cao)", "90.1%", "59.8%", "71.9%", "71.6%", "47.5%", "57.1%", "0.13"],
        ["0.55", "94.3%", "27.1%", "42.0%", "80.0%", "22.9%", "35.7%", "0.03"],
    ],
    widths=[1.2, 0.75, 0.7, 0.65, 0.8, 0.7, 0.65, 0.65], font_pt=9.0
)
reg_fig(3, f"{EV}/Chapter_03_Dataset_And_AI/Fig3_09_Detector_And_Pipeline_Metrics.png", "So sánh chỉ số Detector và End-to-End Pipeline tại ngưỡng τ_det = 0,50.", 5.5)
reg_fig(3, f"{EV}/Chapter_03_Dataset_And_AI/Fig3_10_Detector_Threshold_Sweep.png", "Biến thiên Precision, Recall và F1 theo ngưỡng tin cậy SSDLite320.", 5.4)

add_h2("3.10. Kiến trúc nhận diện đa món hai giai đoạn")
add_body("Trong CoreMLMultiFoodPipeline.swift, ảnh đầu vào được đưa qua FoodDetector (320×320) để giải mã 3.234 anchors. Bộ lọc hậu xử lý áp dụng hai cơ chế loại bỏ trùng lặp: (1) Non-Maximum Suppression chuẩn theo IoU ≥ 0,45 và (2) Containment Suppression theo IoMin ≥ 0,75 nhằm loại bỏ các box con nằm lọt bên trong box lớn của cùng một bát/đĩa thức ăn. Tối đa 5 vùng có điểm số cao nhất được cắt (crop) với lề an toàn 8% (cropSafetyPaddingRatio) và đưa độc lập qua EfficientNet-B0 để trả về Top-K ứng viên kèm thông tin dinh dưỡng từ VietnameseNutritionDatabase.")
reg_fig(3, f"{EV}/Chapter_02_System_Design/Fig2_09_Two_Stage_AI_Pipeline.png", "Sơ đồ kiến trúc hai giai đoạn On-Device Core ML (FoodDetector + EfficientNet-B0).", 5.7)

add_h2("3.11. Chuyển đổi PyTorch sang Core ML và kiểm chứng tương đương số học")
add_body("Script src/models/export_detector_coreml.py xuất checkpoint best_detector.pt sang FoodDetector.mlpackage và biên dịch thành FoodDetector.mlmodelc cùng bảng neo anchors_3234.bin (kiểm tra toàn vẹn qua SHA256SUMS.txt). Kiểm chứng tương đương số học (Numerical Parity) trên cùng ảnh đầu vào 320×320 RGB giữa PyTorch 2.8.0 và Core ML ghi nhận: sai số tối đa tọa độ bounding box là 1,29×10⁻⁵ (trung bình 1,01×10⁻⁶), sai số tối đa xác suất Softmax là 1,80×10⁻⁷ (trung bình 3,00×10⁻⁸), hoàn toàn nằm dưới ngưỡng dung sai 0,05.")

add_h2("3.12. Kết luận chương")
add_body("Chương 3 đã cung cấp đầy đủ bằng chứng thực nghiệm cho cả hai mô hình AI từ dữ liệu thô, huấn luyện, đánh giá đa góc độ đến kiểm chứng Core ML. Chương 4 sẽ trình bày chi tiết việc hiện thực hóa các mô hình và tính năng trên ứng dụng iOS NutriLens.")

# ==============================================================================
# CHƯƠNG 4
# ==============================================================================
add_chapter(4, "TRIỂN KHAI VÀ XÂY DỰNG ỨNG DỤNG NUTRILENS")

add_h2("4.1. Môi trường phát triển và cấu trúc mã nguồn")
add_body("Ứng dụng NutriLens được phát triển bằng Swift 6 / SwiftUI trên Xcode (target iOS 17.0+), sử dụng Swift Package Manager để tích hợp supabase-swift 2.55.8. Mã nguồn chia rõ thành các thư mục: App/ (NutriLensApp, AppEnvironment, AppRouter), AI/ (CoreMLMultiFoodPipeline, VietnameseFoodClassifier), Domain/ (Entities, UseCases, RepositoryProtocols), Data/ (SwiftData models, SyncEngine, SyncMutationQueue, Repositories) và Features/ (12+ module giao diện).")

add_h2("4.2. Triển khai nhận diện món ăn (Camera, Multi-Food & Review)")
add_body("Màn hình Quét (FoodRecognitionView) hỗ trợ chụp ảnh trực tiếp qua AVFoundation, chọn ảnh từ thư viện hoặc thử nhanh ảnh mẫu. Khi ở chế độ Đa món, MultiFoodBoundingBoxOverlayView hiển thị trực quan các khung bao kèm nhãn và độ tin cậy trên ảnh, hỗ trợ chạm để chuyển món, xóa vùng nhiễu hoặc tự khoanh vùng mới. MultiFoodReviewSheet cho phép điều chỉnh khẩu phần theo gram (tự động nhân tỷ lệ calo/macro), đổi món từ danh sách gợi ý Top-K hoặc thêm món thủ công trước khi lưu.")
reg_fig(4, f"{EV}/Chapter_04_iOS_And_Backend/Fig4_11_Camera_Scan_View.png", "Giao diện Camera AI hỗ trợ quét đơn món, đa món và chọn ảnh mẫu.", 2.5)
reg_fig(4, f"{EV}/Chapter_04_iOS_And_Backend/Fig4_02_MultiFood_Recognition_Overlay.png", "Giao diện duyệt kết quả nhận diện Core ML kèm Bounding Box, thanh chỉnh khẩu phần gram và gợi ý thay thế.", 2.5)
reg_fig(4, f"{EV}/Chapter_04_iOS_And_Backend/Fig4_03_MultiFood_Portion_Review.png", "Màn hình điều chỉnh khẩu phần và xác nhận lưu vào Nhật ký Bữa ăn.", 2.5)

add_h2("4.3. Nhật ký Bữa ăn, Khám phá Món Việt, Kế hoạch Tuần & Thống kê")
add_body("Hệ thống quản lý dinh dưỡng bao gồm 8 phân hệ liên kết chặt chẽ qua SwiftData và Repository: (1) Home Dashboard tổng hợp tiến độ calo/nước uống; (2) Meal Diary nhóm theo 4 bữa Sáng/Trưa/Tối/Phụ và bộ lọc lịch tuần; (3) Food Explorer tra cứu 30+ món Việt kèm ảnh Wikimedia Commons cache; (4) Custom Foods & Recipe Builder tạo món tự định nghĩa và công thức nhiều nguyên liệu; (5) Weekly Meal Planner lập thực đơn 7 ngày; (6) Smart Suggestions đề xuất món ăn phù hợp mục tiêu đa lượng và dị ứng; (7) Barcode Scanner quét mã vạch sản phẩm đóng gói; (8) Nutrition Analytics trực quan hóa xu hướng theo Ngày/Tuần/Tháng bằng Swift Charts.")
reg_fig(4, f"{EV}/Chapter_04_iOS_And_Backend/Fig4_01_Home_Dashboard.png", "Màn hình Trang chủ Dashboard hiển thị tổng quan năng lượng và lối tắt tính năng.", 2.5)
reg_fig(4, f"{EV}/Chapter_04_iOS_And_Backend/Fig4_04_Meal_Diary.png", "Màn hình Nhật ký Bữa ăn theo ngày với tổng hợp Calo, Đạm, Carbs, Béo và Xơ.", 2.5)
reg_fig(4, f"{EV}/Chapter_04_iOS_And_Backend/Fig4_05_Food_Explorer_Detail.png", "Màn hình Chi tiết Món ăn trong phân hệ Khám phá Món Việt.", 2.5)
reg_fig(4, f"{EV}/Chapter_04_iOS_And_Backend/Fig4_07_Weekly_Meal_Planner.png", "Màn hình Lập kế hoạch Bữa ăn Tuần (Weekly Meal Planner).", 2.5)
reg_fig(4, f"{EV}/Chapter_04_iOS_And_Backend/Fig4_13_Smart_Suggestions.png", "Màn hình Gợi ý Món ăn Thông minh (Smart Suggestions) kèm điểm phù hợp.", 2.5)
reg_fig(4, f"{EV}/Chapter_04_iOS_And_Backend/Fig4_06_Barcode_Scanner.png", "Màn hình Quét Mã vạch sản phẩm đóng gói (Vinamilk 180ml).", 2.5)
reg_fig(4, f"{EV}/Chapter_04_iOS_And_Backend/Fig4_08_Nutrition_Analytics.png", "Màn hình Thống kê & Phân tích Dinh dưỡng bằng biểu đồ Swift Charts.", 2.5)

add_h2("4.4. Authentication, Profile và Cloud Sync UI")
add_body("AuthenticationRepository tích hợp Supabase GoTrue Auth (đăng ký, đăng nhập Email/Apple ID, xác thực deep link nutrilens://auth-callback qua .onOpenURL, đặt lại mật khẩu) và lưu trữ token an toàn trong Apple Keychain (KeychainSupabaseAuthStorage), đồng thời bảo toàn hoàn toàn Chế độ Khách ngoại tuyến. AccountManagementView cung cấp giao diện xem trạng thái đồng bộ, kích hoạt 'Đồng bộ ngay' và xác nhận di chuyển dữ liệu Khách lên Cloud.")
reg_fig(4, f"{EV}/Chapter_04_iOS_And_Backend/Fig4_09_Email_Login_Screen.png", "Màn hình Đăng nhập bằng Email kết nối trực tiếp Supabase Auth.", 2.5)
reg_fig(4, f"{EV}/Chapter_04_iOS_And_Backend/Fig4_10_Authenticated_Profile_Cloud.png", "Màn hình Hồ sơ người dùng sau khi xác thực thành công (RLS User A).", 2.5)
reg_fig(4, f"{EV}/Chapter_04_iOS_And_Backend/Fig4_14_Account_Security_Sync.png", "Màn hình Quản lý Tài khoản, Bảo mật Keychain và Đồng bộ Đám mây Supabase.", 2.5)

add_h2("4.5. Triển khai Backend PostgreSQL / Supabase")
add_body("Backend live tại https://gfkvbfqsaagnudpaygor.supabase.co (ap-northeast-1) đã áp dụng 4 file migration: 202611300001_initial_schema.sql (16 bảng, trigger handle_new_auth_user và version/updated_at), 202611300002_rls_and_storage.sql (RLS theo auth.uid() và bucket riêng tư food-images), 202611300003_seed_vietnamese_food_catalog.sql (35 món chuẩn) và 202611300004_role_grants.sql (cấp quyền schema/bảng cho anon và authenticated). Trong Info.plist chỉ đóng gói SUPABASE_URL và SUPABASE_PUBLISHABLE_KEY (sb_publishable_...), tuyệt đối không nhúng service_role key.")

add_h2("4.6. Đồng bộ Offline-First với SyncEngine")
add_body("Mọi thao tác thêm/sửa/xóa dữ liệu thông qua các SyncingRepositories (Meal, Hydration, CustomFood, Recipe, MealPlan, UserProfile) đều ghi ngay xuống SwiftData/UserDefaults trước để đảm bảo UI phản hồi tức thì, sau đó đóng gói mutation vào SyncMutationQueue (lưu file JSON cô lập theo từng userId). Khi NWPathMonitor phát hiện kết nối mạng, SyncEngine gộp các mutation trùng lặp (coalescing), đẩy lên Supabase với cơ chế retry có giới hạn và thực hiện pull phân giải xung đột theo SyncConflictPolicy (lưu ý: ở lần hoàn thiện cuối, pullAndReconcile đã được sửa gọi mealRepository.updateMeal thay vì saveMeal để tránh ghi trùng lặp bản ghi SwiftData).")

add_h2("4.7. Kết luận chương")
add_body("Chương 4 đã trình bày đầy đủ quá trình hiện thực hóa các phân hệ giao diện, AI Core ML, SwiftData và đồng bộ Supabase. Chương 5 trình bày quy trình và kết quả kiểm thử hệ thống.")

# ==============================================================================
# CHƯƠNG 5
# ==============================================================================
add_chapter(5, "KIỂM THỬ VÀ ĐÁNH GIÁ HỆ THỐNG")

add_h2("5.1. Phạm vi và môi trường kiểm thử")
add_body("Hệ thống được kiểm thử trên hai tầng rõ rệt: (1) Kiểm thử đơn vị và giao diện mô phỏng trên iPhone 17 Simulator (Xcode, Swift Testing/XCTest/XCUITest) và (2) Kiểm thử tích hợp End-to-End trực tiếp với máy chủ Supabase live gfkvbfqsaagnudpaygor sử dụng tài khoản cô lập User A / User B (không dùng service_role key ở phía client). Lưu ý minh bạch: toàn bộ kiểm thử iOS thực hiện trên iPhone 17 Simulator (host Apple Silicon), chưa thực hiện đo thực địa trên thiết bị iPhone vật lý có Apple Neural Engine.")

add_h2("5.2. Kiểm thử mô hình nhận diện và kịch bản thực tế")
add_body("Đánh giá trên bộ ảnh thực tế 6 kịch bản (models/food_detector/real_world_scenario_report.json) cho thấy detector định vị chính xác các tô/đĩa chính trong cảnh 2 món và 3–5 món, không nhận nhầm đĩa trắng trống (0 false positive), đồng thời cảnh báo OOD đúng với các món ngoài 30 lớp (như cơm rang) khi confidence < 0,70.")
reg_fig(5, f"{EV}/Chapter_05_Testing_And_Evaluation/Fig5_01_MultiFood_Detection_Correct.jpg", "Kết quả nhận diện đa món chính xác trên tập đánh giá Detector.", 4.6)
reg_fig(5, f"{EV}/Chapter_05_Testing_And_Evaluation/Fig5_02_MultiFood_3to5_Dishes.jpg", "Kiểm thử nhận diện cảnh 3–5 món ăn Việt Nam gần nhau.", 4.6)
reg_fig(5, f"{EV}/Chapter_05_Testing_And_Evaluation/Fig5_03_RealWorld_OOD_Detection.jpg", "Kiểm thử món lạ ngoài 30 lớp (OOD) kích hoạt cảnh báo độ tin cậy thấp.", 4.6)
reg_fig(5, f"{EV}/Chapter_05_Testing_And_Evaluation/Fig5_04_Negative_Empty_Plate.jpg", "Kiểm thử ảnh âm tính (đĩa trống không sinh cảnh báo giả).", 4.6)

add_h2("5.3. Kiểm thử chức năng End-to-End và đồng bộ Offline-First")
reg_tbl(5, "Bảng tổng hợp các ca kiểm thử chức năng và E2E Live (2026-11-30)",
    ["Mã TC", "Mục tiêu", "Đầu vào / Điều kiện", "Kết quả kỳ vọng", "Kết quả thực tế", "Trạng thái", "Minh chứng"],
    [
        ["TC-01", "Cấu hình & Public Catalog", "GET /rest/v1/food_catalog (Publishable Key)", "HTTP 200, ≥ 30 món", "HTTP 200, 35 món", "PASS", "Live REST log"],
        ["TC-02", "Chặn ghi ẩn danh", "POST /rest/v1/meals không JWT", "HTTP 401 Unauthorized", "HTTP 401", "PASS", "Live REST log"],
        ["TC-03", "Đăng nhập / Đăng xuất / Khôi phục UI", "User A trên iPhone 17 Simulator (NUTRILENS_E2E_LIVE=1)", "Đăng nhập thành công, khôi phục hồ sơ sau đăng xuất", "Pass 89,00s (0 lỗi)", "PASS", "Fig4_09, Fig4_10"],
        ["TC-04", "Core ML Đa món → SwiftData → Supabase", "Ảnh sample_05_two_different_dishes.jpg, chỉnh gram 1,25x", "Lưu SwiftData & đồng bộ đúng 1 meal, 2 items", "1 meal, 2 items (Cháo lòng, Cao lầu), 0 trùng", "PASS", "Fig5_06 JSON"],
        ["TC-05", "Offline → Lưu cục bộ → Reconnect", "Tắt mạng (MockNetworkMonitor=false), thêm Bún Chả 350g", "Lưu SwiftData, queue=1; bật mạng sync đúng 1 lần", "Queue về 0, DB có thêm đúng 1 meal", "PASS", "BackendAndSyncTests"],
        ["TC-06", "Khôi phục sau khởi động lại", "SwiftDataStack mới (in-memory) + SyncEngine.synchronizeNow()", "Kéo đủ 2 bữa ăn từ Supabase về máy", "Khôi phục đủ 2 meals (CoreML + Offline)", "PASS", "BackendAndSyncTests"],
        ["TC-07", "Cô lập dữ liệu 2 tài khoản (RLS)", "User B truy vấn meals/profiles & tải ảnh food-images của User A", "Trả về [] với DB và 400/403 với Storage", "meals=[], profiles=[], Storage 400 NoSuchKey", "PASS", "Fig5_06 JSON"],
        ["TC-08", "Hồi quy toàn bộ Unit & UI Tests", "xcodebuild test NutriLensTests & NutriLensUITests", "Toàn bộ suite hiện có pass", "Unit 186/186 pass (1 live skip); UI 14/14 pass", "PASS", "Fig5_07"]
    ],
    widths=[0.55, 1.0, 1.25, 1.1, 1.15, 0.55, 0.7], font_pt=8.5
)
reg_fig(5, f"{EV}/Chapter_05_Testing_And_Evaluation/Fig5_05_Live_E2E_CoreML_Meal_Diary.png", "Nhật ký Bữa ăn hiển thị món ăn sau luồng kiểm thử Core ML Live E2E.", 2.5)

add_h2("5.4. Kiểm thử Supabase và Row Level Security (RLS)")
add_body("Kiểm thử trực tiếp trên project gfkvbfqsaagnudpaygor với hai tài khoản cô lập User A và User B (tạo tạm qua SQL và xóa sạch ngay sau kiểm thử với HTTP 201) xác nhận: trigger handle_new_auth_user tự động khởi tạo 1 bản ghi profiles và 1 bản ghi user_preferences cho User A; User A ghi thành công meals, meal_items (HTTP 201) và tải lên/đọc ảnh riêng tư trong food-images/<uid_a>/... (HTTP 200). Trong khi đó, User B dùng JWT riêng khi truy vấn SELECT/PATCH/DELETE lên dữ liệu của User A đều trả về mảng rỗng [] và bị từ chối khi tải ảnh (HTTP 400 NoSuchKey).")

add_h2("5.5. Kiểm thử tự động (Unit, Sync & UI Tests)")
add_body("Sau lần chỉnh sửa cuối cùng (30/11/2026), chạy xcodebuild test trên iPhone 17 Simulator thu được: NutriLensTests đạt 186/186 pass (5,125s; bài test thứ 187 là testLiveCloudCoreMLMultiFoodAndOfflineReconnect tự động skip khi chạy offline và đạt 1/1 pass trong 8,813s khi truyền tài khoản live); NutriLensUITests đạt 14/14 pass (430,146s) bao phủ toàn bộ 11 phân hệ giao diện.")
reg_fig(5, f"{EV}/Chapter_05_Testing_And_Evaluation/Fig5_07_Test_Suite_Summary.png", "Tổng hợp kết quả các bộ kiểm thử tự động và E2E Live ngày 30/11/2026.", 5.4)

add_h2("5.6. Đánh giá hiệu năng và giới hạn ước tính dinh dưỡng")
add_body("Về hiệu năng suy luận, mô hình detector SSDLite320 đạt độ trễ trung bình 36,50 ms (P95 = 41,17 ms) trên Apple Silicon MPS; trên iOS Simulator, tổng độ trễ pipeline tăng tuyến tính theo số vùng crop (từ ~125,8 ms cho 1 món lên ~368,7 ms cho 4 món). Về dinh dưỡng, giá trị calo và đa lượng không được đo trực tiếp từ điểm ảnh 2D mà được tra cứu từ VietnameseNutritionDatabase theo khẩu phần chuẩn và nhân tuyến tính theo khối lượng gram do người dùng xác nhận; do đó độ chính xác dinh dưỡng phụ thuộc vào nhãn món và ước lượng khẩu phần của người dùng.")

add_h2("5.7. Kết luận chương")
add_body("Kết quả kiểm thử đa tầng chứng minh hệ thống hoạt động ổn định, đồng bộ chính xác không trùng lặp và bảo vệ cô lập dữ liệu đa người dùng bằng RLS.")

# ==============================================================================
# CHƯƠNG 6
# ==============================================================================
add_chapter(6, "KẾT LUẬN VÀ HƯỚNG PHÁT TRIỂN")

add_h2("6.1. Tổng kết đề tài và kết quả đạt được")
add_body("Đề tài đã xây dựng hoàn chỉnh hệ thống NutriLens gồm hai phần: (1) Pipeline AI hai giai đoạn on-device (SSDLite320-MobileNetV3 + EfficientNet-B0 30 lớp) chuyển đổi sang Core ML với sai số số học < 1,3×10⁻⁵; và (2) Ứng dụng iOS SwiftUI + SwiftData + Supabase Auth/PostgreSQL/RLS theo kiến trúc Clean Architecture + MVVM, vượt qua 186/186 Unit Tests, 14/14 UI Tests và kiểm thử E2E live.")

add_h2("6.2. Hạn chế còn tồn tại")
add_bullet("Chưa đo trực tiếp hiệu năng Apple Neural Engine (FPS, RAM peak, nhiệt độ) trên thiết bị iPhone vật lý.", "Phần cứng thực tế: ")
add_bullet("Độ phủ phân loại giới hạn ở 30 món ăn Việt Nam; recall detector ở cảnh ≥ 3 món nhỏ vẫn chịu ảnh hưởng của kích thước đầu vào 320×320.", "Phạm vi AI: ")
add_bullet("Khối lượng gram khẩu phần chưa thể đo tự động từ ảnh 2D đơn góc.", "Ước tính khẩu phần: ")
add_bullet("Gói miễn phí Supabase giới hạn 2 email xác thực/giờ nếu dùng SMTP mặc định, cần cấu hình Custom SMTP trước khi phát hành App Store.", "Vận hành Cloud: ")

add_h2("6.3. Hướng phát triển tương lai")
add_body("Hướng phát triển tiếp theo bao gồm: (1) Mở rộng tập dữ liệu lên 60+ món Việt và tinh chỉnh anchor/resolution cho đĩa phụ nhỏ; (2) Tích hợp LiDAR/Depth API trên iPhone Pro để ước lượng thể tích phần ăn 3D; (3) Hiệu chuẩn ngưỡng OOD theo từng nhóm món; và (4) Kiểm thử hiệu năng ANE và phát hành TestFlight trên thiết bị vật lý.")

# ==============================================================================
# TÀI LIỆU THAM KHẢO (IEEE STYLE)
# ==============================================================================
doc.add_page_break()
doc.add_heading("TÀI LIỆU THAM KHẢO", level=1)
refs = [
    "[1] L. Bossard, M. Guillaumin, and L. Van Gool, \"Food-101 – Mining Discriminative Components with Random Forests,\" in Proc. European Conference on Computer Vision (ECCV), 2014, pp. 446–461, doi: 10.1007/978-3-319-10599-4_29.",
    "[2] Y. Matsuda, H. Hoashi, and K. Yanai, \"Recognition of Multiple-Food Images by Detecting Candidate Regions,\" in Proc. IEEE International Conference on Multimedia and Expo (ICME), 2012, pp. 25–30, doi: 10.1109/ICME.2012.157.",
    "[3] M. Tan and Q. V. Le, \"EfficientNet: Rethinking Model Scaling for Convolutional Neural Networks,\" in Proc. International Conference on Machine Learning (ICML), 2019, pp. 6105–6114. [Online]. Available: https://arxiv.org/abs/1905.11946.",
    "[4] A. Howard et al., \"Searching for MobileNetV3,\" in Proc. IEEE/CVF International Conference on Computer Vision (ICCV), 2019, pp. 1314–1324, doi: 10.1109/ICCV.2019.00140.",
    "[5] M. Sandler, A. Howard, M. Zhu, A. Zhmoginov, and L.-C. Chen, \"MobileNetV2: Inverted Residuals and Linear Bottlenecks,\" in Proc. IEEE/CVF Conference on Computer Vision and Pattern Recognition (CVPR), 2018, pp. 4510–4520, doi: 10.1109/CVPR.2018.00474.",
    "[6] Apple Inc., \"Core ML Framework Documentation.\" [Online]. Available: https://developer.apple.com/documentation/coreml.",
    "[7] Apple Inc., \"SwiftData & SwiftUI Documentation.\" [Online]. Available: https://developer.apple.com/documentation/swiftdata.",
    "[8] Supabase Inc., \"Row Level Security & Auth Documentation.\" [Online]. Available: https://supabase.com/docs/guides/database/postgres/row-level-security."
]
for rf in refs:
    add_body(rf)

# Replace LOF and LOT placeholders with verified generated lists (plus Word TOC/LOF/LOT stays accurate)
for p in doc.paragraphs:
    if p.text.strip() == "[[LOF_PLACEHOLDER]]":
        p.text = "\n".join(all_figures_registry)
        for r in p.runs:
            r.font.name = "Times New Roman"; r.font.size = Pt(11.5)
    elif p.text.strip() == "[[LOT_PLACEHOLDER]]":
        p.text = "\n".join(all_tables_registry)
        for r in p.runs:
            r.font.name = "Times New Roman"; r.font.size = Pt(11.5)

os.makedirs(os.path.dirname(OUT_DOC), exist_ok=True)
doc.save(OUT_DOC)
print("SAVED_V2_DOCX:", OUT_DOC, "FIGS:", len(all_figures_registry), "TBLS:", len(all_tables_registry), "SIZE_MB:", round(os.path.getsize(OUT_DOC)/1_048_576, 2))
