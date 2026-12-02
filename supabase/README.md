# NutriLens Supabase Backend

## Overview
This directory contains the reproducible PostgreSQL schema migrations, Row Level Security (RLS) policies, private storage bucket configuration, and seed data for **NutriLens V1.0**.

## Migrations
1. `migrations/202611300001_initial_schema.sql`:
   - Creates `profiles`, `user_preferences`, `food_catalog`, `food_nutrition`, `custom_foods`, `recipes`, `recipe_ingredients`, `meals`, `meal_items`, `hydration_records`, `meal_plans`, `meal_plan_items`, `barcode_catalog`, `packaged_foods`, `food_images_metadata`, `sync_metadata`.
   - Adds optimistic `version` and `updated_at` triggers, plus `handle_new_auth_user()` trigger to auto-initialize `profiles` and `user_preferences` on registration.
2. `migrations/202611300002_rls_and_storage.sql`:
   - Enables RLS on all 16 tables.
   - Enforces strict `auth.uid()` ownership policies (`SELECT`, `INSERT WITH CHECK`, `UPDATE USING + WITH CHECK`, `DELETE`).
   - Creates private storage bucket `food-images` with `10 MB` limit and `user_id/meal_id/image_id` ownership rules.
   - Creates `daily_nutrition_summary` view with `security_invoker = true`.
3. `migrations/202611300003_seed_vietnamese_food_catalog.sql`:
   - Idempotently seeds all Vietnamese dishes and Core ML class IDs from `VietnameseNutritionDatabase.swift`.

## Deployment Steps
```bash
# 1. Install Supabase CLI (if not installed)
brew install supabase/tap/supabase

# 2. Authenticate and link your Supabase project
supabase login
supabase link --project-ref <YOUR_PROJECT_REF>

# 3. Push migrations to your Supabase PostgreSQL database
supabase db push

# 4. Configure iOS client environment variables
cp .env.example .env
# Edit Info.plist / Xcode Scheme Environment Variables or Info.plist keys:
#   SUPABASE_URL
#   SUPABASE_PUBLISHABLE_KEY
```

## Security Rules
- **NEVER** embed `SUPABASE_SERVICE_ROLE_KEY`, database passwords, or private signing keys inside the iOS app.
- Only use `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` (or anon key) in client builds.
