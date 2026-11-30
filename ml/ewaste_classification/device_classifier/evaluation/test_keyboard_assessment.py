import ast
from pathlib import Path

APP = Path(__file__).resolve().parents[1] / "app.py"
source = APP.read_text(encoding="utf-8-sig")
tree = ast.parse(source)

function_node = next(
    node for node in tree.body
    if isinstance(node, ast.FunctionDef) and node.name == "assess_device"
)

namespace = {}
exec(compile(ast.Module(body=[function_node], type_ignores=[]), str(APP), "exec"), namespace)
assess_device = namespace["assess_device"]


def base_data(**overrides):
    data = {
        "age": 4,
        "working": True,
        "working_status": "Yes",
        "damage": "None",
        "water": False,
        "repair_cost": None,
        "replacement_cost": None,
        "visual_detections": [],
    }
    data.update(overrides)
    return data


tests = [
    ("Functional keyboard, no AI findings", base_data(), "Reuse / Resale"),
    ("AI detects damaged keys, user reports none", base_data(visual_detections=[{"label": "Dameged-Keys"}]), "Inspection before reuse / resale"),
    ("AI detects damaged keys, minor damage reported", base_data(damage="Minor", visual_detections=[{"label": "Dameged-Keys"}]), "Inspection before reuse / resale"),
    ("Non-functional keyboard with AI findings", base_data(working=False, working_status="No", visual_detections=[{"label": "Dameged-Keys"}]), "Repair / Recycling assessment"),
    ("Non-functional keyboard without AI findings", base_data(working=False, working_status="No"), "Repair / Recycling assessment"),
    ("Severe damage with AI findings", base_data(damage="Severe", visual_detections=[{"label": "Dameged-Keys"}]), "Repair / Resale assessment"),
    ("Moderate damage with AI findings", base_data(damage="Moderate", visual_detections=[{"label": "Dameged-Keys"}]), "Repair / Resale assessment"),
    ("AI returns no findings", base_data(visual_detections=[]), "Reuse / Resale"),
    ("AI model missing / None detections", base_data(visual_detections=None), "Reuse / Resale"),
]

print("\n--- KEYBOARD ASSESSMENT TESTS ---\n")

passed = 0

for name, data, expected in tests:
    try:
        result = assess_device(data)
        actual = result.get("pathway")

        if actual == expected:
            print(f"PASS: {name}")
            passed += 1
        else:
            print(f"FAIL: {name}")
            print(f"  Expected: {expected}")
            print(f"  Actual:   {actual}")

        if data.get("visual_detections"):
            if result.get("visual_findings"):
                print(f"  Visual findings preserved: {result['visual_findings']}")
            else:
                print("  FAIL: Visual findings missing")

    except Exception as exc:
        print(f"ERROR: {name} -> {type(exc).__name__}: {exc}")

print(f"\nResults: {passed}/{len(tests)} passed")
