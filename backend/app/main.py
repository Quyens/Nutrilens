import uuid
from datetime import datetime, timezone
from typing import Dict, List
import httpx
from fastapi import Depends, FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.config import settings
from app.schemas import (
    AIFeedbackRequest,
    AIFeedbackResponse,
    CoachChatRequest,
    CoachChatResponse,
    OODRecognizeRequest,
    OODRecognizeResponse,
    ParseMealTextRequest,
    ParseMealTextResponse,
    WeightLogCreate,
    WeightLogItem,
    WeightLogListResponse,
)
from app.security import check_rate_limit, get_optional_user_id
from app.services.ai_service import generate_coach_reply, recognize_ood_with_gemini
from app.services.nutrition_calculator import (
    compute_bmi,
    compute_bmr_tdee,
    parse_vietnamese_meal_text,
)

app = FastAPI(
    title="NutriLens V2.0 Backend API",
    description="Dedicated FastAPI AI & Nutrition Backend for NutriLens iOS (Hybrid OOD Vision, NutriCoach, Active Learning, Weight & BMI/TDEE).",
    version="2.0.0",
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# In-memory store (acts as local dev cache & test store; mirrors to Supabase when configured)
_FEEDBACK_STORE: List[dict] = []
_WEIGHT_STORE: Dict[str, List[WeightLogItem]] = {}


@app.get("/health", tags=["System"])
def health_check():
    return {
        "status": "ok",
        "service": "nutrilens-backend",
        "version": "2.0.0",
        "gemini_configured": bool(settings.gemini_api_key),
        "supabase_configured": bool(settings.supabase_url and settings.supabase_service_role_key),
    }


@app.post(
    "/api/v1/ai/recognize-ood",
    response_model=OODRecognizeResponse,
    dependencies=[Depends(check_rate_limit)],
    tags=["Hybrid AI Vision"],
)
async def recognize_ood_food(
    payload: OODRecognizeRequest,
    _user_id: str = Depends(get_optional_user_id),
):
    estimate = await recognize_ood_with_gemini(payload.image_base64, payload.hint_label)
    return OODRecognizeResponse(status="ok", result=estimate)


@app.post(
    "/api/v1/ai/parse-meal",
    response_model=ParseMealTextResponse,
    dependencies=[Depends(check_rate_limit)],
    tags=["Hybrid AI Vision"],
)
def parse_meal_text(
    payload: ParseMealTextRequest,
    _user_id: str = Depends(get_optional_user_id),
):
    items = parse_vietnamese_meal_text(payload.text)
    return ParseMealTextResponse(
        status="ok",
        items=items,
        total_calories=round(sum(i.calories for i in items), 1),
        total_protein_grams=round(sum(i.protein_grams for i in items), 1),
        total_carb_grams=round(sum(i.carb_grams for i in items), 1),
        total_fat_grams=round(sum(i.fat_grams for i in items), 1),
    )


@app.post(
    "/api/v1/coach/chat",
    response_model=CoachChatResponse,
    dependencies=[Depends(check_rate_limit)],
    tags=["NutriCoach AI"],
)
async def coach_chat(
    payload: CoachChatRequest,
    _user_id: str = Depends(get_optional_user_id),
):
    reply, suggestions, rem_cal, rem_pro, source = await generate_coach_reply(payload.message, payload.context)
    return CoachChatResponse(
        reply=reply,
        suggested_dishes=suggestions,
        remaining_calories=rem_cal,
        remaining_protein_grams=rem_pro,
        source=source,
    )


@app.post(
    "/api/v1/feedback",
    response_model=AIFeedbackResponse,
    dependencies=[Depends(check_rate_limit)],
    tags=["Active Learning"],
)
async def submit_ai_feedback(
    payload: AIFeedbackRequest,
    user_id: str = Depends(get_optional_user_id),
):
    fb_id = str(uuid.uuid4())
    now = datetime.now(timezone.utc)
    record = {
        "id": fb_id,
        "user_id": None if user_id == "guest" else user_id,
        "predicted_slug": payload.predicted_slug,
        "corrected_slug": payload.corrected_slug,
        "detector_confidence": payload.detector_confidence,
        "classifier_confidence": payload.classifier_confidence,
        "model_version": payload.model_version,
        "notes": payload.notes,
        "created_at": now.isoformat(),
    }
    _FEEDBACK_STORE.append(record)

    stored_supabase = False
    if settings.supabase_url and settings.supabase_service_role_key:
        try:
            async with httpx.AsyncClient(timeout=10.0) as client:
                resp = await client.post(
                    f"{settings.supabase_url.rstrip('/')}/rest/v1/ai_feedback",
                    headers={
                        "apikey": settings.supabase_service_role_key,
                        "Authorization": f"Bearer {settings.supabase_service_role_key}",
                        "Content-Type": "application/json",
                        "Prefer": "return=minimal",
                    },
                    json=record,
                )
                stored_supabase = resp.status_code in (200, 201, 204)
        except Exception:
            stored_supabase = False

    return AIFeedbackResponse(
        id=fb_id,
        status="recorded",
        stored_in_supabase=stored_supabase,
        created_at=now,
    )


@app.post(
    "/api/v1/weights",
    response_model=WeightLogItem,
    dependencies=[Depends(check_rate_limit)],
    tags=["Weight & Body Metrics"],
)
async def log_weight(
    payload: WeightLogCreate,
    user_id: str = Depends(get_optional_user_id),
):
    height = payload.height_cm or 168.0
    bmi, cat = compute_bmi(payload.weight_kg, height)
    bmr, tdee = compute_bmr_tdee(
        payload.weight_kg, height, age=payload.age, sex=payload.sex, activity_factor=payload.activity_factor
    )
    recorded_at = payload.recorded_at or datetime.now(timezone.utc)
    item = WeightLogItem(
        id=str(uuid.uuid4()),
        user_id=user_id,
        weight_kg=round(payload.weight_kg, 2),
        height_cm=height,
        bmi=bmi,
        bmi_category=cat,
        bmr_kcal=bmr,
        tdee_kcal=tdee,
        note=payload.note,
        recorded_at=recorded_at,
    )
    _WEIGHT_STORE.setdefault(user_id, []).append(item)

    # Mirror to Supabase weight_logs table when configured and user is authenticated
    if settings.supabase_url and settings.supabase_service_role_key and user_id != "guest":
        try:
            async with httpx.AsyncClient(timeout=10.0) as client:
                await client.post(
                    f"{settings.supabase_url.rstrip('/')}/rest/v1/weight_logs",
                    headers={
                        "apikey": settings.supabase_service_role_key,
                        "Authorization": f"Bearer {settings.supabase_service_role_key}",
                        "Content-Type": "application/json",
                        "Prefer": "return=minimal",
                    },
                    json={
                        "id": item.id,
                        "user_id": user_id,
                        "weight_kg": item.weight_kg,
                        "height_cm": item.height_cm,
                        "bmi": item.bmi,
                        "note": item.note,
                        "recorded_at": recorded_at.isoformat(),
                    },
                )
        except Exception:
            pass

    return item


@app.get(
    "/api/v1/weights",
    response_model=WeightLogListResponse,
    dependencies=[Depends(check_rate_limit)],
    tags=["Weight & Body Metrics"],
)
def list_weights(user_id: str = Depends(get_optional_user_id)):
    items = sorted(_WEIGHT_STORE.get(user_id, []), key=lambda x: x.recorded_at)
    latest_bmi = items[-1].bmi if items else None
    delta_kg = round(items[-1].weight_kg - items[0].weight_kg, 2) if len(items) >= 2 else 0.0
    return WeightLogListResponse(items=items, latest_bmi=latest_bmi, delta_kg=delta_kg)
