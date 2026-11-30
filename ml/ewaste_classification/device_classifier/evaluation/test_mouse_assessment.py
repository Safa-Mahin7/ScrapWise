import ast
from pathlib import Path

APP = Path(__file__).resolve().parents[1] / "app.py"
tree = ast.parse(APP.read_text(encoding="utf-8-sig"))

node = next(
    n for n in tree.body
    if isinstance(n, ast.FunctionDef) and n.name == "assess_device"
)

ns = {}
exec(compile(ast.Module(body=[node], type_ignores=[]), str(APP), "exec"), ns)
assess = ns["assess_device"]


def mouse(**overrides):
    data = {
        "age": 2,
        "working": True,
        "working_status": "Yes",
        "damage": "None",
        "water": False,
        "repair_cost": None,
        "replacement_cost": None,
        "mouse_clicks": "Both working",
        "mouse_scroll": "Working",
        "mouse_movement": "Smooth",
        "mouse_connection": "Stable",
        "mouse_prediction": "NormalMouse",
        "mouse_confidence": 0.90,
    }
    data.update(overrides)
    return assess(data)


tests = [
    ("Normal AI + all functions OK", {}, "Reuse / Resale"),
    ("Defective AI + all functions OK", {"mouse_prediction": "DefectiveMouse"}, "Inspection before reuse / resale"),
    ("Low confidence + all functions OK", {"mouse_confidence": 0.40, "mouse_prediction": "DefectiveMouse"}, "Inspection before reuse / resale"),
    ("Normal AI + faulty click", {"mouse_clicks": "One faulty"}, "Repair assessment"),
    ("Normal AI + faulty scroll", {"mouse_scroll": "Not working"}, "Repair assessment"),
    ("Two functional problems", {"mouse_clicks": "One faulty", "mouse_scroll": "Not working"}, "Repair / Recycling assessment"),
    ("Non-functional status", {"working": False, "working_status": "No"}, "Repair / Recycling assessment"),
    ("AI normal but moderate damage", {"damage": "Moderate"}, "Inspection before reuse / resale"),
    ("AI normal + unknown confidence", {"mouse_confidence": 0.0}, "Inspection before reuse / resale"),
]

print("\n--- MOUSE ASSESSMENT TESTS ---\n")
passed = 0

for name, overrides, expected in tests:
    try:
        result = mouse(**overrides)
        actual = result["pathway"]
        if actual == expected:
            print(f"PASS: {name}")
            passed += 1
        else:
            print(f"FAIL: {name}")
            print(f"  Expected: {expected}")
            print(f"  Actual: {actual}")
            print(f"  Reason: {result.get('reason')}")
    except Exception as exc:
        print(f"ERROR: {name} -> {type(exc).__name__}: {exc}")

print(f"\nResults: {passed}/{len(tests)} passed")
