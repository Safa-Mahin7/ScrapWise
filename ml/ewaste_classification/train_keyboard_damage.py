from ultralytics import YOLO
from pathlib import Path

ROOT = Path(__file__).resolve().parent
DATA = ROOT / "damage_datasets" / "keyboard" / "RSI" / "data.yaml"

model = YOLO("yolov8n.pt")

results = model.train(
    data=str(DATA),
    epochs=5,
    patience=8,
    imgsz=640,
    batch=8,
    device="cpu",
    workers=2,
    project=str(ROOT.parent.parent / "runs" / "keyboard_damage"),
    name="scrapwise_keyboard_v1",
    exist_ok=True,
    plots=True,
    verbose=True
)

print("\nKeyboard training completed!")
print("Best model:", Path(results.save_dir) / "weights" / "best.pt")
