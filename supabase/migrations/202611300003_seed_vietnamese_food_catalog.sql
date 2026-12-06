-- =============================================================================
-- NutriLens V1.0 — Vietnamese Food Catalog Seed (Idempotent)
-- Migration: 202611300003_seed_vietnamese_food_catalog.sql
-- Extracted 35 dishes preserving exact Core ML class slugs
-- =============================================================================

WITH inserted_food AS (
    INSERT INTO public.food_catalog (coreml_class_id, name, vietnamese_name, category)
    VALUES ('pho', 'Beef Pho Noodle Soup', 'Phở Bò Tái Nạm', 'Món Nước')
    ON CONFLICT (coreml_class_id) DO UPDATE
        SET name = EXCLUDED.name, vietnamese_name = EXCLUDED.vietnamese_name, category = EXCLUDED.category
    RETURNING id
)
INSERT INTO public.food_nutrition (food_id, serving_size_grams, serving_unit, calories, protein_grams, carb_grams, fat_grams, fiber_grams)
SELECT id, 450, 'g', 480, 32.0, 62.0, 12.0, 3.0 FROM inserted_food
ON CONFLICT (food_id) DO NOTHING;

WITH inserted_food AS (
    INSERT INTO public.food_catalog (coreml_class_id, name, vietnamese_name, category)
    VALUES ('com_tam', 'Broken Rice with Pork Chop', 'Cơm Tấm Sườn Bì Chả', 'Cơm')
    ON CONFLICT (coreml_class_id) DO UPDATE
        SET name = EXCLUDED.name, vietnamese_name = EXCLUDED.vietnamese_name, category = EXCLUDED.category
    RETURNING id
)
INSERT INTO public.food_nutrition (food_id, serving_size_grams, serving_unit, calories, protein_grams, carb_grams, fat_grams, fiber_grams)
SELECT id, 400, 'g', 650, 34.0, 78.0, 22.0, 2.5 FROM inserted_food
ON CONFLICT (food_id) DO NOTHING;

WITH inserted_food AS (
    INSERT INTO public.food_catalog (coreml_class_id, name, vietnamese_name, category)
    VALUES ('bun_bo_hue', 'Spicy Hue Beef Noodle Soup', 'Bún Bò Huế Cay Nồng', 'Món Nước')
    ON CONFLICT (coreml_class_id) DO UPDATE
        SET name = EXCLUDED.name, vietnamese_name = EXCLUDED.vietnamese_name, category = EXCLUDED.category
    RETURNING id
)
INSERT INTO public.food_nutrition (food_id, serving_size_grams, serving_unit, calories, protein_grams, carb_grams, fat_grams, fiber_grams)
SELECT id, 500, 'g', 580, 35.0, 68.0, 18.0, 3.5 FROM inserted_food
ON CONFLICT (food_id) DO NOTHING;

WITH inserted_food AS (
    INSERT INTO public.food_catalog (coreml_class_id, name, vietnamese_name, category)
    VALUES ('banh_mi', 'Vietnamese Baguette Sandwich', 'Bánh Mì Thịt Nguội', 'Bánh Mì')
    ON CONFLICT (coreml_class_id) DO UPDATE
        SET name = EXCLUDED.name, vietnamese_name = EXCLUDED.vietnamese_name, category = EXCLUDED.category
    RETURNING id
)
INSERT INTO public.food_nutrition (food_id, serving_size_grams, serving_unit, calories, protein_grams, carb_grams, fat_grams, fiber_grams)
SELECT id, 200, 'g', 420, 18.0, 52.0, 15.0, 2.5 FROM inserted_food
ON CONFLICT (food_id) DO NOTHING;

WITH inserted_food AS (
    INSERT INTO public.food_catalog (coreml_class_id, name, vietnamese_name, category)
    VALUES ('goi_cuon', 'Fresh Spring Rolls (3 pcs)', 'Gỏi Cuốn Tôm Thịt', 'Khai Vị')
    ON CONFLICT (coreml_class_id) DO UPDATE
        SET name = EXCLUDED.name, vietnamese_name = EXCLUDED.vietnamese_name, category = EXCLUDED.category
    RETURNING id
)
INSERT INTO public.food_nutrition (food_id, serving_size_grams, serving_unit, calories, protein_grams, carb_grams, fat_grams, fiber_grams)
SELECT id, 200, 'g', 240, 14.0, 32.0, 5.0, 2.0 FROM inserted_food
ON CONFLICT (food_id) DO NOTHING;

