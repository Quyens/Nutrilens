import os
import csv
import json
import shutil

pilot_root = '/Users/vanquyen/Documents/dataset/data/phase08_pilot'
remediated_root = '/Users/vanquyen/Documents/dataset/data/phase08_2_remediated'

# 1. Load canonical classes
with open('NutriLens/AI/Models/FoodClassifier.mlmodelc/metadata.json') as f:
    meta = json.load(f)
canonical_30 = meta[0]['classLabels'] if isinstance(meta, list) else meta['classLabels']

with open('reports/phase08_pilot_manifest.json') as f:
    pilot_manifest = json.load(f)
pilot_classes = pilot_manifest['classes']

# 2. Read existing review queue
with open('reports/nutrilens_phase08_1_annotation_review_queue.csv', 'r', encoding='utf-8') as f:
    reader = csv.DictReader(f)
    all_queue = list(reader)

high_items = [r for r in all_queue if r['review_priority'] == 'HIGH']
print(f"Loaded {len(high_items)} HIGH-priority items out of {len(all_queue)} total items.")

# 3. Categorize into Batches
# Batch 1: Border overflow (4 boxes)
# Batch 2: Duplicate Overlaps (6 boxes)
# Batch 3: Tiny boxes (9 boxes)
# Batch 4..7: chao_long multi-box (171 - border/tiny = 165 boxes -> 4 batches)
# Batch 8: other dishes multi-box (68 boxes)

batch1 = []
batch2 = []
batch3 = []
batch_chao_long = []
batch_other_multibox = []

for item in high_items:
    reason = item['flagged_reason']
    cname = item['class_name']
    if reason == 'EXCEEDS_IMAGE_BORDER':
        batch1.append(item)
    elif 'DUPLICATE_OVERLAP' in reason:
        batch2.append(item)
    elif reason == 'TINY_BOX':
        batch3.append(item)
    elif cname == 'chao_long':
        batch_chao_long.append(item)
    else:
        batch_other_multibox.append(item)

print(f"Batch 1 (Border Overflow): {len(batch1)}")
print(f"Batch 2 (Duplicates): {len(batch2)}")
print(f"Batch 3 (Tiny Boxes): {len(batch3)}")
print(f"Cháo Lòng Multi-box: {len(batch_chao_long)}")
print(f"Other Multi-box: {len(batch_other_multibox)}")

# Split cháo lòng into 4 batches (~41-42 each)
chao_chunks = []
chunk_size = 42
for i in range(0, len(batch_chao_long), chunk_size):
    chao_chunks.append(batch_chao_long[i:i+chunk_size])

batches_dict = {
    "BATCH_01_BORDER_OVERFLOW": (batch1, "Coordinate clamping on image borders"),
    "BATCH_02_DUPLICATE_OVERLAPS": (batch2, "Prune redundant overlapping detections (IoU > 0.85)"),
    "BATCH_03_TINY_BOXES": (batch3, "Filter degenerate boxes (< 2% image dimension)"),
    "BATCH_04_CHAO_LONG_PART1": (chao_chunks[0], "Multi-box dining scenes: verify offal dishes vs main congee bowl"),
    "BATCH_05_CHAO_LONG_PART2": (chao_chunks[1], "Multi-box dining scenes: verify offal dishes vs main congee bowl"),
    "BATCH_06_CHAO_LONG_PART3": (chao_chunks[2], "Multi-box dining scenes: verify offal dishes vs main congee bowl"),
    "BATCH_07_CHAO_LONG_PART4": (chao_chunks[3], "Multi-box dining scenes: verify offal dishes vs main congee bowl"),
    "BATCH_08_OTHER_MULTI_DISH": (batch_other_multibox, "Multi-dish dining scenes (Banh mi, Bun dau, Pho, Xoi, Com tam, Bun cha)"),
}

# 4. Prepare phase08_2_human_review_queue.csv
output_rows = []
box_counter = 1

