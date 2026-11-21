import csv
import json
import os

progress_csv = 'reports/phase08_3_review_progress.csv'
fieldnames = [
    'review_id', 'batch_id', 'box_uid', 'split', 'stem', 'image_filename', 
    'box_index', 'original_class_name', 'original_coords', 
    'corrected_class_name', 'corrected_coords', 'is_ambiguous', 
    'flagged_reason', 'provenance_source', 'license_status', 
    'reviewer_id', 'review_timestamp', 'correction_reason', 'final_review_status'
]

if not os.path.exists(progress_csv):
    with open(progress_csv, 'w', encoding='utf-8', newline='') as f:
        writer = csv.DictWriter(f, fieldnames=fieldnames)
        writer.writeheader()
    print(f"Initialized empty progress tracking CSV at {progress_csv}")
else:
    print(f"Progress CSV already exists at {progress_csv}")

# Initialize manifest
manifest_path = 'reports/phase08_3_approved_dataset_manifest.json'

with open('reports/phase08_2_remediated_manifest.json') as f:
    m2 = json.load(f)

with open('NutriLens/AI/Models/FoodClassifier.mlmodelc/metadata.json') as f:
    meta = json.load(f)
canonical_30 = meta[0]['classLabels'] if isinstance(meta, list) else meta['classLabels']

manifest_08_3 = {
    "dataset_name": "NutriLens Vietnamese Multi-Food Detection (Phase 08.3 Human Reviewed Dataset)",
    "version": "0.8.3",
    "created_at": "2026-11-21T13:05:00+07:00",
    "status": "REVIEW_WORKFLOW_READY_HUMAN_REVIEW_PENDING",
    "upstream_pilot_root": "/Users/vanquyen/Documents/dataset/data/phase08_pilot",
    "upstream_remediated_root": "/Users/vanquyen/Documents/dataset/data/phase08_2_remediated",
    "reviewed_dataset_root": "/Users/vanquyen/Documents/dataset/data/phase08_3_reviewed",
    "governance_audit": {
        "total_target_images": 80,
        "total_target_boxes": 252,
        "images_actually_reviewed": 0,
        "boxes_actually_reviewed": 0,
        "approved_boxes": 0,
        "corrected_boxes": 0,
        "rejected_boxes": 0,
        "disputed_boxes": 0,
        "unreviewed_boxes": 252,
        "images_with_approved_usage_rights": 0,
        "license_review_status": "LICENSE-REVIEW PENDING (0 commercial clearances)"
    },
    "canonical_classes": canonical_30,
    "non_canonical_classes": ["bun_cha", "com", "com_rang"],
    "review_progress_log": progress_csv
}

with open(manifest_path, 'w', encoding='utf-8') as f:
    json.dump(manifest_08_3, f, indent=2)

print(f"Initialized manifest at {manifest_path}")

# Ensure directory for phase08_3_reviewed exists
os.makedirs('/Users/vanquyen/Documents/dataset/data/phase08_3_reviewed/images/train', exist_ok=True)
os.makedirs('/Users/vanquyen/Documents/dataset/data/phase08_3_reviewed/images/val', exist_ok=True)
os.makedirs('/Users/vanquyen/Documents/dataset/data/phase08_3_reviewed/images/test', exist_ok=True)
os.makedirs('/Users/vanquyen/Documents/dataset/data/phase08_3_reviewed/labels/train', exist_ok=True)
os.makedirs('/Users/vanquyen/Documents/dataset/data/phase08_3_reviewed/labels/val', exist_ok=True)
os.makedirs('/Users/vanquyen/Documents/dataset/data/phase08_3_reviewed/labels/test', exist_ok=True)
print("Created directory structure for /Users/vanquyen/Documents/dataset/data/phase08_3_reviewed/")
