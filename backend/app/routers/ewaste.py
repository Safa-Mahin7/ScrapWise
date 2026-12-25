import json
import subprocess
import os
import sys
from pathlib import Path
from threading import Lock
from uuid import uuid4

from fastapi import APIRouter, Depends, File, Form, HTTPException, UploadFile
from ..auth.dependencies import require_roles

router = APIRouter(prefix="/api/e-waste", tags=["E-Waste"])

ROOT = Path(__file__).resolve().parents[3]
_local_python = ROOT / (".venv-ewaste/Scripts/python.exe" if os.name == "nt" else ".venv-ewaste/bin/python")
PYTHON = Path(os.environ["SCRAPWISE_EWASTE_PYTHON"]) if os.environ.get("SCRAPWISE_EWASTE_PYTHON") else (_local_python if _local_python.is_file() else Path(sys.executable))
WORKER = ROOT / "ml/ewaste_classification/device_classifier/assessment_worker.py"
MODEL_LOCK = Lock()

import atexit
import struct
from threading import Thread
from queue import Queue

_worker = None


def _stop_worker():
    global _worker
    proc, _worker = _worker, None
    if proc is not None:
        if proc.poll() is None:
            proc.kill()
        proc.wait(timeout=5)
        proc.stdin.close()
        proc.stdout.close()


atexit.register(_stop_worker)


def _run_model(content, category, timeout=180):
    # Caller holds MODEL_LOCK. Only one request may use the pipes at a time.
    global _worker
    if _worker is None or _worker.poll() is not None:
        _stop_worker()
        _worker = subprocess.Popen(
            [str(PYTHON), "-B", str(WORKER), "--serve"],
            stdin=subprocess.PIPE, stdout=subprocess.PIPE)
    proc = _worker
    replies = Queue()

    def exchange():
        try:
            name = (category or "").encode("ascii")
            proc.stdin.write(struct.pack("!IB", len(content), len(name)) + name)
            proc.stdin.write(content)
            proc.stdin.flush()
            replies.put(json.loads(proc.stdout.readline(1048576)))
        except Exception as exc:
            replies.put(exc)

    try:
        Thread(target=exchange, daemon=True).start()
        reply = replies.get(timeout=timeout)
        if not isinstance(reply, dict) or reply.get("error"):
            raise RuntimeError("Model unavailable")
        if category and reply.get("confirmed_device") != category:
            raise RuntimeError("Wrong category")
        return reply
    except Exception:
        _stop_worker()
        raise


@router.post("/assessments")
def assess_ewaste(
    household_id: str = Form(...),
    image: UploadFile = File(...),
    confirmed_device: str | None = Form(None),
    user: dict = Depends(require_roles("household"))
):
    if household_id != user["user_id"]:
        raise HTTPException(403, "Household account mismatch")

    if confirmed_device is not None and confirmed_device not in DEVICE_QUESTIONS:
        raise HTTPException(400, "Unsupported category")
    content = image.file.read(8 * 1024 * 1024 + 1)

    if not content or len(content) > 8 * 1024 * 1024:
        raise HTTPException(400, "Select an image under 8 MB")

    from PIL import Image
    from io import BytesIO

    try:
        with Image.open(BytesIO(content)) as photo:
            if photo.width * photo.height > 20000000:
                raise ValueError("Image too large")
            photo.verify()
    except Exception:
        raise HTTPException(400, "Invalid or unsupported image")

    if not MODEL_LOCK.acquire(blocking=False):
        raise HTTPException(503, "AI service busy. Please try again")

    try:
        data = _run_model(content, confirmed_device)
    except Exception as error:
        raise HTTPException(503, "E-waste AI temporarily unavailable") from error
    finally:
        MODEL_LOCK.release()

    data["assessment_id"] = str(uuid4())
    data["household_id"] = household_id

    return data


from pydantic import BaseModel, Field
from ..services.ewaste_rules import assess_device


COMMON_QUESTIONS = {
    "working_status": ["Yes", "Partially", "No", "Unknown"],
    "damage": ["None", "Minor", "Moderate", "Severe", "Unknown"],
    "water": ["No", "Yes", "Unknown"]
}

DEVICE_QUESTIONS = {
    "smartphone": {},
    "laptop": {},
    "keyboard": {},
    "mouse": {
        "mouse_clicks": ["Both working", "One faulty", "Both faulty", "Unknown"],
        "mouse_scroll": ["Working", "Intermittent", "Not working", "Unknown"],
        "mouse_movement": ["Smooth", "Intermittent", "Not working", "Unknown"],
        "mouse_connection": ["Stable", "Intermittent", "Disconnected", "Unknown"]
    },
    "tv": {
        "tv_display": ["Normal", "Lines on screen", "Spots or dark patches", "Cracked screen", "No display", "Flickering", "Unknown"],
        "tv_sound": ["Normal", "Distorted sound", "No sound", "Unknown"],
        "tv_power": ["Turns on normally", "Intermittent power", "Does not turn on", "Unknown"]
    },
    "microwave": {
        "microwave_heating": ["Heats normally", "Weak heating", "Not heating", "Unknown"],
        "microwave_turntable": ["Working", "Intermittent", "Not working", "Not applicable", "Unknown"],
        "microwave_door": ["Closes securely", "Loose / does not close securely", "Damaged door or seal", "Unknown"],
        "microwave_controls": ["Working", "Intermittent", "Not working", "Unknown"],
        "microwave_safety_signs": ["None reported", "Sparks inside", "Burning smell", "Smoke", "Unusual loud noise", "Unknown"]
    }
}


class ConditionRequest(BaseModel):
    device: str
    age: int = Field(default=3, ge=0, le=50)
    answers: dict[str, str]
    repair_cost: float | None = Field(default=None, gt=0)
    replacement_cost: float | None = Field(default=None, gt=0)


@router.get("/questionnaire/{device}")
def get_questionnaire(
    device: str,
    user: dict = Depends(require_roles("household"))
):
    if device not in DEVICE_QUESTIONS:
        raise HTTPException(400, "Confirm a supported device category")

    return {
        "questions": {
            **COMMON_QUESTIONS,
            **DEVICE_QUESTIONS[device]
        }
    }


@router.post("/recommendations")
def get_recommendation(
    payload: ConditionRequest,
    user: dict = Depends(require_roles("household"))
):
    questions = get_questionnaire(payload.device, user)["questions"]

    for key, options in questions.items():
        if payload.answers.get(key) not in options:
            raise HTTPException(400, f"Invalid or missing answer: {key}")

    data = {key: payload.answers[key] for key in questions}
    data["age"] = payload.age
    data["working"] = data["working_status"] == "Yes"
    data["water"] = (
        "Unknown" if data["water"] == "Unknown"
        else data["water"] == "Yes"
    )
    data["repair_cost"] = payload.repair_cost
    data["replacement_cost"] = payload.replacement_cost

    if payload.device == "microwave":
        data["microwave_safety_signs"] = [
            data["microwave_safety_signs"]
        ]

    result = assess_device(data)

    return {
        **result,
        "assessment_status": "preliminary",
        "basis": "User-reported condition. Review AI findings separately."
    }
