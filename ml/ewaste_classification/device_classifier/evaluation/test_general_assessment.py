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
    ("Working, no damage", base_data(), "Reuse / Resale"),
    ("Working, minor damage", base_data(damage="Minor"), "Reuse / Resale"),
    ("Working, severe damage", base_data(damage="Severe"), "Repair / Resale assessment"),
    ("Non-functional, no cost estimate", base_data(working=False, working_status="No"), "Repair / Recycling assessment"),
    ("Water damage", base_data(water=True), "Professional inspection"),
    ("Water exposure unknown", base_data(water="Unknown"), "Professional inspection"),
    ("No water exposure", base_data(water=False), "Reuse / Resale"),
    ("Repair cost 40%", base_data(working=False, working_status="No", repair_cost=4000, replacement_cost=10000), "Repair"),
    ("Repair cost 60%", base_data(working=False, working_status="No", repair_cost=6000, replacement_cost=10000), "Recycling assessment"),
    ("Repair cost 50%", base_data(working=False, working_status="No", repair_cost=5000, replacement_cost=10000), "Repair or resale assessment"),
    ("Old non-functional device, cheap repair", base_data(age=8, working=False, working_status="No", repair_cost=2000, replacement_cost=10000), "Repair / Recycling assessment"),
    ("AI detects damage despite user reporting none", base_data(visual_detections=[{"label": "screen_damage"}]), "Inspection before reuse / resale"),
]

print("\n--- GENERAL ASSESSMENT TESTS ---\n")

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
    except Exception as exc:
        print(f"ERROR: {name} -> {type(exc).__name__}: {exc}")

print(f"\nResults: {passed}/{len(tests)} passed")
