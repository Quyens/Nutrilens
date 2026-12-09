from fastapi.testclient import TestClient
from app.main import app

client = TestClient(app)


def test_health_endpoint():
    resp = client.get("/health")
    assert resp.status_code == 200
    body = resp.json()
    assert body["status"] == "ok"
    assert body["version"] == "2.0.0"


def test_parse_vietnamese_meal_text_multi_items():
    resp = client.post(
        "/api/v1/ai/parse-meal",
        json={"text": "1 tô phở bò và 1 ly cà phê sữa đá"},
    )
    assert resp.status_code == 200
    body = resp.json()
    assert len(body["items"]) == 2
    assert body["items"][0]["canonical_slug"] == "pho"
    assert body["items"][1]["canonical_slug"] == "ca_phe_sua_da"
    assert body["total_calories"] == 590.0


def test_recognize_ood_fallback():
    resp = client.post(
        "/api/v1/ai/recognize-ood",
        json={"image_base64": "aGVsbG9fd29ybGRfZm9vZF9pbWFnZQ==", "hint_label": "tra_sua"},
    )
    assert resp.status_code == 200
    body = resp.json()
    assert body["status"] == "ok"
    assert body["result"]["calories"] > 0
    assert body["result"]["canonical_slug"] == "tra_sua"


def test_nutricoach_chat_macro_gap():
    resp = client.post(
        "/api/v1/coach/chat",
        json={
            "message": "Hôm nay tôi còn thiếu gì?",
            "context": {
                "consumed_calories": 1200,
                "target_calories": 2000,
                "consumed_protein_grams": 55,
                "target_protein_grams": 110,
                "water_ml": 1000,
                "water_goal_ml": 2000,
            },
        },
    )
    assert resp.status_code == 200
    body = resp.json()
    assert body["remaining_calories"] == 800
    assert body["remaining_protein_grams"] == 55
    assert len(body["suggested_dishes"]) >= 2


def test_ai_feedback_active_learning():
    resp = client.post(
        "/api/v1/feedback",
        json={
            "predicted_slug": "bun_bo_hue",
            "corrected_slug": "pho",
            "detector_confidence": 0.88,
            "classifier_confidence": 0.62,
            "model_version": "detector_v2_sahi",
        },
    )
    assert resp.status_code == 200
    body = resp.json()
    assert body["status"] == "recorded"
    assert body["id"]


def test_weight_log_and_bmi_tdee():
    r1 = client.post(
        "/api/v1/weights",
        json={"weight_kg": 68.0, "height_cm": 172.0, "age": 22, "sex": "male"},
    )
    assert r1.status_code == 200
    w1 = r1.json()
    assert 22.5 <= w1["bmi"] <= 23.5
    assert w1["tdee_kcal"] > w1["bmr_kcal"] > 1400

    r2 = client.post(
        "/api/v1/weights",
        json={"weight_kg": 66.5, "height_cm": 172.0, "age": 22, "sex": "male"},
    )
    assert r2.status_code == 200

    r_list = client.get("/api/v1/weights")
    assert r_list.status_code == 200
    data = r_list.json()
    assert len(data["items"]) >= 2
    assert data["delta_kg"] == -1.5
