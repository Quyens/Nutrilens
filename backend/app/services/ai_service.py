import json
import httpx
from typing import List, Optional, Tuple
from app.config import settings
from app.schemas import CoachContext, NutritionEstimate


async def recognize_ood_with_gemini(image_base64: str, hint_label: Optional[str] = None) -> NutritionEstimate:
    """
    Calls Gemini Vision API when GEMINI_API_KEY is configured.
    Falls back gracefully to a safe structured estimate when running without a live API key.
    """
    if settings.gemini_api_key:
        url = (
            f"https://generativelanguage.googleapis.com/v1beta/models/"
            f"{settings.gemini_model}:generateContent?key={settings.gemini_api_key}"
        )
        prompt = (
            "Bạn là chuyên gia dinh dưỡng Việt Nam. Hãy nhận diện món ăn trong ảnh và trả về DUY NHẤT JSON hợp lệ "
            "với các khóa: dish_name (tiếng Việt), canonical_slug (snake_case không dấu), calories (số), "
            "protein_grams (số), carb_grams (số), fat_grams (số), portion_grams (số), confidence (0..1)."
        )
        if hint_label:
            prompt += f" Gợi ý nhãn gần nhất: {hint_label}."

        payload = {
            "contents": [
                {
                    "parts": [
                        {"text": prompt},
                        {"inline_data": {"mime_type": "image/jpeg", "data": image_base64}},
                    ]
                }
            ],
            "generationConfig": {"responseMimeType": "application/json", "temperature": 0.2},
        }
        try:
            async with httpx.AsyncClient(timeout=20.0) as client:
                resp = await client.post(url, json=payload)
                resp.raise_for_status()
                body = resp.json()
                raw_text = body["candidates"][0]["content"]["parts"][0]["text"]
                parsed = json.loads(raw_text)
                return NutritionEstimate(
                    dish_name=str(parsed.get("dish_name", "Món ăn nhận diện AI")),
                    canonical_slug=str(parsed.get("canonical_slug", "cloud_recognized_food")),
                    calories=float(parsed.get("calories", 380)),
                    protein_grams=float(parsed.get("protein_grams", 18)),
                    carb_grams=float(parsed.get("carb_grams", 46)),
                    fat_grams=float(parsed.get("fat_grams", 12)),
                    portion_grams=float(parsed.get("portion_grams", 280)),
                    confidence=min(1.0, max(0.0, float(parsed.get("confidence", 0.86)))),
                    source="gemini_vision",
                )
        except Exception:
            pass

    # Deterministic fallback when GEMINI_API_KEY is not configured or unreachable
    fallback_name = hint_label.replace("_", " ").title() if hint_label else "Món ăn ngoài danh mục (Ước tính Cloud)"
    return NutritionEstimate(
        dish_name=fallback_name,
        canonical_slug=(hint_label or "ood_cloud_dish").lower().replace(" ", "_"),
        calories=360.0,
        protein_grams=16.0,
        carb_grams=48.0,
        fat_grams=11.0,
        portion_grams=260.0,
        confidence=0.78,
        source="cloud_fallback_estimator",
    )


async def generate_coach_reply(message: str, ctx: CoachContext) -> Tuple[str, List[str], int, int, str]:
    rem_cal = max(0, int(round(ctx.target_calories - ctx.consumed_calories)))
    rem_pro = max(0, int(round(ctx.target_protein_grams - ctx.consumed_protein_grams)))
    rem_water = max(0, ctx.water_goal_ml - ctx.water_ml)

    if settings.gemini_api_key:
        url = (
            f"https://generativelanguage.googleapis.com/v1beta/models/"
            f"{settings.gemini_model}:generateContent?key={settings.gemini_api_key}"
        )
        system_prompt = (
            f"Bạn là NutriCoach — trợ lý dinh dưỡng tiếng Việt ngắn gọn, thực tế.\n"
            f"Dữ liệu hôm nay của người dùng: đã nạp {int(ctx.consumed_calories)}/{int(ctx.target_calories)} kcal, "
            f"Đạm {int(ctx.consumed_protein_grams)}/{int(ctx.target_protein_grams)}g, "
            f"Carb {int(ctx.consumed_carb_grams)}/{int(ctx.target_carb_grams)}g, "
            f"Béo {int(ctx.consumed_fat_grams)}/{int(ctx.target_fat_grams)}g, "
            f"Nước {ctx.water_ml}/{ctx.water_goal_ml} ml.\n"
            f"Câu hỏi: {message}\n"
            f"Hãy trả lời trong 3–4 câu ngắn gọn kèm gợi ý 2–3 món Việt phù hợp."
        )
        try:
            async with httpx.AsyncClient(timeout=20.0) as client:
                resp = await client.post(url, json={"contents": [{"parts": [{"text": system_prompt}]}]})
                resp.raise_for_status()
                reply_text = resp.json()["candidates"][0]["content"]["parts"][0]["text"].strip()
                suggestions = _suggest_dishes(rem_cal, rem_pro)
                return reply_text, suggestions, rem_cal, rem_pro, "gemini_coach"
        except Exception:
            pass

    suggestions = _suggest_dishes(rem_cal, rem_pro)
    parts = [
        f"Hôm nay bạn đã nạp {int(ctx.consumed_calories)}/{int(ctx.target_calories)} kcal (còn dư {rem_cal} kcal) "
        f"và {int(ctx.consumed_protein_grams)}/{int(ctx.target_protein_grams)}g đạm."
    ]
    if rem_pro >= 25:
        parts.append(f"Bạn đang thiếu khoảng {rem_pro}g đạm — nên ưu tiên món giàu đạm nạc ít dầu mỡ.")
    elif rem_cal <= 250:
        parts.append("Bạn đã gần chạm mục tiêu calo hôm nay, nên chọn món nhẹ ít năng lượng.")
    else:
        parts.append("Tiến độ năng lượng hôm nay khá cân bằng, bạn có thể bổ sung thêm rau xanh và đạm.")

    if rem_water >= 500:
        parts.append(f"Đừng quên uống thêm khoảng {rem_water} ml nước nữa nhé.")

    parts.append(f"Gợi ý phù hợp: {', '.join(suggestions)}.")
    return " ".join(parts), suggestions, rem_cal, rem_pro, "nutricoach_engine"


def _suggest_dishes(rem_cal: int, rem_pro: int) -> List[str]:
    if rem_cal <= 300:
        return ["Gỏi Cuốn Tôm Thịt (190 kcal)", "Salad Ức Gà (260 kcal)"]
    if rem_pro >= 25:
        return ["Ức Gà Áp Chảo (240 kcal · 42g đạm)", "Phở Bò Tái (430 kcal · 26g đạm)", "Bún Bò Huế (510 kcal · 29g đạm)"]
    return ["Bánh Mì Thịt Nguội (390 kcal)", "Cháo Lòng Nóng (340 kcal)", "Bún Thịt Nướng (490 kcal)"]