WITH inserted_food AS (
    INSERT INTO public.food_catalog (coreml_class_id, name, vietnamese_name, category)
    VALUES ('banh_beo', 'Steamed Rice Cakes with Shrimp', 'Bánh Bèo Chén Miền Trung', 'Món Bánh')
    ON CONFLICT (coreml_class_id) DO UPDATE
        SET name = EXCLUDED.name, vietnamese_name = EXCLUDED.vietnamese_name, category = EXCLUDED.category
    RETURNING id
)
INSERT INTO public.food_nutrition (food_id, serving_size_grams, serving_unit, calories, protein_grams, carb_grams, fat_grams, fiber_grams)
SELECT id, 200, 'g', 220, 6.0, 42.0, 3.0, 1.0 FROM inserted_food
ON CONFLICT (food_id) DO NOTHING;

WITH inserted_food AS (
    INSERT INTO public.food_catalog (coreml_class_id, name, vietnamese_name, category)
    VALUES ('banh_bot_loc', 'Tapioca Dumplings with Shrimp & Pork', 'Bánh Bột Lọc Huế', 'Món Bánh')
    ON CONFLICT (coreml_class_id) DO UPDATE
        SET name = EXCLUDED.name, vietnamese_name = EXCLUDED.vietnamese_name, category = EXCLUDED.category
    RETURNING id
)
INSERT INTO public.food_nutrition (food_id, serving_size_grams, serving_unit, calories, protein_grams, carb_grams, fat_grams, fiber_grams)
SELECT id, 180, 'g', 280, 10.0, 45.0, 6.0, 1.0 FROM inserted_food
ON CONFLICT (food_id) DO NOTHING;

WITH inserted_food AS (
    INSERT INTO public.food_catalog (coreml_class_id, name, vietnamese_name, category)
    VALUES ('banh_can', 'Crispy Mini Pancakes with Quail Egg', 'Bánh Căn Trứng Cút Xíu Mại', 'Món Bánh')
    ON CONFLICT (coreml_class_id) DO UPDATE
        SET name = EXCLUDED.name, vietnamese_name = EXCLUDED.vietnamese_name, category = EXCLUDED.category
    RETURNING id
)
INSERT INTO public.food_nutrition (food_id, serving_size_grams, serving_unit, calories, protein_grams, carb_grams, fat_grams, fiber_grams)
SELECT id, 220, 'g', 340, 14.0, 48.0, 10.0, 1.5 FROM inserted_food
ON CONFLICT (food_id) DO NOTHING;

WITH inserted_food AS (
    INSERT INTO public.food_catalog (coreml_class_id, name, vietnamese_name, category)
    VALUES ('banh_canh', 'Thick Noodle Soup with Crab & Pork', 'Bánh Canh Cua Giò Heo', 'Món Nước')
    ON CONFLICT (coreml_class_id) DO UPDATE
        SET name = EXCLUDED.name, vietnamese_name = EXCLUDED.vietnamese_name, category = EXCLUDED.category
    RETURNING id
)
INSERT INTO public.food_nutrition (food_id, serving_size_grams, serving_unit, calories, protein_grams, carb_grams, fat_grams, fiber_grams)
SELECT id, 450, 'g', 460, 28.0, 58.0, 12.0, 2.5 FROM inserted_food
ON CONFLICT (food_id) DO NOTHING;

WITH inserted_food AS (
    INSERT INTO public.food_catalog (coreml_class_id, name, vietnamese_name, category)
    VALUES ('banh_chung', 'Square Sticky Rice Cake with Pork', 'Bánh Chưng Truyền Thống', 'Món Bánh')
    ON CONFLICT (coreml_class_id) DO UPDATE
        SET name = EXCLUDED.name, vietnamese_name = EXCLUDED.vietnamese_name, category = EXCLUDED.category
    RETURNING id
)
INSERT INTO public.food_nutrition (food_id, serving_size_grams, serving_unit, calories, protein_grams, carb_grams, fat_grams, fiber_grams)
SELECT id, 150, 'g', 380, 12.0, 55.0, 13.0, 2.0 FROM inserted_food
ON CONFLICT (food_id) DO NOTHING;

