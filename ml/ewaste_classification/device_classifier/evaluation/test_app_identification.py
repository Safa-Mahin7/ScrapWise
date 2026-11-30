import ast
import json
import csv
from pathlib import Path

import numpy as np
import tensorflow as tf
from PIL import Image

BASE = Path(__file__).resolve().parent.parent
APP_PATH = BASE / "app.py"
MODEL_PATH = BASE / "models" / "device_classifier_best.keras"
CLASS_PATH = BASE / "models" / "class_names.json"
TEST_DIR = BASE / "data" / "split" / "test"
OUTPUT_CSV = BASE / "evaluation" / "device_identification_app_test.csv"

with open(CLASS_PATH, "r", encoding="utf-8") as f:
    class_names = json.load(f)

model = tf.keras.models.load_model(MODEL_PATH)

def load_model():
    return model, class_names

source = APP_PATH.read_text(encoding="utf-8-sig")
tree = ast.parse(source)

function_node = next(
    node for node in tree.body
    if isinstance(node, ast.FunctionDef)
    and node.name == "identify_device"
)

function_node.decorator_list = []

module = ast.Module(body=[function_node], type_ignores=[])
namespace = {"np": np, "load_model": load_model}
exec(compile(module, str(APP_PATH), "exec"), namespace)

identify_device = namespace["identify_device"]
rows = []

for actual_class in sorted(class_names):
    class_dir = TEST_DIR / actual_class

    for image_path in sorted(class_dir.iterdir()):
        if image_path.suffix.lower() not in {
            ".jpg", ".jpeg", ".png", ".bmp", ".webp"
        }:
            continue

        try:
            image = Image.open(image_path).convert("RGB")
            predicted, confidence, top3 = identify_device(image)

            rows.append({
                "filename": image_path.name,
                "actual": actual_class,
                "predicted": predicted,
                "confidence": round(confidence, 6),
                "correct": predicted == actual_class,
                "top3": json.dumps(top3)
            })

        except Exception as exc:
            rows.append({
                "filename": image_path.name,
                "actual": actual_class,
                "predicted": "ERROR",
                "confidence": 0.0,
                "correct": False,
                "top3": str(exc)
            })

if not rows:
    raise RuntimeError("No test images were found.")

OUTPUT_CSV.parent.mkdir(parents=True, exist_ok=True)

with open(OUTPUT_CSV, "w", newline="", encoding="utf-8") as f:
    writer = csv.DictWriter(f, fieldnames=rows[0].keys())
    writer.writeheader()
    writer.writerows(rows)

total = len(rows)
correct = sum(row["correct"] for row in rows)
unknown = sum(row["predicted"] == "unknown" for row in rows)
errors = sum(row["predicted"] == "ERROR" for row in rows)

print("\n=== APP IDENTIFICATION TEST ===")
print(f"Total images: {total}")
print(f"Correct: {correct}/{total}")
print(f"Accuracy: {correct / total * 100:.2f}%")
print(f"Unknown predictions: {unknown}")
print(f"Errors: {errors}")

print("\n=== PER-CLASS RESULTS ===")
for device in sorted(class_names):
    subset = [row for row in rows if row["actual"] == device]
    class_correct = sum(row["correct"] for row in subset)
    class_unknown = sum(row["predicted"] == "unknown" for row in subset)
    print(
        f"{device:12s}: {class_correct}/{len(subset)} correct "
        f"| unknown={class_unknown}"
    )

print("\n=== SAMPLE PREDICTIONS ===")
for device in sorted(class_names):
    samples = [row for row in rows if row["actual"] == device][:2]
    for row in samples:
        print(
            f'{row["actual"]:12s} -> {row["predicted"]:12s} '
            f'confidence={row["confidence"]:.4f} '
            f'correct={row["correct"]}'
        )

print(f"\nCSV saved: {OUTPUT_CSV}")
