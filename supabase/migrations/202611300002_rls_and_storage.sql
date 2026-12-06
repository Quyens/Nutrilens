-- =============================================================================
-- NutriLens V1.0 — Row Level Security (RLS), Private Storage & Secure Views
-- Migration: 202611300002_rls_and_storage.sql
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Enable RLS on ALL public tables
-- -----------------------------------------------------------------------------
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_preferences ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.food_catalog ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.food_nutrition ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.custom_foods ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.recipes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.recipe_ingredients ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.meals ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.meal_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.hydration_records ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.meal_plans ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.meal_plan_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.barcode_catalog ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.packaged_foods ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.food_images_metadata ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.sync_metadata ENABLE ROW LEVEL SECURITY;

-- -----------------------------------------------------------------------------
-- 2. Public Read-Only Catalog Policies
-- -----------------------------------------------------------------------------
CREATE POLICY "food_catalog_public_read"
    ON public.food_catalog FOR SELECT
    TO anon, authenticated
    USING (true);

CREATE POLICY "food_nutrition_public_read"
    ON public.food_nutrition FOR SELECT
    TO anon, authenticated
    USING (true);

CREATE POLICY "barcode_catalog_public_read"
    ON public.barcode_catalog FOR SELECT
    TO anon, authenticated
    USING (true);

-- -----------------------------------------------------------------------------
-- 3. profiles (id = auth.uid())
-- -----------------------------------------------------------------------------
CREATE POLICY "profiles_select_own"
    ON public.profiles FOR SELECT
    TO authenticated
    USING (id = auth.uid());

CREATE POLICY "profiles_insert_own"
    ON public.profiles FOR INSERT
    TO authenticated
    WITH CHECK (id = auth.uid());

CREATE POLICY "profiles_update_own"
    ON public.profiles FOR UPDATE
    TO authenticated
    USING (id = auth.uid())
    WITH CHECK (id = auth.uid());

CREATE POLICY "profiles_delete_own"
    ON public.profiles FOR DELETE
    TO authenticated
    USING (id = auth.uid());

-- -----------------------------------------------------------------------------
-- 4. Helper Macro-Pattern: Strict user_id = auth.uid() Policies
--    Every private user-owned table checks USING (user_id = auth.uid())
--    and WITH CHECK (user_id = auth.uid()) to prevent ownership tampering.
-- -----------------------------------------------------------------------------

-- user_preferences
CREATE POLICY "user_preferences_select_own" ON public.user_preferences FOR SELECT TO authenticated USING (user_id = auth.uid());
CREATE POLICY "user_preferences_insert_own" ON public.user_preferences FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
CREATE POLICY "user_preferences_update_own" ON public.user_preferences FOR UPDATE TO authenticated USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());
CREATE POLICY "user_preferences_delete_own" ON public.user_preferences FOR DELETE TO authenticated USING (user_id = auth.uid());

-- custom_foods
CREATE POLICY "custom_foods_select_own" ON public.custom_foods FOR SELECT TO authenticated USING (user_id = auth.uid());
CREATE POLICY "custom_foods_insert_own" ON public.custom_foods FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
CREATE POLICY "custom_foods_update_own" ON public.custom_foods FOR UPDATE TO authenticated USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());
CREATE POLICY "custom_foods_delete_own" ON public.custom_foods FOR DELETE TO authenticated USING (user_id = auth.uid());

-- recipes
CREATE POLICY "recipes_select_own" ON public.recipes FOR SELECT TO authenticated USING (user_id = auth.uid());
CREATE POLICY "recipes_insert_own" ON public.recipes FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
CREATE POLICY "recipes_update_own" ON public.recipes FOR UPDATE TO authenticated USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());
CREATE POLICY "recipes_delete_own" ON public.recipes FOR DELETE TO authenticated USING (user_id = auth.uid());

-- recipe_ingredients (must own both ingredient user_id and parent recipe)
CREATE POLICY "recipe_ingredients_select_own" ON public.recipe_ingredients FOR SELECT TO authenticated
    USING (user_id = auth.uid());
CREATE POLICY "recipe_ingredients_insert_own" ON public.recipe_ingredients FOR INSERT TO authenticated
    WITH CHECK (
        user_id = auth.uid()
        AND EXISTS (SELECT 1 FROM public.recipes r WHERE r.id = recipe_id AND r.user_id = auth.uid())
    );