WITH inserted_food AS (
    INSERT INTO public.food_catalog (coreml_class_id, name, vietnamese_name, category)
    VALUES ('banh_cuon', 'Steamed Rolled Rice Pancakes', 'Bánh Cuốn Nóng Chả Lụa', 'Món Bánh')
    ON CONFLICT (coreml_class_id) DO UPDATE
        SET name = EXCLUDED.name, vietnamese_name = EXCLUDED.vietnamese_name, category = EXCLUDED.category
    RETURNING id
)
INSERT INTO public.food_nutrition (food_id, serving_size_grams, serving_unit, calories, protein_grams, carb_grams, fat_grams, fiber_grams)
SELECT id, 250, 'g', 330, 14.0, 48.0, 9.0, 1.5 FROM inserted_food
ON CONFLICT (food_id) DO NOTHING;

WITH inserted_food AS (
    INSERT INTO public.food_catalog (coreml_class_id, name, vietnamese_name, category)
    VALUES ('banh_duc', 'Warm Plain Rice Flan with Minced Pork', 'Bánh Đúc Nóng Thịt Băm', 'Món Bánh')
    ON CONFLICT (coreml_class_id) DO UPDATE
        SET name = EXCLUDED.name, vietnamese_name = EXCLUDED.vietnamese_name, category = EXCLUDED.category
    RETURNING id
)
INSERT INTO public.food_nutrition (food_id, serving_size_grams, serving_unit, calories, protein_grams, carb_grams, fat_grams, fiber_grams)
SELECT id, 300, 'g', 310, 12.0, 45.0, 8.0, 1.5 FROM inserted_food
ON CONFLICT (food_id) DO NOTHING;

WITH inserted_food AS (
    INSERT INTO public.food_catalog (coreml_class_id, name, vietnamese_name, category)
    VALUES ('banh_gio', 'Pyramidal Rice Dough Dumpling with Pork', 'Bánh Giò Nóng Thịt Băm Nấm', 'Món Bánh')
    ON CONFLICT (coreml_class_id) DO UPDATE
        SET name = EXCLUDED.name, vietnamese_name = EXCLUDED.vietnamese_name, category = EXCLUDED.category
    RETURNING id
)
INSERT INTO public.food_nutrition (food_id, serving_size_grams, serving_unit, calories, protein_grams, carb_grams, fat_grams, fiber_grams)
SELECT id, 200, 'g', 360, 15.0, 42.0, 14.0, 1.5 FROM inserted_food
ON CONFLICT (food_id) DO NOTHING;

WITH inserted_food AS (
    INSERT INTO public.food_catalog (coreml_class_id, name, vietnamese_name, category)
    VALUES ('banh_khot', 'Mini Savory Coconut Pancakes', 'Bánh Khọt Vũng Tàu', 'Món Bánh')
    ON CONFLICT (coreml_class_id) DO UPDATE
        SET name = EXCLUDED.name, vietnamese_name = EXCLUDED.vietnamese_name, category = EXCLUDED.category
    RETURNING id
)
INSERT INTO public.food_nutrition (food_id, serving_size_grams, serving_unit, calories, protein_grams, carb_grams, fat_grams, fiber_grams)
SELECT id, 200, 'g', 390, 14.0, 45.0, 17.0, 1.5 FROM inserted_food
ON CONFLICT (food_id) DO NOTHING;

WITH inserted_food AS (
    INSERT INTO public.food_catalog (coreml_class_id, name, vietnamese_name, category)
    VALUES ('banh_pia', 'Pia Pastry with Durian & Salted Egg', 'Bánh Pía Sầu Riêng Trứng Muối', 'Tráng Miệng')
    ON CONFLICT (coreml_class_id) DO UPDATE
        SET name = EXCLUDED.name, vietnamese_name = EXCLUDED.vietnamese_name, category = EXCLUDED.category
    RETURNING id
)
INSERT INTO public.food_nutrition (food_id, serving_size_grams, serving_unit, calories, protein_grams, carb_grams, fat_grams, fiber_grams)
SELECT id, 100, 'g', 410, 7.0, 62.0, 15.0, 2.0 FROM inserted_food
ON CONFLICT (food_id) DO NOTHING;