for b_id, (items, b_desc) in batches_dict.items():
    for it in items:
        uid = f"PH08_BOX_{box_counter:04d}"
        box_counter += 1
        
        split = it['split']
        fn = it['image_filename']
        stem = it['stem']
        b_idx = int(it['box_index'])
        cid = int(it['class_id'])
        cname = it['class_name']
        xc = float(it['x_center'])
        yc = float(it['y_center'])
        w = float(it['width'])
        h = float(it['height'])
        reason = it['flagged_reason']
        
        # Determine canonical class alignment
        canonical_target = cname if cname in canonical_30 else f"NON_CANONICAL_{cname}"
        
        # Calculate AI Proposed action & suggestion
        ai_action = ""
        ai_suggestion = ""
        
        if reason == 'EXCEEDS_IMAGE_BORDER':
            ai_action = "CLAMP_TO_BORDER"
            xmin = max(0.0, xc - w / 2.0)
            xmax = min(1.0, xc + w / 2.0)
            ymin = max(0.0, yc - h / 2.0)
            ymax = min(1.0, yc + h / 2.0)
            new_w = xmax - xmin
            new_h = ymax - ymin
            new_xc = xmin + new_w / 2.0
            new_yc = ymin + new_h / 2.0
            ai_suggestion = f"Clamp coords: xc={new_xc:.4f}, yc={new_yc:.4f}, w={new_w:.4f}, h={new_h:.4f}"
            
        elif 'DUPLICATE_OVERLAP' in reason:
            ai_action = "REJECT_DUPLICATE_CANDIDATE"
            if 'BOX_1' in reason:
                ai_suggestion = "Keep Box 0 (tighter contour); propose rejection of Box 1"
            else:
                ai_suggestion = "Redundant twin box; propose rejection of duplicate"
                
        elif reason == 'TINY_BOX':
            ai_action = "REJECT_DEGENERATE_BOX"
            ai_suggestion = f"Dimension {w:.4f}x{h:.4f} < 0.02 is noise artifact; propose deletion"
            
        else: # Multi-box scene
            ai_action = "VERIFY_BOUNDARIES_AND_DECOMPOSITION"
            if cname == 'chao_long':
                ai_suggestion = "Verify whether box covers full congee bowl or companion plate of offal/herbs/bread"
            elif cname == 'bun_dau_mam_tom':
                ai_suggestion = "Verify whether box covers individual ingredient or entire round bamboo platter"
            elif cname == 'bun_cha':
                ai_suggestion = "Note: non-canonical class. Verify whether box covers pork dipping broth, noodles or herbs"
            else:
                ai_suggestion = "Verify tight bounding box enclosing only edible food portions on table"

        row = {
            "batch_id": b_id,
            "box_uid": uid,
            "split": split,
            "stem": stem,
            "image_filename": fn,
            "box_index": b_idx,
            "current_class_id": cid,
            "current_class_name": cname,
            "canonical_class_name": canonical_target,
            "x_center": f"{xc:.4f}",
            "y_center": f"{yc:.4f}",
            "width": f"{w:.4f}",
            "height": f"{h:.4f}",
            "review_priority": "HIGH",
            "flagged_reason": reason,
            "provenance_source": "Roboflow export nckh-26hmp/food-detect-t8crb; 30VNFoods scrape",
            "license_status": "LICENSE-REVIEW PENDING",
            "ai_proposed_action": ai_action,
            "ai_suggested_correction": ai_suggestion,
            "human_reviewer_id": "PENDING",
            "review_timestamp": "PENDING",
            "review_status": "AI_SUGGESTION_PENDING_HUMAN_CONFIRMATION"
        }
        output_rows.append(row)

# Write reports/phase08_2_human_review_queue.csv
csv_out = 'reports/phase08_2_human_review_queue.csv'
fieldnames = list(output_rows[0].keys())
with open(csv_out, 'w', encoding='utf-8', newline='') as f:
    writer = csv.DictWriter(f, fieldnames=fieldnames)
    writer.writeheader()
    writer.writerows(output_rows)

print(f"Successfully wrote {len(output_rows)} rows to {csv_out}")

# 5. Build Label Studio JSON Tasks
tasks_by_img = {}
for r in output_rows:
    fn = r['image_filename']
    if fn not in tasks_by_img:
        tasks_by_img[fn] = {
            "split": r['split'],
            "stem": r['stem'],
            "batch_ids": set(),
            "boxes": []
        }
    tasks_by_img[fn]['batch_ids'].add(r['batch_id'])
    tasks_by_img[fn]['boxes'].append(r)

