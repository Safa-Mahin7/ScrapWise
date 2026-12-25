"""Conservative, inspectable evidence policy; scores are not calibrated probabilities."""
import math

DEVICE_LABELS = {"smartphone", "laptop", "keyboard", "mouse", "tv", "microwave"}
CNN_MIN = 0.85
CNN_MARGIN = 0.15
DETECTOR_MIN = 0.75
# Fast path only for an emphatic classifier result. These are uncalibrated
# model scores, not measured accuracy; the user can always correct the category.
def strong_classifier_match(scores):
    if len(scores) < 2:
        return False
    top, second = scores[:2]
    score, runner_up = float(top["confidence"]), float(second["confidence"])
    return (top["device"] in DEVICE_LABELS and math.isfinite(score)
            and math.isfinite(runner_up) and 0.97 <= score <= 1
            and 0 <= runner_up <= 1 and score - runner_up >= 0.45)


def combine_evidence(scores, detections):
    if not scores:
        return {"device": "unknown", "confidence": 0.0,
                "status": "No classifier result. Select the actual device.", "findings": []}
    top = scores[0]
    second = scores[1]["confidence"] if len(scores)>1 else 0.0
    score = float(top["confidence"])
    confident = top["device"] in DEVICE_LABELS and score >= CNN_MIN and score-second >= CNN_MARGIN
    strong = {d["device"] for d in detections
              if d["device"] in DEVICE_LABELS and math.isfinite(d["confidence"])
              and d["confidence"] >= DETECTOR_MIN}
    findings = []
    for d in detections[:3]:
        findings.append(f"Object detector candidate: {d['device']} ({d['confidence']:.1%} model score)")
    if confident and (not strong or strong == {top["device"]}):
        status = ("Both models suggest the same category." if strong else
                  "Classifier suggestion; independent detector did not confirm it.")
        return {"device": top["device"], "confidence": score,
                "status": status+" Confirm the actual device.", "findings": findings}
    if confident and strong:
        status = "Models disagree or multiple objects detected. Select the actual device."
    elif strong:
        status = "Classifier uncertain. Review object-detector candidates and select the actual device."
    else:
        status = "Uncertain match. Retake a clear photo or select the actual device."
    return {"device": "unknown", "confidence": score, "status": status, "findings": findings}