WITH inserted_food AS (
    INSERT INTO public.food_catalog (coreml_class_id, name, vietnamese_name, category)
    VALUES ('banh_tet', 'Cylindrical Sticky Rice Cake', 'Bánh Tét Miền Tây', 'Món Bánh')
    ON CONFLICT (coreml_class_id) DO UPDATE
        SET name = EXCLUDED.name, vietnamese_name = EXCLUDED.vietnamese_name, category = EXCLUDED.category
    RETURNING id
)
INSERT INTO public.food_nutrition (food_id, serving_size_grams, serving_unit, calories, protein_grams, carb_grams, fat_grams, fiber_grams)
SELECT id, 150, 'g', 370, 11.0, 54.0, 13.0, 2.0 FROM inserted_food
ON CONFLICT (food_id) DO NOTHING;

WITH inserted_food AS (
    INSERT INTO public.food_catalog (coreml_class_id, name, vietnamese_name, category)
    VALUES ('banh_trang_nuong', 'Vietnamese Pizza / Grilled Rice Paper', 'Bánh Tráng Nướng Đà Lạt', 'Món Bánh')
    ON CONFLICT (coreml_class_id) DO UPDATE
        SET name = EXCLUDED.name, vietnamese_name = EXCLUDED.vietnamese_name, category = EXCLUDED.category
    RETURNING id
)
INSERT INTO public.food_nutrition (food_id, serving_size_grams, serving_unit, calories, protein_grams, carb_grams, fat_grams, fiber_grams)
SELECT id, 120, 'g', 290, 9.0, 38.0, 11.0, 1.2 FROM inserted_food
ON CONFLICT (food_id) DO NOTHING;

WITH inserted_food AS (
    INSERT INTO public.food_catalog (coreml_class_id, name, vietnamese_name, category)
    VALUES ('banh_xeo', 'Crispy Vietnamese Pancake', 'Bánh Xèo Miền Tây', 'Món Bánh')
    ON CONFLICT (coreml_class_id) DO UPDATE
        SET name = EXCLUDED.name, vietnamese_name = EXCLUDED.vietnamese_name, category = EXCLUDED.category
    RETURNING id
)
INSERT INTO public.food_nutrition (food_id, serving_size_grams, serving_unit, calories, protein_grams, carb_grams, fat_grams, fiber_grams)
SELECT id, 250, 'g', 430, 16.0, 48.0, 19.0, 3.0 FROM inserted_food
ON CONFLICT (food_id) DO NOTHING;

WITH inserted_food AS (
    INSERT INTO public.food_catalog (coreml_class_id, name, vietnamese_name, category)
    VALUES ('bun_dau_mam_tom', 'Tofu & Pork Noodles with Fermented Shrimp Paste', 'Bún Đậu Mắm Tôm Hà Nội', 'Bún & Mì')
    ON CONFLICT (coreml_class_id) DO UPDATE
        SET name = EXCLUDED.name, vietnamese_name = EXCLUDED.vietnamese_name, category = EXCLUDED.category
    RETURNING id
)
INSERT INTO public.food_nutrition (food_id, serving_size_grams, serving_unit, calories, protein_grams, carb_grams, fat_grams, fiber_grams)
SELECT id, 350, 'g', 540, 30.0, 58.0, 20.0, 3.0 FROM inserted_food
ON CONFLICT (food_id) DO NOTHING;

WITH inserted_food AS (
    INSERT INTO public.food_catalog (coreml_class_id, name, vietnamese_name, category)
    VALUES ('bun_mam', 'Fermented Fish Noodle Soup', 'Bún Mắm Miền Tây Đậm Đà', 'Món Nước')
    ON CONFLICT (coreml_class_id) DO UPDATE
        SET name = EXCLUDED.name, vietnamese_name = EXCLUDED.vietnamese_name, category = EXCLUDED.category
    RETURNING id
)
INSERT INTO public.food_nutrition (food_id, serving_size_grams, serving_unit, calories, protein_grams, carb_grams, fat_grams, fiber_grams)
SELECT id, 480, 'g', 510, 32.0, 64.0, 14.0, 3.0 FROM inserted_food
ON CONFLICT (food_id) DO NOTHING;

