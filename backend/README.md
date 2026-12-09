# NutriLens V2.0 FastAPI Backend

Dedicated Python FastAPI AI & Nutrition service for **NutriLens iOS**, designed to complement Supabase (PostgreSQL 17 + RLS).

## Endpoints
- `GET /health` — Service status & configuration check
- `POST /api/v1/ai/recognize-ood` — Cloud Vision fallback (Gemini Vision) for out-of-distribution dishes beyond 30 Core ML classes
- `POST /api/v1/ai/parse-meal` — Vietnamese natural-language meal parser (`"1 tô phở bò và 1 ly cà phê sữa đá"`)
- `POST /api/v1/coach/chat` — AI NutriCoach macro-gap advisor
- `POST /api/v1/feedback` — Active Learning feedback logger (`ai_feedback` table)
- `GET / POST /api/v1/weights` — Weight tracker with automatic BMI, Mifflin-St Jeor BMR & TDEE

## Run Locally
```bash
cd backend
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
uvicorn app.main:app --reload --port 8000
```
Open Swagger UI at `http://localhost:8000/docs`.

## Run Tests
```bash
pytest -v
```