label_studio_tasks = []
for idx, (fn, data) in enumerate(tasks_by_img.items()):
    results = []
    for b in data['boxes']:
        xc = float(b['x_center'])
        yc = float(b['y_center'])
        w = float(b['width'])
        h = float(b['height'])
        
        # Label Studio percentages
        ls_x = max(0.0, (xc - w / 2.0)) * 100.0
        ls_y = max(0.0, (yc - h / 2.0)) * 100.0
        ls_w = min(100.0 - ls_x, w * 100.0)
        ls_h = min(100.0 - ls_y, h * 100.0)
        
        res = {
            "original_width": 416,
            "original_height": 416,
            "image_rotation": 0,
            "value": {
                "x": round(ls_x, 2),
                "y": round(ls_y, 2),
                "width": round(ls_w, 2),
                "height": round(ls_h, 2),
                "rectanglelabels": [b['current_class_name']]
            },
            "id": b['box_uid'],
            "from_name": "label",
            "to_name": "image",
            "type": "rectanglelabels",
            "meta": {
                "box_index": b['box_index'],
                "ai_proposed_action": b['ai_proposed_action'],
                "ai_suggested_correction": b['ai_suggested_correction'],
                "canonical_class": b['canonical_class_name'],
                "flagged_reason": b['flagged_reason']
            }
        }
        results.append(res)
        
    task = {
        "id": idx + 1,
        "data": {
            "image": f"/data/phase08_pilot/images/{data['split']}/{fn}",
            "filename": fn,
            "split": data['split'],
            "stem": data['stem'],
            "batch_ids": list(data['batch_ids'])
        },
        "predictions": [
            {
                "model_version": "phase08_1_remediation_proposal",
                "result": results
            }
        ],
        "meta": {
            "priority": "HIGH",
            "box_count": len(results),
            "review_status": "AI_SUGGESTION_PENDING_HUMAN_CONFIRMATION"
        }
    }
    label_studio_tasks.append(task)

ls_out = 'reports/label_studio_tasks_phase08_2.json'
with open(ls_out, 'w', encoding='utf-8') as f:
    json.dump(label_studio_tasks, f, indent=2)

print(f"Successfully wrote {len(label_studio_tasks)} Label Studio tasks to {ls_out}")

# 6. Create Versioned Remediated Dataset on Disk
# Directory structure: phase08_2_remediated/{images, labels}/{train, val, test}
os.makedirs(os.path.join(remediated_root, 'images'), exist_ok=True)
os.makedirs(os.path.join(remediated_root, 'labels'), exist_ok=True)

# Define exact boxes to prune or clamp
# Prune duplicates (3 boxes):
# 166_jpg.rf.8c07ea7cac852062590c6fd8cff88d5e.jpg: box 1
# 360_jpg.rf.fd2651b20b46325b3104857049093086.jpg: box 1
# 657_jpg.rf.f9a0f57d936306745a90954c9cae38dd.jpg: box 1
prune_duplicates = {
    ("train", "166_jpg.rf.8c07ea7cac852062590c6fd8cff88d5e", 1),
    ("train", "360_jpg.rf.fd2651b20b46325b3104857049093086", 1),
    ("train", "657_jpg.rf.f9a0f57d936306745a90954c9cae38dd", 1),
}

# Prune tiny boxes (9 boxes):
prune_tiny = {
    ("train", "214_jpg.rf.e1817438a495eb6e4df21ee14f14739a", 1),
    ("train", "268_jpg.rf.08a8606d69dfdde209c2b8e5f2d37c61", 0),
    ("train", "700_jpg.rf.ac17d091aa81e6c4345722ec4420b813", 0),
    ("train", "81_jpg.rf.c7b2d884b95a7b9c7db7e6019ef36d86", 1),
    ("val", "487_jpg.rf.a6dc688329df924329b7e1d8dbc4d9dd", 3),
    ("val", "691_jpg.rf.2b26984214da96757d12d8fa4a3c3c29", 3),
    ("val", "854_jpg.rf.6b9fffb99aa117275bb7ce1fda5d2cce", 0),
    ("val", "990_jpg.rf.79d92ed01b7172af7e6254efa3f19dae", 0),
    ("test", "538_jpg.rf.6903e78990865fb145d101ea0b649658", 1),
}

remediated_stats = {
    "total_images": 400,
    "total_original_boxes": 849,
    "remediated_boxes": 0,
    "border_clamped_boxes": 4,
    "pruned_duplicate_boxes": len(prune_duplicates),
    "pruned_tiny_boxes": len(prune_tiny),
    "splits": {}
}