WITH inserted_food AS (
    INSERT INTO public.food_catalog (coreml_class_id, name, vietnamese_name, category)
    VALUES ('bun_rieu', 'Crab Paste Noodle Soup', 'Bún Riêu Cua Đồng', 'Món Nước')
    ON CONFLICT (coreml_class_id) DO UPDATE
        SET name = EXCLUDED.name, vietnamese_name = EXCLUDED.vietnamese_name, category = EXCLUDED.category
    RETURNING id
)
INSERT INTO public.food_nutrition (food_id, serving_size_grams, serving_unit, calories, protein_grams, carb_grams, fat_grams, fiber_grams)
SELECT id, 450, 'g', 440, 22.0, 60.0, 13.0, 3.0 FROM inserted_food
ON CONFLICT (food_id) DO NOTHING;

WITH inserted_food AS (
    INSERT INTO public.food_catalog (coreml_class_id, name, vietnamese_name, category)
    VALUES ('bun_thit_nuong', 'Grilled Pork with Rice Vermicelli', 'Bún Thịt Nướng Chả Giò', 'Bún & Mì')
    ON CONFLICT (coreml_class_id) DO UPDATE
        SET name = EXCLUDED.name, vietnamese_name = EXCLUDED.vietnamese_name, category = EXCLUDED.category
    RETURNING id
)
INSERT INTO public.food_nutrition (food_id, serving_size_grams, serving_unit, calories, protein_grams, carb_grams, fat_grams, fiber_grams)
SELECT id, 420, 'g', 530, 26.0, 66.0, 17.0, 3.0 FROM inserted_food
ON CONFLICT (food_id) DO NOTHING;

WITH inserted_food AS (
    INSERT INTO public.food_catalog (coreml_class_id, name, vietnamese_name, category)
    VALUES ('ca_kho_to', 'Caramelized Braised Fish in Clay Pot', 'Cá Kho Tộ Đậm Đà', 'Món Mặn')
    ON CONFLICT (coreml_class_id) DO UPDATE
        SET name = EXCLUDED.name, vietnamese_name = EXCLUDED.vietnamese_name, category = EXCLUDED.category
    RETURNING id
)
INSERT INTO public.food_nutrition (food_id, serving_size_grams, serving_unit, calories, protein_grams, carb_grams, fat_grams, fiber_grams)
SELECT id, 200, 'g', 260, 32.0, 8.0, 10.0, 0.5 FROM inserted_food
ON CONFLICT (food_id) DO NOTHING;

WITH inserted_food AS (
    INSERT INTO public.food_catalog (coreml_class_id, name, vietnamese_name, category)
    VALUES ('canh_chua', 'Sweet & Sour Fish Soup', 'Canh Chua Cá Lóc', 'Canh')
    ON CONFLICT (coreml_class_id) DO UPDATE
        SET name = EXCLUDED.name, vietnamese_name = EXCLUDED.vietnamese_name, category = EXCLUDED.category
    RETURNING id
)
INSERT INTO public.food_nutrition (food_id, serving_size_grams, serving_unit, calories, protein_grams, carb_grams, fat_grams, fiber_grams)
SELECT id, 350, 'g', 180, 20.0, 12.0, 5.0, 3.0 FROM inserted_food
ON CONFLICT (food_id) DO NOTHING;

WITH inserted_food AS (
    INSERT INTO public.food_catalog (coreml_class_id, name, vietnamese_name, category)
    VALUES ('cao_lau', 'Hoi An Cao Lau Pork Noodles', 'Cao Lầu Phố Cổ Hội An', 'Bún & Mì')
    ON CONFLICT (coreml_class_id) DO UPDATE
        SET name = EXCLUDED.name, vietnamese_name = EXCLUDED.vietnamese_name, category = EXCLUDED.category
    RETURNING id
)
INSERT INTO public.food_nutrition (food_id, serving_size_grams, serving_unit, calories, protein_grams, carb_grams, fat_grams, fiber_grams)
SELECT id, 400, 'g', 490, 28.0, 62.0, 13.0, 3.0 FROM inserted_food
ON CONFLICT (food_id) DO NOTHING;

