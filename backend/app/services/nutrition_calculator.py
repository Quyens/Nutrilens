import re
from typing import List, Tuple
from app.schemas import NutritionEstimate


VIETNAMESE_FOOD_LEXICON = [
    (["phở bò", "pho bo", "phở", "pho"], "Phở Bò Tái", "pho", 430, 26, 52, 12, 450),
    (["cơm tấm", "com tam"], "Cơm Tấm Sườn Bì Chả", "com_tam", 620, 32, 74, 21, 400),
    (["bánh mì", "banh mi"], "Bánh Mì Thịt Nguội", "banh_mi", 390, 17, 48, 14, 180),
    (["bún bò", "bun bo"], "Bún Bò Huế", "bun_bo_hue", 510, 29, 56, 18, 480),
    (["gỏi cuốn", "goi cuon"], "Gỏi Cuốn Tôm Thịt", "goi_cuon", 190, 14, 24, 4, 160),
    (["trà sữa", "tra sua"], "Trà Sữa Trân Châu Đường Đen", "tra_sua", 380, 4, 68, 10, 500),
    (["cà phê sữa", "ca phe sua", "cafe sua"], "Cà Phê Sữa Đá", "ca_phe_sua_da", 160, 3, 24, 6, 220),
    (["cháo lòng", "chao long"], "Cháo Lòng Nóng", "chao_long", 340, 22, 42, 9, 400),
    (["bún chả", "bun cha", "bún thịt nướng", "bun thit nuong"], "Bún Thịt Nướng", "bun_thit_nuong", 490, 26, 60, 15, 420),
    (["bún đậu", "bun dau"], "Bún Đậu Mắm Tôm", "bun_dau_mam_tom", 640, 28, 65, 29, 450),
    (["mì cay", "mi cay"], "Mì Cay Hải Sản", "mi_cay", 560, 24, 72, 18, 500),
    (["bánh tráng trộn", "banh trang tron"], "Bánh Tráng Trộn", "banh_trang_tron", 330, 8, 50, 11, 180),
    (["cơm gà", "com ga"], "Cơm Gà Xối Mỡ", "com_ga", 610, 34, 68, 22, 380),
    (["xôi", "xoi"], "Xôi Mặn Thập Cẩm", "xoi", 440, 15, 64, 13, 250),
    (["trứng ốp la", "trung op la", "trứng", "trung"], "Trứng Ốp La", "trung_op_la", 155, 11, 1, 12, 100),
    (["salad", "rau trộn"], "Salad Ức Gà", "salad_uc_ga", 260, 28, 14, 10, 280),
    (["ức gà", "uc ga"], "Ức Gà Áp Chảo", "uc_ga", 240, 42, 2, 6, 180),
    (["cơm trắng", "com trang", "chén cơm", "chen com"], "Cơm Trắng", "com_trang", 200, 4, 44, 0.5, 150),
]


def compute_bmi(weight_kg: float, height_cm: float) -> Tuple[float, str]:
    h_m = height_cm / 100.0
    bmi = round(weight_kg / (h_m * h_m), 1)
    if bmi < 18.5:
        cat = "Thiếu cân"
    elif bmi < 23.0:
        cat = "Bình thường (Chuẩn châu Á)"
    elif bmi < 25.0:
        cat = "Thừa cân"
    else:
        cat = "Béo phì"
    return bmi, cat


def compute_bmr_tdee(
    weight_kg: float, height_cm: float, age: int = 22, sex: str = "male", activity_factor: float = 1.55
) -> Tuple[int, int]:
    # Mifflin-St Jeor Equation
    base = 10.0 * weight_kg + 6.25 * height_cm - 5.0 * age
    bmr = base + 5.0 if sex == "male" else base - 161.0
    tdee = bmr * activity_factor
    return int(round(bmr)), int(round(tdee))


def parse_vietnamese_meal_text(text: str) -> List[NutritionEstimate]:
    """
    Parses natural Vietnamese meal descriptions like:
    '1 tô phở bò và 1 ly cà phê sữa đá' or '2 ổ bánh mì, 1 ly trà sữa'
    """
    normalized = text.lower().strip()
    clauses = [c.strip() for c in re.split(r",|\bvà\b|\bva\b|\+|&|;|\n", normalized) if c.strip()]
    results: List[NutritionEstimate] = []

    for clause in clauses:
        qty_match = re.search(r"(\d+(?:[.,]\d+)?)", clause)
        qty = float(qty_match.group(1).replace(",", ".")) if qty_match else 1.0
        qty = max(0.25, min(qty, 10.0))

        matched = None
        for keywords, name, slug, cal, pro, carb, fat, grams in VIETNAMESE_FOOD_LEXICON:
            if any(kw in clause for kw in keywords):
                matched = NutritionEstimate(
                    dish_name=name if qty == 1.0 else f"{name} (x{qty:g})",
                    canonical_slug=slug,
                    calories=round(cal * qty, 1),
                    protein_grams=round(pro * qty, 1),
                    carb_grams=round(carb * qty, 1),
                    fat_grams=round(fat * qty, 1),
                    portion_grams=round(grams * qty, 1),
                    confidence=0.90,
                    source="nutrilens_nlp_parser",
                )
                break
        if matched:
            results.append(matched)

    if not results:
        results.append(
            NutritionEstimate(
                dish_name=text.strip().capitalize(),
                canonical_slug="custom_dish",
                calories=350.0,
                protein_grams=15.0,
                carb_grams=45.0,
                fat_grams=12.0,
                portion_grams=250.0,
                confidence=0.60,
                source="nutrilens_default_estimate",
            )
        )
    return results