CREATE POLICY "recipe_ingredients_update_own" ON public.recipe_ingredients FOR UPDATE TO authenticated
    USING (user_id = auth.uid())
    WITH CHECK (
        user_id = auth.uid()
        AND EXISTS (SELECT 1 FROM public.recipes r WHERE r.id = recipe_id AND r.user_id = auth.uid())
    );
CREATE POLICY "recipe_ingredients_delete_own" ON public.recipe_ingredients FOR DELETE TO authenticated
    USING (user_id = auth.uid());

-- meals
CREATE POLICY "meals_select_own" ON public.meals FOR SELECT TO authenticated USING (user_id = auth.uid());
CREATE POLICY "meals_insert_own" ON public.meals FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
CREATE POLICY "meals_update_own" ON public.meals FOR UPDATE TO authenticated USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());
CREATE POLICY "meals_delete_own" ON public.meals FOR DELETE TO authenticated USING (user_id = auth.uid());

-- meal_items (must own both item user_id and parent meal)
CREATE POLICY "meal_items_select_own" ON public.meal_items FOR SELECT TO authenticated
    USING (user_id = auth.uid());
CREATE POLICY "meal_items_insert_own" ON public.meal_items FOR INSERT TO authenticated
    WITH CHECK (
        user_id = auth.uid()
        AND EXISTS (SELECT 1 FROM public.meals m WHERE m.id = meal_id AND m.user_id = auth.uid())
    );
CREATE POLICY "meal_items_update_own" ON public.meal_items FOR UPDATE TO authenticated
    USING (user_id = auth.uid())
    WITH CHECK (
        user_id = auth.uid()
        AND EXISTS (SELECT 1 FROM public.meals m WHERE m.id = meal_id AND m.user_id = auth.uid())
    );
CREATE POLICY "meal_items_delete_own" ON public.meal_items FOR DELETE TO authenticated
    USING (user_id = auth.uid());

-- hydration_records
CREATE POLICY "hydration_select_own" ON public.hydration_records FOR SELECT TO authenticated USING (user_id = auth.uid());
CREATE POLICY "hydration_insert_own" ON public.hydration_records FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
CREATE POLICY "hydration_update_own" ON public.hydration_records FOR UPDATE TO authenticated USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());
CREATE POLICY "hydration_delete_own" ON public.hydration_records FOR DELETE TO authenticated USING (user_id = auth.uid());

-- meal_plans
CREATE POLICY "meal_plans_select_own" ON public.meal_plans FOR SELECT TO authenticated USING (user_id = auth.uid());
CREATE POLICY "meal_plans_insert_own" ON public.meal_plans FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
CREATE POLICY "meal_plans_update_own" ON public.meal_plans FOR UPDATE TO authenticated USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());
CREATE POLICY "meal_plans_delete_own" ON public.meal_plans FOR DELETE TO authenticated USING (user_id = auth.uid());

-- meal_plan_items (must own both item user_id and parent meal_plan)
CREATE POLICY "meal_plan_items_select_own" ON public.meal_plan_items FOR SELECT TO authenticated
    USING (user_id = auth.uid());
CREATE POLICY "meal_plan_items_insert_own" ON public.meal_plan_items FOR INSERT TO authenticated
    WITH CHECK (
        user_id = auth.uid()
        AND EXISTS (SELECT 1 FROM public.meal_plans p WHERE p.id = meal_plan_id AND p.user_id = auth.uid())
    );
CREATE POLICY "meal_plan_items_update_own" ON public.meal_plan_items FOR UPDATE TO authenticated
    USING (user_id = auth.uid())
    WITH CHECK (
        user_id = auth.uid()
        AND EXISTS (SELECT 1 FROM public.meal_plans p WHERE p.id = meal_plan_id AND p.user_id = auth.uid())
    );
CREATE POLICY "meal_plan_items_delete_own" ON public.meal_plan_items FOR DELETE TO authenticated
    USING (user_id = auth.uid());

-- packaged_foods
CREATE POLICY "packaged_foods_select_own" ON public.packaged_foods FOR SELECT TO authenticated USING (user_id = auth.uid());
CREATE POLICY "packaged_foods_insert_own" ON public.packaged_foods FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
CREATE POLICY "packaged_foods_update_own" ON public.packaged_foods FOR UPDATE TO authenticated USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());
CREATE POLICY "packaged_foods_delete_own" ON public.packaged_foods FOR DELETE TO authenticated USING (user_id = auth.uid());