for split in ['train', 'val', 'test']:
    src_img_dir = os.path.join(pilot_root, 'images', split)
    dst_img_dir = os.path.join(remediated_root, 'images', split)
    src_lbl_dir = os.path.join(pilot_root, 'labels', split)
    dst_lbl_dir = os.path.join(remediated_root, 'labels', split)
    
    os.makedirs(dst_img_dir, exist_ok=True)
    os.makedirs(dst_lbl_dir, exist_ok=True)
    
    split_boxes = 0
    img_files = [f for f in os.listdir(src_img_dir) if f.lower().endswith(('.jpg', '.jpeg', '.png'))]
    
    for fn in img_files:
        stem = os.path.splitext(fn)[0]
        # Symlink or copy image
        src_img = os.path.join(src_img_dir, fn)
        dst_img = os.path.join(dst_img_dir, fn)
        if not os.path.exists(dst_img):
            os.symlink(src_img, dst_img)
            
        src_lbl = os.path.join(src_lbl_dir, stem + '.txt')
        dst_lbl = os.path.join(dst_lbl_dir, stem + '.txt')
        
        if not os.path.exists(src_lbl):
            # empty file
            open(dst_lbl, 'w').close()
            continue
            
        with open(src_lbl, 'r') as f:
            lines = [l.strip() for l in f if l.strip()]
            
        out_lines = []
        for b_idx, line in enumerate(lines):
            parts = line.split()
            cid = int(parts[0])
            xc = float(parts[1])
            yc = float(parts[2])
            w = float(parts[3])
            h = float(parts[4])
            
            # Check if duplicate to prune
            if (split, stem, b_idx) in prune_duplicates:
                continue
            # Check if tiny to prune
            if (split, stem, b_idx) in prune_tiny:
                continue
                
            # Check if border clamp needed
            xmin = max(0.0, xc - w / 2.0)
            xmax = min(1.0, xc + w / 2.0)
            ymin = max(0.0, yc - h / 2.0)
            ymax = min(1.0, yc + h / 2.0)
            new_w = xmax - xmin
            new_h = ymax - ymin
            new_xc = xmin + new_w / 2.0
            new_yc = ymin + new_h / 2.0
            
            out_lines.append(f"{cid} {new_xc:.6f} {new_yc:.6f} {new_w:.6f} {new_h:.6f}")
            split_boxes += 1
            
        with open(dst_lbl, 'w') as f:
            for ol in out_lines:
                f.write(ol + '\n')
                
    remediated_stats['splits'][split] = {
        "images": len(img_files),
        "boxes": split_boxes
    }
    remediated_stats['remediated_boxes'] += split_boxes

print("\n=== REMEDIATED DATASET STATS ===")
print(f"Original boxes: {remediated_stats['total_original_boxes']}")
print(f"Remediated active boxes: {remediated_stats['remediated_boxes']}")
print(f"Pruned duplicates: {remediated_stats['pruned_duplicate_boxes']}")
print(f"Pruned tiny noise: {remediated_stats['pruned_tiny_boxes']}")
print(f"Border clamped: {remediated_stats['border_clamped_boxes']}")
for s, st in remediated_stats['splits'].items():
    print(f"  {s}: {st['images']} images, {st['boxes']} boxes")

# Write manifest
manifest_phase08_2 = {
    "dataset_name": "NutriLens Vietnamese Multi-Food Detection (Phase 08.2 Remediated Proposal)",
    "version": "0.8.2-proposed",
    "created_at": "2026-11-21T12:38:00+07:00",
    "status": "AI_PROPOSED_REMEDIATION_PENDING_HUMAN_CONFIRMATION",
    "upstream_pilot_root": pilot_root,
    "remediated_dataset_root": remediated_root,
    "summary_stats": remediated_stats,
    "classes": pilot_classes,
    "canonical_classes_count": len(canonical_30),
    "pilot_classes_count": len(pilot_classes),
    "missing_canonical_classes_count": len(canonical_30) - 11,
    "review_queue_path": "reports/phase08_2_human_review_queue.csv",
    "label_studio_tasks_path": "reports/label_studio_tasks_phase08_2.json"
}

with open('reports/phase08_2_remediated_manifest.json', 'w', encoding='utf-8') as f:
    json.dump(manifest_phase08_2, f, indent=2)

print("Wrote reports/phase08_2_remediated_manifest.json")
