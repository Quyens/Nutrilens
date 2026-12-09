-- NutriLens V2.0 Migration: Active Learning (ai_feedback) & Weight Tracking (weight_logs)
-- Includes Row Level Security (RLS) isolated strictly by auth.uid()

-- 1. Active Learning Feedback Table
CREATE TABLE IF NOT EXISTS public.ai_feedback (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    predicted_slug TEXT NOT NULL,
    corrected_slug TEXT NOT NULL,
    detector_confidence DOUBLE PRECISION DEFAULT 0.0,
    classifier_confidence DOUBLE PRECISION DEFAULT 0.0,
    model_version TEXT NOT NULL DEFAULT 'detector_v2_sahi',
    notes TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_ai_feedback_created_at ON public.ai_feedback (created_at DESC);
CREATE INDEX IF NOT EXISTS idx_ai_feedback_slugs ON public.ai_feedback (predicted_slug, corrected_slug);

ALTER TABLE public.ai_feedback ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can insert their own AI feedback"
    ON public.ai_feedback FOR INSERT
    WITH CHECK (auth.uid() = user_id OR user_id IS NULL);

CREATE POLICY "Users can view their own AI feedback"
    ON public.ai_feedback FOR SELECT
    USING (auth.uid() = user_id);

-- 2. Weight & Body Composition Logs Table
CREATE TABLE IF NOT EXISTS public.weight_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    weight_kg DOUBLE PRECISION NOT NULL CHECK (weight_kg > 20 AND weight_kg < 300),
    height_cm DOUBLE PRECISION CHECK (height_cm IS NULL OR (height_cm > 80 AND height_cm < 250)),
    bmi DOUBLE PRECISION,
    note TEXT,
    recorded_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_weight_logs_user_date ON public.weight_logs (user_id, recorded_at DESC);

ALTER TABLE public.weight_logs ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can manage their own weight logs"
    ON public.weight_logs FOR ALL
    USING (auth.uid() = user_id)
    WITH CHECK (auth.uid() = user_id);
