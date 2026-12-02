-- =============================================================================
-- NutriLens V1.0 — Initial PostgreSQL Schema
-- Migration: 202611300001_initial_schema.sql
-- Reproducible, non-destructive, aligned with NutriLens SwiftData & Domain models
-- =============================================================================

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- -----------------------------------------------------------------------------
-- Utility Trigger: Auto-update updated_at & increment optimistic version
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.handle_updated_at_and_version()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    NEW.updated_at = now();
    IF TG_OP = 'UPDATE' AND (row_to_json(NEW)::jsonb ? 'version') THEN
        NEW.version = COALESCE(OLD.version, 1) + 1;
    END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION public.handle_updated_at_only()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    NEW.updated_at = now();
    RETURN NEW;
END;
$$;

-- -----------------------------------------------------------------------------
-- 1. profiles (1:1 with auth.users, maps AuthUser + UserProfile)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.profiles (
    id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    email text,
    display_name text NOT NULL DEFAULT 'User',
    goal text NOT NULL DEFAULT 'Healthy Eating'
        CHECK (goal IN ('Maintain Weight', 'Weight Loss', 'Muscle Gain', 'Healthy Eating')),
    daily_calorie_target numeric(7,2) NOT NULL DEFAULT 2000.00
        CHECK (daily_calorie_target > 0 AND daily_calorie_target <= 15000),
    daily_protein_target_grams numeric(6,2) NOT NULL DEFAULT 130.00
        CHECK (daily_protein_target_grams >= 0),
    daily_carb_target_grams numeric(6,2) NOT NULL DEFAULT 220.00
        CHECK (daily_carb_target_grams >= 0),
    daily_fat_target_grams numeric(6,2) NOT NULL DEFAULT 65.00
        CHECK (daily_fat_target_grams >= 0),
    is_onboarding_completed boolean NOT NULL DEFAULT false,
    version integer NOT NULL DEFAULT 1,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TRIGGER trg_profiles_updated
    BEFORE UPDATE ON public.profiles
    FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at_and_version();

-- -----------------------------------------------------------------------------
-- 2. user_preferences (maps UserDietaryProfile)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.user_preferences (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id uuid NOT NULL UNIQUE REFERENCES auth.users(id) ON DELETE CASCADE,
    preferred_categories text[] NOT NULL DEFAULT ARRAY['Cơm', 'Món Nước', 'Bún & Mì', 'Canh', 'Món Mặn'],
    disliked_ingredients text[] NOT NULL DEFAULT '{}',
    declared_allergens text[] NOT NULL DEFAULT '{}',
    dietary_preferences text[] NOT NULL DEFAULT ARRAY['vietnamese'],
    version integer NOT NULL DEFAULT 1,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TRIGGER trg_user_preferences_updated
    BEFORE UPDATE ON public.user_preferences
    FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at_and_version();

-- Auto-create profile and preferences when a new Supabase Auth user registers
CREATE OR REPLACE FUNCTION public.handle_new_auth_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    INSERT INTO public.profiles (id, email, display_name)
    VALUES (
        NEW.id,
        NEW.email,
        COALESCE(NULLIF(trim(NEW.raw_user_meta_data->>'display_name'), ''), split_part(COALESCE(NEW.email, 'User'), '@', 1))
    )
    ON CONFLICT (id) DO NOTHING;

    INSERT INTO public.user_preferences (user_id)
    VALUES (NEW.id)
    ON CONFLICT (user_id) DO NOTHING;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
    AFTER INSERT ON auth.users
    FOR EACH ROW EXECUTE FUNCTION public.handle_new_auth_user();

-- -----------------------------------------------------------------------------
-- 3. food_catalog & 4. food_nutrition (System 30+ Vietnamese Food Catalog)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.food_catalog (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    coreml_class_id text NOT NULL UNIQUE,
    name text NOT NULL,
    vietnamese_name text NOT NULL,
    category text NOT NULL DEFAULT 'Món chính',
    is_verified boolean NOT NULL DEFAULT true,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_food_catalog_category ON public.food_catalog(category);

CREATE TRIGGER trg_food_catalog_updated
    BEFORE UPDATE ON public.food_catalog
    FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at_only();

CREATE TABLE IF NOT EXISTS public.food_nutrition (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    food_id uuid NOT NULL UNIQUE REFERENCES public.food_catalog(id) ON DELETE CASCADE,
    serving_size_grams numeric(7,2) NOT NULL CHECK (serving_size_grams > 0),
    serving_unit text NOT NULL DEFAULT 'g',
    calories numeric(8,2) NOT NULL CHECK (calories >= 0),
    protein_grams numeric(7,2) NOT NULL CHECK (protein_grams >= 0),
    carb_grams numeric(7,2) NOT NULL CHECK (carb_grams >= 0),
    fat_grams numeric(7,2) NOT NULL CHECK (fat_grams >= 0),
    fiber_grams numeric(7,2) NOT NULL DEFAULT 0 CHECK (fiber_grams >= 0),
    source_reference text NOT NULL DEFAULT 'Viện Dinh Dưỡng Quốc Gia Việt Nam',
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TRIGGER trg_food_nutrition_updated
    BEFORE UPDATE ON public.food_nutrition
    FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at_only();

-- -----------------------------------------------------------------------------
-- 5. custom_foods (User-created foods, maps CustomFoodSDModel)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.custom_foods (
    id uuid PRIMARY KEY,
    user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    name text NOT NULL,
    category text NOT NULL DEFAULT 'Món chính',
    brand text,
    serving_unit text NOT NULL DEFAULT 'g',
    serving_size_grams numeric(7,2) NOT NULL CHECK (serving_size_grams > 0),
    calories numeric(8,2) NOT NULL CHECK (calories >= 0),
    protein_grams numeric(7,2) NOT NULL CHECK (protein_grams >= 0),
    carb_grams numeric(7,2) NOT NULL CHECK (carb_grams >= 0),
    fat_grams numeric(7,2) NOT NULL CHECK (fat_grams >= 0),
    fiber_grams numeric(7,2) NOT NULL DEFAULT 0 CHECK (fiber_grams >= 0),
    sodium_mg numeric(8,2) CHECK (sodium_mg IS NULL OR sodium_mg >= 0),
    potassium_mg numeric(8,2) CHECK (potassium_mg IS NULL OR potassium_mg >= 0),
    calcium_mg numeric(8,2) CHECK (calcium_mg IS NULL OR calcium_mg >= 0),
    iron_mg numeric(8,2) CHECK (iron_mg IS NULL OR iron_mg >= 0),
    vitamin_a_mcg numeric(8,2) CHECK (vitamin_a_mcg IS NULL OR vitamin_a_mcg >= 0),
    vitamin_c_mg numeric(8,2) CHECK (vitamin_c_mg IS NULL OR vitamin_c_mg >= 0),
    sugar_grams numeric(7,2) CHECK (sugar_grams IS NULL OR sugar_grams >= 0),
    cholesterol_mg numeric(8,2) CHECK (cholesterol_mg IS NULL OR cholesterol_mg >= 0),
    notes text,
    is_favorite boolean NOT NULL DEFAULT false,
    version integer NOT NULL DEFAULT 1,
    deleted_at timestamptz,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_custom_foods_user_updated ON public.custom_foods(user_id, updated_at DESC);

CREATE TRIGGER trg_custom_foods_updated
    BEFORE UPDATE ON public.custom_foods
    FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at_and_version();

-- -----------------------------------------------------------------------------
-- 6. recipes & 7. recipe_ingredients (maps RecipeSDModel & RecipeIngredientSDModel)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.recipes (
    id uuid PRIMARY KEY,
    user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    name text NOT NULL,
    category text NOT NULL DEFAULT 'Món chính',
    servings integer NOT NULL DEFAULT 1 CHECK (servings > 0),
    instructions text,
    notes text,
    is_favorite boolean NOT NULL DEFAULT false,
    version integer NOT NULL DEFAULT 1,
    deleted_at timestamptz,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_recipes_user_updated ON public.recipes(user_id, updated_at DESC);

CREATE TRIGGER trg_recipes_updated
    BEFORE UPDATE ON public.recipes
    FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at_and_version();

CREATE TABLE IF NOT EXISTS public.recipe_ingredients (
    id uuid PRIMARY KEY,
    recipe_id uuid NOT NULL REFERENCES public.recipes(id) ON DELETE CASCADE,
    user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    name text NOT NULL,
    quantity numeric(8,2) NOT NULL CHECK (quantity > 0),
    unit text NOT NULL DEFAULT 'g',
    grams_equivalent numeric(8,2) NOT NULL CHECK (grams_equivalent > 0),
    calories_per_100g numeric(8,2) NOT NULL CHECK (calories_per_100g >= 0),
    protein_per_100g numeric(7,2) NOT NULL CHECK (protein_per_100g >= 0),
    carb_per_100g numeric(7,2) NOT NULL CHECK (carb_per_100g >= 0),
    fat_per_100g numeric(7,2) NOT NULL CHECK (fat_per_100g >= 0),
    fiber_per_100g numeric(7,2) NOT NULL DEFAULT 0 CHECK (fiber_per_100g >= 0),
    source_custom_food_id uuid REFERENCES public.custom_foods(id) ON DELETE SET NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_recipe_ingredients_recipe ON public.recipe_ingredients(recipe_id);

CREATE TRIGGER trg_recipe_ingredients_updated
    BEFORE UPDATE ON public.recipe_ingredients
    FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at_only();

-- -----------------------------------------------------------------------------
-- 8. meals & 9. meal_items (maps MealSDModel & FoodItemSDModel)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.meals (
    id uuid PRIMARY KEY,
    user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    recorded_at timestamptz NOT NULL,
    meal_type text NOT NULL CHECK (meal_type IN ('Breakfast', 'Lunch', 'Dinner', 'Snack', 'breakfast', 'lunch', 'dinner', 'snack')),
    notes text,
    local_image_path text,
    version integer NOT NULL DEFAULT 1,
    deleted_at timestamptz,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_meals_user_recorded ON public.meals(user_id, recorded_at DESC);
CREATE INDEX IF NOT EXISTS idx_meals_user_updated ON public.meals(user_id, updated_at DESC);

CREATE TRIGGER trg_meals_updated
    BEFORE UPDATE ON public.meals
    FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at_and_version();

CREATE TABLE IF NOT EXISTS public.meal_items (
    id uuid PRIMARY KEY,
    meal_id uuid NOT NULL REFERENCES public.meals(id) ON DELETE CASCADE,
    user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    food_catalog_id uuid REFERENCES public.food_catalog(id) ON DELETE SET NULL,
    name text NOT NULL,
    vietnamese_name text NOT NULL,
    confidence numeric(4,3) NOT NULL DEFAULT 1.000 CHECK (confidence >= 0 AND confidence <= 1),
    serving_size_grams numeric(7,2) NOT NULL CHECK (serving_size_grams > 0),
    calories numeric(8,2) NOT NULL CHECK (calories >= 0),
    protein_grams numeric(7,2) NOT NULL CHECK (protein_grams >= 0),
    carb_grams numeric(7,2) NOT NULL CHECK (carb_grams >= 0),
    fat_grams numeric(7,2) NOT NULL CHECK (fat_grams >= 0),
    fiber_grams numeric(7,2) NOT NULL DEFAULT 0 CHECK (fiber_grams >= 0),
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_meal_items_meal ON public.meal_items(meal_id);

CREATE TRIGGER trg_meal_items_updated
    BEFORE UPDATE ON public.meal_items
    FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at_only();

-- -----------------------------------------------------------------------------
-- 10. hydration_records (maps HydrationRecordSDModel)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.hydration_records (
    id uuid PRIMARY KEY,
    user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    recorded_at timestamptz NOT NULL,
    amount_liters numeric(5,3) NOT NULL CHECK (amount_liters > 0 AND amount_liters <= 20),
    notes text,
    version integer NOT NULL DEFAULT 1,
    deleted_at timestamptz,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_hydration_user_recorded ON public.hydration_records(user_id, recorded_at DESC);

CREATE TRIGGER trg_hydration_updated
    BEFORE UPDATE ON public.hydration_records
    FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at_and_version();

-- -----------------------------------------------------------------------------
-- 11. meal_plans & 12. meal_plan_items (maps PlannedMealSDModel & PlannedFoodItemSDModel)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.meal_plans (
    id uuid PRIMARY KEY,
    user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    planned_date date NOT NULL,
    meal_type text NOT NULL CHECK (meal_type IN ('Breakfast', 'Lunch', 'Dinner', 'Snack', 'breakfast', 'lunch', 'dinner', 'snack')),
    status text NOT NULL DEFAULT 'planned' CHECK (status IN ('planned', 'logged', 'skipped')),
    notes text,
    logged_meal_id uuid REFERENCES public.meals(id) ON DELETE SET NULL,
    version integer NOT NULL DEFAULT 1,
    deleted_at timestamptz,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_meal_plans_user_date ON public.meal_plans(user_id, planned_date);

CREATE TRIGGER trg_meal_plans_updated
    BEFORE UPDATE ON public.meal_plans
    FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at_and_version();

CREATE TABLE IF NOT EXISTS public.meal_plan_items (
    id uuid PRIMARY KEY,
    meal_plan_id uuid NOT NULL REFERENCES public.meal_plans(id) ON DELETE CASCADE,
    user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    name text NOT NULL,
    vietnamese_name text NOT NULL,
    serving_size_grams numeric(7,2) NOT NULL CHECK (serving_size_grams > 0),
    calories numeric(8,2) NOT NULL CHECK (calories >= 0),
    protein_grams numeric(7,2) NOT NULL CHECK (protein_grams >= 0),
    carb_grams numeric(7,2) NOT NULL CHECK (carb_grams >= 0),
    fat_grams numeric(7,2) NOT NULL CHECK (fat_grams >= 0),
    fiber_grams numeric(7,2) NOT NULL DEFAULT 0 CHECK (fiber_grams >= 0),
    source_type text NOT NULL DEFAULT 'catalog' CHECK (source_type IN ('catalog', 'customFood', 'recipe', 'packaged')),
    source_id uuid,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_meal_plan_items_plan ON public.meal_plan_items(meal_plan_id);

CREATE TRIGGER trg_meal_plan_items_updated
    BEFORE UPDATE ON public.meal_plan_items
    FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at_only();

-- -----------------------------------------------------------------------------
-- 13. barcode_catalog & 14. packaged_foods
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.barcode_catalog (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    barcode text NOT NULL UNIQUE,
    barcode_type text NOT NULL DEFAULT 'ean13',
    product_name text NOT NULL,
    brand text,
    serving_size_grams numeric(7,2) NOT NULL CHECK (serving_size_grams > 0),
    serving_unit text NOT NULL DEFAULT 'g',
    calories numeric(8,2) NOT NULL CHECK (calories >= 0),
    protein_grams numeric(7,2) NOT NULL CHECK (protein_grams >= 0),
    carb_grams numeric(7,2) NOT NULL CHECK (carb_grams >= 0),
    fat_grams numeric(7,2) NOT NULL CHECK (fat_grams >= 0),
    fiber_grams numeric(7,2) NOT NULL DEFAULT 0 CHECK (fiber_grams >= 0),
    sugar_grams numeric(7,2) CHECK (sugar_grams IS NULL OR sugar_grams >= 0),
    sodium_mg numeric(8,2) CHECK (sodium_mg IS NULL OR sodium_mg >= 0),
    allergens text[] NOT NULL DEFAULT '{}',
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TRIGGER trg_barcode_catalog_updated
    BEFORE UPDATE ON public.barcode_catalog
    FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at_only();

CREATE TABLE IF NOT EXISTS public.packaged_foods (
    id uuid PRIMARY KEY,
    user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    barcode text NOT NULL,
    barcode_type text NOT NULL DEFAULT 'ean13',
    product_name text NOT NULL,
    brand text,
    serving_size_grams numeric(7,2) NOT NULL CHECK (serving_size_grams > 0),
    serving_unit text NOT NULL DEFAULT 'g',
    calories numeric(8,2) NOT NULL CHECK (calories >= 0),
    protein_grams numeric(7,2) NOT NULL CHECK (protein_grams >= 0),
    carb_grams numeric(7,2) NOT NULL CHECK (carb_grams >= 0),
    fat_grams numeric(7,2) NOT NULL CHECK (fat_grams >= 0),
    fiber_grams numeric(7,2) NOT NULL DEFAULT 0 CHECK (fiber_grams >= 0),
    is_favorite boolean NOT NULL DEFAULT false,
    last_scanned_at timestamptz,
    version integer NOT NULL DEFAULT 1,
    deleted_at timestamptz,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE(user_id, barcode)
);

CREATE INDEX IF NOT EXISTS idx_packaged_foods_user ON public.packaged_foods(user_id, updated_at DESC);

CREATE TRIGGER trg_packaged_foods_updated
    BEFORE UPDATE ON public.packaged_foods
    FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at_and_version();

-- -----------------------------------------------------------------------------
-- 15. food_images_metadata & 16. sync_metadata
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.food_images_metadata (
    id uuid PRIMARY KEY,
    user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    meal_id uuid NOT NULL REFERENCES public.meals(id) ON DELETE CASCADE,
    storage_bucket text NOT NULL DEFAULT 'food-images',
    storage_path text NOT NULL UNIQUE,
    mime_type text NOT NULL DEFAULT 'image/jpeg'
        CHECK (mime_type IN ('image/jpeg', 'image/png', 'image/heic')),
    byte_size integer NOT NULL CHECK (byte_size > 0 AND byte_size <= 10485760),
    sha256 text,
    deleted_at timestamptz,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_food_images_user_meal ON public.food_images_metadata(user_id, meal_id);

CREATE TRIGGER trg_food_images_metadata_updated
    BEFORE UPDATE ON public.food_images_metadata
    FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at_only();

CREATE TABLE IF NOT EXISTS public.sync_metadata (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    device_id text NOT NULL,
    entity_type text NOT NULL,
    last_synced_at timestamptz NOT NULL DEFAULT now(),
    last_server_version bigint NOT NULL DEFAULT 0,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE(user_id, device_id, entity_type)
);

CREATE TRIGGER trg_sync_metadata_updated
    BEFORE UPDATE ON public.sync_metadata
    FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at_only();
