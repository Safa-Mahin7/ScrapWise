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


def base_data():
    return {
        "age": "2-4 years",
        "working": "Yes",
        "working_status": "Yes",
        "damage": "None",
        "water": False,
        "repair_cost": None,
        "replacement_cost": None,
    }


def microwave(**overrides):
    data = base_data()
    data.update({
        "microwave_heating": "Heats normally",
        "microwave_turntable": "Working",
        "microwave_door": "Closes securely",
        "microwave_controls": "Working",
        "microwave_safety_signs": ["None reported"],
    })
    data.update(overrides)
    return assess_device(data)


def tv(**overrides):
    data = base_data()
    data.update({
        "tv_display": "Normal",
        "tv_sound": "Normal",
        "tv_power": "Turns on normally",
    })
    data.update(overrides)
    return assess_device(data)


print("\nTV UNKNOWN CASE ACTUAL OUTPUT:", tv(tv_display="Unknown", tv_sound="Unknown", tv_power="Unknown"))

tests = [
    ("Microwave normal -> reuse",
     microwave()["pathway"] == "Reuse / Resale"),

    ("Microwave weak heating -> repair",
     microwave(microwave_heating="Weak heating")["pathway"] == "Repair assessment"),

    ("Microwave not heating -> repair/recycling",
     microwave(microwave_heating="Not heating")["pathway"] == "Repair / Recycling assessment"),

    ("Microwave unsafe door -> safety inspection",
     microwave(microwave_door="Damaged door or seal")["pathway"] == "Professional safety inspection"),

    ("Microwave sparks -> safety inspection",
     microwave(microwave_safety_signs=["Sparks inside"])["pathway"] == "Professional safety inspection"),

    ("Microwave unknown heating -> inspection",
     microwave(microwave_heating="Unknown")["pathway"] == "Inspection before reuse / resale"),

    ("Microwave high repair cost -> recycling assessment",
     microwave(microwave_heating="Weak heating", repair_cost=7000, replacement_cost=10000)["pathway"] == "Recycling assessment"),

    ("Microwave low repair cost -> repair assessment",
     microwave(microwave_heating="Weak heating", repair_cost=2000, replacement_cost=10000)["pathway"] == "Repair assessment"),

    ("Microwave water damage -> professional inspection",
     microwave(water=True)["pathway"] == "Professional inspection"),

    ("TV normal -> reuse",
     tv()["pathway"] == "Reuse / Resale"),

    ("TV cracked screen -> screen assessment",
     tv(tv_display="Cracked screen")["pathway"] == "Screen repair / Recycling assessment"),

    ("TV no display -> screen assessment",
     tv(tv_display="No display")["pathway"] == "Screen repair / Recycling assessment"),

    ("TV no sound -> repair assessment",
     tv(tv_sound="No sound")["pathway"] == "Repair assessment"),

    ("TV intermittent power -> repair assessment",
     tv(tv_power="Intermittent power")["pathway"] == "Repair assessment"),

    ("TV won't turn on -> repair/recycling assessment",
     tv(tv_power="Does not turn on")["pathway"] == "Repair / Recycling assessment"),

    ("TV unknown inputs -> inspection",
     tv(tv_display="Unknown", tv_sound="Unknown", tv_power="Unknown")["pathway"] == "Inspection before reuse / resale"),

    ("TV high repair cost -> recycling assessment",
     tv(tv_sound="No sound", repair_cost=7000, replacement_cost=10000)["pathway"] == "Recycling assessment"),

    ("TV low repair cost -> repair",
     tv(tv_sound="No sound", repair_cost=2000, replacement_cost=10000)["pathway"] == "Repair"),

    ("TV water damage -> professional inspection",
     tv(water=True)["pathway"] == "Professional inspection"),
]

failed = []

print("\n--- TV & MICROWAVE ASSESSMENT TESTS ---\n")

for name, passed in tests:
    status = "PASS" if passed else "FAIL"
    print(f"{status}: {name}")
    if not passed:
        failed.append(name)

print(f"\nResults: {len(tests) - len(failed)}/{len(tests)} passed")

if failed:
    raise SystemExit(1)