-- food_images_metadata
CREATE POLICY "food_images_select_own" ON public.food_images_metadata FOR SELECT TO authenticated USING (user_id = auth.uid());
CREATE POLICY "food_images_insert_own" ON public.food_images_metadata FOR INSERT TO authenticated
    WITH CHECK (
        user_id = auth.uid()
        AND EXISTS (SELECT 1 FROM public.meals m WHERE m.id = meal_id AND m.user_id = auth.uid())
    );
CREATE POLICY "food_images_update_own" ON public.food_images_metadata FOR UPDATE TO authenticated
    USING (user_id = auth.uid())
    WITH CHECK (user_id = auth.uid());
CREATE POLICY "food_images_delete_own" ON public.food_images_metadata FOR DELETE TO authenticated USING (user_id = auth.uid());

-- sync_metadata
CREATE POLICY "sync_metadata_select_own" ON public.sync_metadata FOR SELECT TO authenticated USING (user_id = auth.uid());
CREATE POLICY "sync_metadata_insert_own" ON public.sync_metadata FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
CREATE POLICY "sync_metadata_update_own" ON public.sync_metadata FOR UPDATE TO authenticated USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());
CREATE POLICY "sync_metadata_delete_own" ON public.sync_metadata FOR DELETE TO authenticated USING (user_id = auth.uid());

-- -----------------------------------------------------------------------------
-- 5. Private Storage Bucket: food-images (user_id/meal_id/image_id)
-- -----------------------------------------------------------------------------
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
    'food-images',
    'food-images',
    false,
    10485760,
    ARRAY['image/jpeg', 'image/png', 'image/heic']
)
ON CONFLICT (id) DO UPDATE
SET public = false,
    file_size_limit = 10485760,
    allowed_mime_types = ARRAY['image/jpeg', 'image/png', 'image/heic'];

CREATE POLICY "food_images_bucket_select_own"
    ON storage.objects FOR SELECT
    TO authenticated
    USING (
        bucket_id = 'food-images'
        AND (storage.foldername(name))[1] = auth.uid()::text
    );

CREATE POLICY "food_images_bucket_insert_own"
    ON storage.objects FOR INSERT
    TO authenticated
    WITH CHECK (
        bucket_id = 'food-images'
        AND (storage.foldername(name))[1] = auth.uid()::text
    );

CREATE POLICY "food_images_bucket_update_own"
    ON storage.objects FOR UPDATE
    TO authenticated
    USING (
        bucket_id = 'food-images'
        AND (storage.foldername(name))[1] = auth.uid()::text
    )
    WITH CHECK (
        bucket_id = 'food-images'
        AND (storage.foldername(name))[1] = auth.uid()::text
    );

CREATE POLICY "food_images_bucket_delete_own"
    ON storage.objects FOR DELETE
    TO authenticated
    USING (
        bucket_id = 'food-images'
        AND (storage.foldername(name))[1] = auth.uid()::text
    );

-- -----------------------------------------------------------------------------
-- 6. Secure Daily Nutrition Summary View (uses security_invoker = true)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW public.daily_nutrition_summary
WITH (security_invoker = true)
AS
SELECT
    m.user_id,
    date_trunc('day', m.recorded_at AT TIME ZONE 'UTC')::date AS summary_date,
    COUNT(DISTINCT m.id) AS meal_count,
    COALESCE(SUM(mi.calories), 0)::numeric(10,2) AS total_calories,
    COALESCE(SUM(mi.protein_grams), 0)::numeric(10,2) AS total_protein_grams,
    COALESCE(SUM(mi.carb_grams), 0)::numeric(10,2) AS total_carb_grams,
    COALESCE(SUM(mi.fat_grams), 0)::numeric(10,2) AS total_fat_grams,
    COALESCE(SUM(mi.fiber_grams), 0)::numeric(10,2) AS total_fiber_grams
FROM public.meals m
LEFT JOIN public.meal_items mi ON mi.meal_id = m.id
WHERE m.deleted_at IS NULL
GROUP BY m.user_id, date_trunc('day', m.recorded_at AT TIME ZONE 'UTC')::date;