WITH inserted_food AS (
    INSERT INTO public.food_catalog (coreml_class_id, name, vietnamese_name, category)
    VALUES ('chao_long', 'Pork Offal Rice Porridge', 'Cháo Lòng Nóng', 'Món Nước')
    ON CONFLICT (coreml_class_id) DO UPDATE
        SET name = EXCLUDED.name, vietnamese_name = EXCLUDED.vietnamese_name, category = EXCLUDED.category
    RETURNING id
)
INSERT INTO public.food_nutrition (food_id, serving_size_grams, serving_unit, calories, protein_grams, carb_grams, fat_grams, fiber_grams)
SELECT id, 450, 'g', 410, 26.0, 48.0, 12.0, 1.5 FROM inserted_food
ON CONFLICT (food_id) DO NOTHING;

WITH inserted_food AS (
    INSERT INTO public.food_catalog (coreml_class_id, name, vietnamese_name, category)
    VALUES ('hu_tieu', 'Nam Vang Clear Noodle Soup', 'Hủ Tiếu Nam Vang', 'Món Nước')
    ON CONFLICT (coreml_class_id) DO UPDATE
        SET name = EXCLUDED.name, vietnamese_name = EXCLUDED.vietnamese_name, category = EXCLUDED.category
    RETURNING id
)
INSERT INTO public.food_nutrition (food_id, serving_size_grams, serving_unit, calories, protein_grams, carb_grams, fat_grams, fiber_grams)
SELECT id, 450, 'g', 490, 26.0, 64.0, 14.0, 2.5 FROM inserted_food
ON CONFLICT (food_id) DO NOTHING;

WITH inserted_food AS (
    INSERT INTO public.food_catalog (coreml_class_id, name, vietnamese_name, category)
    VALUES ('mi_quang', 'Quang Style Turmeric Noodles', 'Mì Quảng Tôm Thịt', 'Bún & Mì')
    ON CONFLICT (coreml_class_id) DO UPDATE
        SET name = EXCLUDED.name, vietnamese_name = EXCLUDED.vietnamese_name, category = EXCLUDED.category
    RETURNING id
)
INSERT INTO public.food_nutrition (food_id, serving_size_grams, serving_unit, calories, protein_grams, carb_grams, fat_grams, fiber_grams)
SELECT id, 420, 'g', 510, 29.0, 63.0, 15.0, 3.0 FROM inserted_food
ON CONFLICT (food_id) DO NOTHING;

WITH inserted_food AS (
    INSERT INTO public.food_catalog (coreml_class_id, name, vietnamese_name, category)
    VALUES ('nem_chua', 'Fermented Pork Roll', 'Nem Chua Thanh Hóa', 'Khai Vị')
    ON CONFLICT (coreml_class_id) DO UPDATE
        SET name = EXCLUDED.name, vietnamese_name = EXCLUDED.vietnamese_name, category = EXCLUDED.category
    RETURNING id
)
INSERT INTO public.food_nutrition (food_id, serving_size_grams, serving_unit, calories, protein_grams, carb_grams, fat_grams, fiber_grams)
SELECT id, 100, 'g', 140, 22.0, 4.0, 4.0, 0.5 FROM inserted_food
ON CONFLICT (food_id) DO NOTHING;

WITH inserted_food AS (
    INSERT INTO public.food_catalog (coreml_class_id, name, vietnamese_name, category)
    VALUES ('xoi', 'Sticky Rice with Shredded Chicken', 'Xôi Gà Nấm Hương', 'Xôi')
    ON CONFLICT (coreml_class_id) DO UPDATE
        SET name = EXCLUDED.name, vietnamese_name = EXCLUDED.vietnamese_name, category = EXCLUDED.category
    RETURNING id
)
INSERT INTO public.food_nutrition (food_id, serving_size_grams, serving_unit, calories, protein_grams, carb_grams, fat_grams, fiber_grams)
SELECT id, 250, 'g', 510, 24.0, 75.0, 12.0, 2.5 FROM inserted_food
ON CONFLICT (food_id) DO NOTHING;

