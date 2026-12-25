"""One-shot classification or a serial, length-framed local worker."""
import sys
import os
import json
import struct
from time import perf_counter
from io import BytesIO
from contextlib import redirect_stdout


def assess(raw, confirmed=None):
    from PIL import Image, ImageOps
    import integrated_inference as ml
    Image.MAX_IMAGE_PIXELS = 20000000
    with Image.open(BytesIO(raw)) as source:
        if source.width * source.height > 20000000:
            raise ValueError("Image too large")
        image = ImageOps.exif_transpose(source).convert("RGB")
    data = dict(condition="Requires condition assessment",
                recommended_action="manual_inspection", assessment_status="preliminary",
                visual_status="Confirm the category to check for damage.",
                visual_findings=[], recoverable_materials=[])
    if not confirmed:
        evidence, scores = ml.identify_with_evidence(image)
        data.update(predicted_device_type=evidence["device"],
                    confidence=float(evidence["confidence"]),
                    top_predictions=scores[:3],
                    visual_status=evidence["status"],
                    visual_findings=evidence["findings"])
        return data
    if confirmed not in ml.MATERIALS:
        raise ValueError("Unsupported category")
    data.update(confirmed_device=confirmed, visual_status="Questionnaire only",
                recoverable_materials=[{"material": x.strip()} for x in
                    ml.MATERIALS[confirmed].split(",") if x.strip()])
    try:
        if confirmed == "smartphone":
            _, mask = ml.predict_smartphone_damage(image, include_overlay=False)
            histogram = mask.convert("L").histogram()
            total = sum(histogram)
            marked = sum(histogram[128:])
            if not total:
                raise ValueError("Empty segmentation mask")
            data.update(visual_status="Experimental phone segmentation completed.",
                        visual_findings=[
                            f"Model-marked area: {100 * marked / total:.1f}% of photo pixels.",
                            "This is not a damage severity score. Physical inspection required."
                        ])
        elif confirmed in ("laptop", "keyboard"):
            detector = ml.detect_laptop_damage if confirmed == "laptop" else ml.detect_keyboard_damage
            _, detections = detector(image)
            if not isinstance(detections, list):
                raise ValueError("Detector unavailable")
            data.update(visual_status="Experimental visual detection",
                        visual_findings=[f"{x['label']} ({x['confidence']:.1%})" for x in detections]
                        or ["No visual flags returned. Condition remains unverified."])
        elif confirmed == "mouse":
            annotated, label, score = ml.detect_mouse_condition(image)
            if annotated is None:
                raise ValueError("Mouse detector unavailable")
            data.update(visual_status="Experimental mouse assessment",
                        visual_findings=[f"{label} ({score:.1%})"] if label != "Unknown"
                        else ["No confident visual detection. Use the questionnaire."])
    except Exception as exc:
        print("Visual check failed", type(exc).__name__, file=sys.stderr)
        data.update(visual_status="Visual check unavailable. Use the questionnaire.")
    return data


if __name__ == "__main__":
    if "--serve" not in sys.argv:
        with redirect_stdout(sys.stderr):
            result = assess(sys.stdin.buffer.read())
        print(json.dumps(result, allow_nan=False))
    else:
        # Keep native library logs out of the response stream.
        output = os.fdopen(os.dup(sys.stdout.fileno()), "wb", buffering=0)
        os.dup2(sys.stderr.fileno(), sys.stdout.fileno())
        stream = sys.stdin.buffer
        while True:
            header = stream.read(5)
            if not header:
                break
            size, n = struct.unpack("!IB", header)
            if not 0 < size <= 8388608 or n > 32:
                break
            category = stream.read(n).decode("ascii")
            payload = stream.read(size)
            if len(payload) != size:
                break
            started = perf_counter()
            try:
                response = json.dumps(assess(payload, category), allow_nan=False)
            except Exception as exc:
                print("Assessment failed", type(exc).__name__, file=sys.stderr)
                response = '{"error":true}'
            output.write(response.encode("ascii") + b"\n")
            print("E-waste " + ("visual" if category else "classification")
                  + f" inference: {perf_counter() - started:.2f}s", file=sys.stderr)
            del payload
