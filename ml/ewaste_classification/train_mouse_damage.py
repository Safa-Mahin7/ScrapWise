from ultralytics import YOLO
from pathlib import Path

ROOT = Path(__file__).resolve().parent
DATA = ROOT / "damage_datasets" / "mouse" / "error_detect_v4" / "data.yaml"

model = YOLO("yolov8n.pt")

results = model.train(
    data=str(DATA),
    epochs=5,
    patience=8,
    imgsz=640,
    batch=8,
    device="cpu",
    workers=2,
    project=str(ROOT.parent.parent / "runs" / "mouse_detection"),
    name="scrapwise_mouse_v1",
    exist_ok=True,
    plots=True,
    verbose=True
)

print("\nMouse training completed!")
print("Best model:", Path(results.save_dir) / "weights" / "best.pt")
