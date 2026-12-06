-- =============================================================================
-- NutriLens V1.0 — Role Grants for PostgREST (anon & authenticated)
-- Migration: 202611300004_role_grants.sql
-- RLS policies in 202611300002_rls_and_storage.sql enforce row-level ownership.
-- =============================================================================

GRANT USAGE ON SCHEMA public TO anon, authenticated;

-- Public read-only catalog tables
GRANT SELECT ON public.food_catalog, public.food_nutrition, public.barcode_catalog TO anon, authenticated;

-- Private user-owned tables (protected by RLS auth.uid() policies)
GRANT SELECT, INSERT, UPDATE, DELETE ON
    public.profiles,
    public.user_preferences,
    public.custom_foods,
    public.recipes,
    public.recipe_ingredients,
    public.meals,
    public.meal_items,
    public.hydration_records,
    public.meal_plans,
    public.meal_plan_items,
    public.packaged_foods,
    public.food_images_metadata,
    public.sync_metadata
TO authenticated;

GRANT SELECT ON public.daily_nutrition_summary TO authenticated;