WITH inserted_food AS (
    INSERT INTO public.food_catalog (coreml_class_id, name, vietnamese_name, category)
    VALUES ('bun_cha', 'Hanoi Grilled Pork Noodles', 'Bún Chả Hà Nội', 'Bún & Mì')
    ON CONFLICT (coreml_class_id) DO UPDATE
        SET name = EXCLUDED.name, vietnamese_name = EXCLUDED.vietnamese_name, category = EXCLUDED.category
    RETURNING id
)
INSERT INTO public.food_nutrition (food_id, serving_size_grams, serving_unit, calories, protein_grams, carb_grams, fat_grams, fiber_grams)
SELECT id, 420, 'g', 520, 28.0, 65.0, 16.0, 3.0 FROM inserted_food
ON CONFLICT (food_id) DO NOTHING;

WITH inserted_food AS (
    INSERT INTO public.food_catalog (coreml_class_id, name, vietnamese_name, category)
    VALUES ('com_ga', 'Hoi An Chicken Rice', 'Cơm Gà Hội An', 'Cơm')
    ON CONFLICT (coreml_class_id) DO UPDATE
        SET name = EXCLUDED.name, vietnamese_name = EXCLUDED.vietnamese_name, category = EXCLUDED.category
    RETURNING id
)
INSERT INTO public.food_nutrition (food_id, serving_size_grams, serving_unit, calories, protein_grams, carb_grams, fat_grams, fiber_grams)
SELECT id, 380, 'g', 560, 30.0, 72.0, 16.0, 2.0 FROM inserted_food
ON CONFLICT (food_id) DO NOTHING;

WITH inserted_food AS (
    INSERT INTO public.food_catalog (coreml_class_id, name, vietnamese_name, category)
    VALUES ('cha_gio', 'Crispy Fried Egg Rolls (4 pcs)', 'Chả Giò Rế Tôm Thịt', 'Khai Vị')
    ON CONFLICT (coreml_class_id) DO UPDATE
        SET name = EXCLUDED.name, vietnamese_name = EXCLUDED.vietnamese_name, category = EXCLUDED.category
    RETURNING id
)
INSERT INTO public.food_nutrition (food_id, serving_size_grams, serving_unit, calories, protein_grams, carb_grams, fat_grams, fiber_grams)
SELECT id, 150, 'g', 360, 12.0, 30.0, 21.0, 1.5 FROM inserted_food
ON CONFLICT (food_id) DO NOTHING;

WITH inserted_food AS (
    INSERT INTO public.food_catalog (coreml_class_id, name, vietnamese_name, category)
    VALUES ('bo_kho', 'Braised Beef Stew with Bread', 'Bò Kho Bánh Mì', 'Món Nước')
    ON CONFLICT (coreml_class_id) DO UPDATE
        SET name = EXCLUDED.name, vietnamese_name = EXCLUDED.vietnamese_name, category = EXCLUDED.category
    RETURNING id
)
INSERT INTO public.food_nutrition (food_id, serving_size_grams, serving_unit, calories, protein_grams, carb_grams, fat_grams, fiber_grams)
SELECT id, 400, 'g', 540, 32.0, 56.0, 20.0, 4.0 FROM inserted_food
ON CONFLICT (food_id) DO NOTHING;

WITH inserted_food AS (
    INSERT INTO public.food_catalog (coreml_class_id, name, vietnamese_name, category)
    VALUES ('che_dau_do', 'Red Bean Sweet Soup with Coconut', 'Chè Đậu Đỏ Nước Cốt Dừa', 'Tráng Miệng')
    ON CONFLICT (coreml_class_id) DO UPDATE
        SET name = EXCLUDED.name, vietnamese_name = EXCLUDED.vietnamese_name, category = EXCLUDED.category
    RETURNING id
)
INSERT INTO public.food_nutrition (food_id, serving_size_grams, serving_unit, calories, protein_grams, carb_grams, fat_grams, fiber_grams)
SELECT id, 200, 'g', 260, 7.0, 52.0, 3.0, 4.0 FROM inserted_food
ON CONFLICT (food_id) DO NOTHING;

