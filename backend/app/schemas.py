from datetime import datetime
from typing import List, Optional
from pydantic import BaseModel, Field


class NutritionEstimate(BaseModel):
    dish_name: str
    canonical_slug: str
    calories: float = Field(ge=0)
    protein_grams: float = Field(ge=0)
    carb_grams: float = Field(ge=0)
    fat_grams: float = Field(ge=0)
    portion_grams: float = Field(gt=0, default=250.0)
    confidence: float = Field(ge=0.0, le=1.0, default=0.85)
    source: str = "gemini_vision"


class OODRecognizeRequest(BaseModel):
    image_base64: str = Field(..., min_length=16)
    hint_label: Optional[str] = None
    locale: str = "vi"


class OODRecognizeResponse(BaseModel):
    status: str = "ok"
    result: NutritionEstimate


class ParseMealTextRequest(BaseModel):
    text: str = Field(..., min_length=2, max_length=500)


class ParseMealTextResponse(BaseModel):
    status: str = "ok"
    items: List[NutritionEstimate]
    total_calories: float
    total_protein_grams: float
    total_carb_grams: float
    total_fat_grams: float


class CoachContext(BaseModel):
    consumed_calories: float = 0
    target_calories: float = 2000
    consumed_protein_grams: float = 0
    target_protein_grams: float = 100
    consumed_carb_grams: float = 0
    target_carb_grams: float = 250
    consumed_fat_grams: float = 0
    target_fat_grams: float = 65
    water_ml: int = 0
    water_goal_ml: int = 2000
    recent_dishes: List[str] = Field(default_factory=list)


class CoachChatRequest(BaseModel):
    message: str = Field(..., min_length=1, max_length=1000)
    context: CoachContext = Field(default_factory=CoachContext)


class CoachChatResponse(BaseModel):
    reply: str
    suggested_dishes: List[str]
    remaining_calories: int
    remaining_protein_grams: int
    source: str = "nutricoach"


class AIFeedbackRequest(BaseModel):
    predicted_slug: str = Field(..., min_length=1)
    corrected_slug: str = Field(..., min_length=1)
    detector_confidence: float = Field(ge=0.0, le=1.0, default=0.0)
    classifier_confidence: float = Field(ge=0.0, le=1.0, default=0.0)
    model_version: str = "detector_v2_sahi"
    notes: Optional[str] = None


class AIFeedbackResponse(BaseModel):
    id: str
    status: str = "recorded"
    stored_in_supabase: bool = False
    created_at: datetime


class WeightLogCreate(BaseModel):
    weight_kg: float = Field(..., gt=20.0, lt=300.0)
    height_cm: Optional[float] = Field(default=168.0, gt=80.0, lt=250.0)
    age: int = Field(default=22, ge=10, le=110)
    sex: str = Field(default="male", pattern="^(male|female)$")
    activity_factor: float = Field(default=1.55, ge=1.2, le=1.9)
    note: Optional[str] = None
    recorded_at: Optional[datetime] = None


class WeightLogItem(BaseModel):
    id: str
    user_id: str
    weight_kg: float
    height_cm: Optional[float]
    bmi: float
    bmi_category: str
    bmr_kcal: int
    tdee_kcal: int
    note: Optional[str] = None
    recorded_at: datetime


class WeightLogListResponse(BaseModel):
    items: List[WeightLogItem]
    latest_bmi: Optional[float] = None
    delta_kg: float = 0.0
