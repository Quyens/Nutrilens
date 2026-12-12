import json
import httpx
from typing import List, Optional, Tuple
from app.config import settings
from app.schemas import CoachContext, NutritionEstimate

OPENROUTER_CHAT_URL = "https://openrouter.ai/api/v1/chat/completions"


async def recognize_ood_with_gemini(image_base64: str, hint_label: Optional[str] = None) -> NutritionEstimate:
    """
    Calls OpenRouter Vision (primary) or Gemini Vision API when configured.
    Falls back gracefully to a safe structured estimate when running without a live API key.
    """
    prompt = (
        "Bạn là chuyên gia dinh dưỡng Việt Nam. Hãy nhận diện món ăn trong ảnh và trả về DUY NHẤT JSON hợp lệ "
        "với các khóa: dish_name (tiếng Việt), canonical_slug (snake_case không dấu), calories (số), "
        "protein_grams (số), carb_grams (số), fat_grams (số), portion_grams (số), confidence (0..1)."
    )
    if hint_label:
        prompt += f" Gợi ý nhãn gần nhất: {hint_label}."

    # 1. Primary: OpenRouter Vision
    if settings.openrouter_api_key:
        headers = {
            "Authorization": f"Bearer {settings.openrouter_api_key}",
            "Content-Type": "application/json",
            "HTTP-Referer": "https://nutrilens.app",
            "X-Title": "NutriLens iOS",
        }
        payload = {
            "model": settings.openrouter_model,
            "messages": [
                {
                    "role": "user",
                    "content": [
                        {"type": "text", "text": prompt},
                        {"type": "image_url", "image_url": {"url": f"data:image/jpeg;base64,{image_base64}"}},
                    ],
                }
            ],
            "response_format": {"type": "json_object"},
            "temperature": 0.2,
            "max_tokens": 300,
        }
        try:
            async with httpx.AsyncClient(timeout=20.0) as client:
                resp = await client.post(OPENROUTER_CHAT_URL, headers=headers, json=payload)
                resp.raise_for_status()
                raw_text = resp.json()["choices"][0]["message"]["content"].strip()
                if raw_text.startswith("```"):
                    raw_text = raw_text.strip("`").replace("json", "", 1).strip()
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
                    source="openrouter_vision",
                )
        except Exception:
            pass

    # 2. Secondary: Direct Gemini Vision
    if settings.gemini_api_key:
        url = (
            f"https://generativelanguage.googleapis.com/v1beta/models/"
            f"{settings.gemini_model}:generateContent?key={settings.gemini_api_key}"
        )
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

    # Deterministic fallback when no live key is configured or unreachable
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
    recent_text = ", ".join(ctx.recent_dishes) if ctx.recent_dishes else "Chưa ghi nhận"

    system_prompt = (
        f"Bạn là NutriCoach — trợ lý dinh dưỡng tiếng Việt ngắn gọn, thân thiện và thực tế trong app NutriLens.\n"
        f"Dữ liệu hôm nay của người dùng:\n"
        f"- Năng lượng: {int(ctx.consumed_calories)}/{int(ctx.target_calories)} kcal (còn {rem_cal} kcal)\n"
        f"- Đạm (Protein): {int(ctx.consumed_protein_grams)}/{int(ctx.target_protein_grams)}g (còn {rem_pro}g)\n"
        f"- Tinh bột (Carb): {int(ctx.consumed_carb_grams)}/{int(ctx.target_carb_grams)}g\n"
        f"- Chất béo (Fat): {int(ctx.consumed_fat_grams)}/{int(ctx.target_fat_grams)}g\n"
        f"- Nước uống: {ctx.water_ml}/{ctx.water_goal_ml} ml\n"
        f"- Các món đã ăn hôm nay: {recent_text}\n"
        f"Hãy trả lời TRỰC TIẾP đúng câu hỏi của người dùng bằng tiếng Việt tự nhiên trong 3-5 câu ngắn gọn, "
        f"có số liệu cụ thể và gợi ý món Việt phù hợp. Không dùng ký tự markdown như ** hay ###."
    )

    # 1. Primary: OpenRouter LLM (disable reasoning tokens so message.content is always populated fast)
    if settings.openrouter_api_key:
        headers = {
            "Authorization": f"Bearer {settings.openrouter_api_key}",
            "Content-Type": "application/json",
            "HTTP-Referer": "https://nutrilens.app",
            "X-Title": "NutriLens iOS",
        }
        candidate_models = [settings.openrouter_model]
        if "nvidia/nemotron-3.5-lightning:free" not in candidate_models:
            candidate_models.append("nvidia/nemotron-3.5-lightning:free")

        for model_id in candidate_models:
            payload = {
                "model": model_id,
                "reasoning": {"enabled": False},
                "messages": [
                    {"role": "system", "content": system_prompt},
                    {"role": "user", "content": message},
                ],
                "temperature": 0.65,
                "max_tokens": 550,
            }
            try:
                async with httpx.AsyncClient(timeout=18.0) as client:
                    resp = await client.post(OPENROUTER_CHAT_URL, headers=headers, json=payload)
                    resp.raise_for_status()
                    choice_msg = resp.json().get("choices", [{}])[0].get("message", {})
                    raw_content = choice_msg.get("content") or ""
                    reply_text = raw_content.replace("**", "").replace("###", "").strip()
                    if reply_text:
                        suggestions = _suggest_dishes(rem_cal, rem_pro)
                        return reply_text, suggestions, rem_cal, rem_pro, "openrouter_ai"
            except Exception:
                continue

    # 2. Secondary: Direct Gemini
    if settings.gemini_api_key:
        url = (
            f"https://generativelanguage.googleapis.com/v1beta/models/"
            f"{settings.gemini_model}:generateContent?key={settings.gemini_api_key}"
        )
        try:
            async with httpx.AsyncClient(timeout=20.0) as client:
                resp = await client.post(
                    url,
                    json={"contents": [{"parts": [{"text": f"{system_prompt}\n\nCâu hỏi: {message}"}]}]},
                )
                resp.raise_for_status()
                reply_text = resp.json()["candidates"][0]["content"]["parts"][0]["text"].replace("**", "").strip()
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
        return ["Gỏi Cuốn Tôm Thịt (240 kcal)", "Bánh Bèo Chén (220 kcal)"]
    if rem_pro >= 25:
        return ["Phở Bò Tái Nạm (480 kcal · 32g đạm)", "Bún Bò Huế (580 kcal · 36g đạm)", "Gỏi Cuốn Tôm Thịt (240 kcal · 14g đạm)"]
    return ["Bánh Mì Thịt Nguội (420 kcal)", "Bún Thịt Nướng (490 kcal)", "Gỏi Cuốn Tôm Thịt (240 kcal)"]
