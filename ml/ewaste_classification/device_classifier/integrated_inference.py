from functools import lru_cache

import json
from pathlib import Path
import numpy as np
import tensorflow as tf
from PIL import Image
def YOLO(*args, **kwargs):
    # Do not import PyTorch/Ultralytics when a high-score CNN result suffices.
    from ultralytics import YOLO as model_factory
    return model_factory(*args, **kwargs)
from tensorflow.keras.applications.mobilenet_v2 import preprocess_input
ROOT = Path(__file__).resolve().parent
MODEL_PATH = ROOT / 'models' / 'device_classifier_best.keras'
CLASS_PATH = ROOT / 'models' / 'class_names.json'
SMARTPHONE_DAMAGE_MODEL = ROOT.parents[0] / 'models' / 'smartphone_damage_deeplab.keras'
PROJECT_ROOT = ROOT.parents[2]
KEYBOARD_DAMAGE_MODEL = PROJECT_ROOT / 'runs' / 'keyboard_damage' / 'scrapwise_keyboard_v1' / 'weights' / 'best.pt'
MOUSE_DAMAGE_MODEL = PROJECT_ROOT / 'runs' / 'mouse_detection' / 'scrapwise_mouse_v1' / 'weights' / 'best.pt'
LAPTOP_DAMAGE_MODEL = PROJECT_ROOT / 'runs' / 'detect' / 'runs' / 'laptop_damage' / 'scrapwise_laptop' / 'weights' / 'best.pt'
ICONS = {'smartphone': 'Phone', 'laptop': 'Laptop', 'tv': 'Television', 'keyboard': 'Keyboard', 'mouse': 'Mouse', 'microwave': 'Microwave'}
MATERIALS = {'smartphone': 'Glass, aluminium, plastics, copper, battery and electronic components', 'laptop': 'Aluminium, plastics, copper, battery, glass and electronic components', 'tv': 'Glass, plastics, copper and electronic components', 'keyboard': 'Plastics, copper and electronic components', 'mouse': 'Plastics, copper and electronic components', 'microwave': 'Steel, copper, plastics, glass and electronic components'}

@lru_cache(maxsize=1)
def load_model():
    model = tf.keras.models.load_model(MODEL_PATH, compile=False)
    with open(CLASS_PATH, 'r', encoding='utf-8') as f:
        classes = json.load(f)
    return (model, classes)

@lru_cache(maxsize=1)
def load_smartphone_damage_model():
    if not SMARTPHONE_DAMAGE_MODEL.exists():
        return None
    try:
        return tf.keras.models.load_model(SMARTPHONE_DAMAGE_MODEL, compile=False)
    except Exception as exc:
        print(f'Smartphone damage model loading failed: {exc}')
        return None

def predict_smartphone_damage(image, model=None, *, include_overlay=True):
    """
    Experimental segmentation of visible smartphone damage.
    Returns a red overlay and binary mask.
    """
    original = image.convert('RGB')
    resized = original.resize((256, 256))
    image_array = np.asarray(resized, dtype=np.float32)
    image_array = image_array / 127.5 - 1.0
    image_array = np.expand_dims(image_array, axis=0)
    if model is None:
        model = load_smartphone_damage_model()
    if model is None:
        raise RuntimeError('Smartphone damage segmentation model could not be loaded.')
    prediction = model.predict(image_array, verbose=0)[0, :, :, 0]
    mask = prediction >= 0.5
    mask_image = Image.fromarray((mask * 255).astype(np.uint8)).resize(original.size)
    if not include_overlay:
        return (None, mask_image)
    mask_array = np.asarray(mask_image) > 127
    original_array = np.asarray(original).copy()
    overlay = original_array.copy()
    red = np.zeros_like(overlay)
    red[:, :, 0] = 255
    overlay[mask_array] = (0.55 * original_array[mask_array] + 0.45 * red[mask_array]).astype(np.uint8)
    return (Image.fromarray(overlay), mask_image)

@lru_cache(maxsize=1)
def load_device_detector():
    return YOLO(str(PROJECT_ROOT / 'yolov8n.pt'))

def identify_device(image):
    model, class_names = load_model()
    resized = image.convert('RGB').resize((224, 224))
    image_array = np.array(resized, dtype=np.float32)
    image_array = np.expand_dims(image_array, axis=0)
    scores = model.predict(image_array, verbose=0)[0]
    indices = np.argsort(scores)[::-1][:3]
    top_predictions = [{'device': class_names[int(index)], 'confidence': float(scores[index])} for index in indices]
    best_index = int(indices[0])
    identified_device = class_names[best_index]
    identified_confidence = float(scores[best_index])
    confidence_threshold = 0.85
    margin = identified_confidence - float(scores[int(indices[1])])
    if identified_confidence < confidence_threshold or margin < 0.15:
        return ('unknown', identified_confidence, top_predictions)
    return (identified_device, identified_confidence, top_predictions)

def identify_with_evidence(image):
    from device_evidence import combine_evidence, strong_classifier_match
    _, _, scores = identify_device(image)
    if strong_classifier_match(scores):
        return {"device": scores[0]["device"],
                "confidence": scores[0]["confidence"],
                "status": "Strong classifier suggestion. Check the selected category.",
                "findings": []}, scores
    labels = {"cell phone": "smartphone", "laptop": "laptop", "tv": "tv",
              "keyboard": "keyboard", "mouse": "mouse", "microwave": "microwave"}
    detections = []
    unavailable = False
    try:
        model = load_device_detector()
        result = model.predict(source=image, imgsz=640, conf=0.25, device="cpu", verbose=False)[0]
        best = {}
        if result.boxes is not None:
            for box in result.boxes:
                label = labels.get(str(result.names[int(box.cls[0])]).lower())
                if label:
                    best[label] = max(best.get(label, 0.0), float(box.conf[0]))
        detections = sorted(
            [{"device": label, "confidence": score} for label, score in best.items()],
            key=lambda x: x["confidence"], reverse=True)
    except Exception as exc:
        print("Independent detector unavailable", type(exc).__name__)
        unavailable = True
    evidence = combine_evidence(scores, detections)
    if unavailable:
        evidence["findings"].append("Independent object detector unavailable.")
    return evidence, scores

@lru_cache(maxsize=1)
def load_laptop_damage_model():
    if not LAPTOP_DAMAGE_MODEL.exists():
        return None
    return YOLO(str(LAPTOP_DAMAGE_MODEL))

def detect_laptop_damage(image):
    model = load_laptop_damage_model()
    if model is None:
        return (None, 'Laptop damage model file not found.')
    results = model.predict(source=image, imgsz=320, conf=0.15, device='cpu', verbose=False)
    result = results[0]
    annotated = result.plot()
    detections = []
    if result.boxes is not None:
        for box in result.boxes:
            class_id = int(box.cls[0])
            confidence = float(box.conf[0])
            label = result.names[class_id]
            detections.append({'label': label, 'confidence': confidence})
    return (Image.fromarray(annotated[:, :, ::-1]), detections)

@lru_cache(maxsize=1)
def load_keyboard_damage_model():
    if not KEYBOARD_DAMAGE_MODEL.exists():
        return None
    return YOLO(str(KEYBOARD_DAMAGE_MODEL))

def detect_keyboard_damage(image):
    model = load_keyboard_damage_model()
    if model is None:
        return (None, 'Keyboard damage model file not found.')
    results = model.predict(source=image, imgsz=640, conf=0.25, device='cpu', verbose=False)
    result = results[0]
    annotated = result.plot()
    detections = []
    if result.boxes is not None:
        for box in result.boxes:
            class_id = int(box.cls[0])
            confidence = float(box.conf[0])
            label = result.names[class_id]
            detections.append({'label': label, 'confidence': confidence})
    return (Image.fromarray(annotated[:, :, ::-1]), detections)

@lru_cache(maxsize=1)
def load_mouse_damage_model():
    if not MOUSE_DAMAGE_MODEL.exists():
        return None
    return YOLO(str(MOUSE_DAMAGE_MODEL))

def detect_mouse_condition(image):
    model = load_mouse_damage_model()
    if model is None:
        return (None, 'Unknown', 0.0)
    results = model.predict(source=image, imgsz=640, conf=0.25, device='cpu', verbose=False)
    result = results[0]
    annotated = result.plot()
    prediction = 'Unknown'
    confidence = 0.0
    if result.boxes is not None and len(result.boxes) > 0:
        best_box = max(result.boxes, key=lambda box: float(box.conf[0]))
        class_id = int(best_box.cls[0])
        confidence = float(best_box.conf[0])
        prediction = result.names[class_id]
    return (Image.fromarray(annotated[:, :, ::-1]), prediction, confidence)

def assess_device(data):
    age = data['age']
    working = data['working']
    damage = data['damage']
    water = data['water']
    repair_cost = data['repair_cost']
    replacement_cost = data['replacement_cost']
    working_status = data.get('working_status', 'Unknown')
    if water == 'Unknown':
        return {'pathway': 'Professional inspection', 'severity': 'Needs inspection', 'reason': 'Liquid exposure could not be confirmed or ruled out. Inspect the device before reuse or charging.', 'action': 'Check for signs of liquid exposure and arrange professional inspection if uncertain.'}
    if water is True:
        return {'pathway': 'Professional inspection', 'severity': 'High risk', 'reason': 'Possible liquid damage. Do not power on or charge the device. Seek professional inspection.', 'action': 'Keep the device switched off and arrange safe inspection.'}
    if damage == 'Severe':
        severity = 'Severe'
    elif damage == 'Moderate':
        severity = 'Moderate'
    elif damage == 'Minor':
        severity = 'Minor'
    else:
        severity = 'No reported damage'
    if data.get('microwave_heating') is not None:
        heating = data['microwave_heating']
        turntable = data['microwave_turntable']
        door = data['microwave_door']
        controls = data['microwave_controls']
        safety_signs = data.get('microwave_safety_signs', [])
        microwave_issues = []
        if heating in ['Weak heating', 'Not heating']:
            microwave_issues.append('Heating: ' + heating)
        if turntable in ['Intermittent', 'Not working']:
            microwave_issues.append('Turntable: ' + turntable)
        if controls in ['Intermittent', 'Not working']:
            microwave_issues.append('Control panel: ' + controls)
        if door in ['Loose / does not close securely', 'Damaged door or seal']:
            microwave_issues.append('Door condition: ' + door)
        safety_concerns = [item for item in safety_signs if item != 'None reported']
        unsafe_door = door in ['Loose / does not close securely', 'Damaged door or seal']
        if safety_concerns or unsafe_door:
            concern_text = safety_concerns.copy()
            if unsafe_door:
                concern_text.append(door)
            return {'pathway': 'Professional safety inspection', 'severity': 'High risk', 'reason': 'Potential microwave safety concerns were reported: ' + ', '.join(concern_text) + '. The microwave should not be used until professionally inspected.', 'action': 'Stop using the microwave. Disconnect it from power if safe to do so. Do not open or dismantle its casing. Arrange professional inspection. If repair is not viable, send it to an authorized e-waste recycler.', 'microwave_issues': microwave_issues, 'safety_concerns': concern_text}
        all_normal = heating == 'Heats normally' and turntable in ['Working', 'Not applicable'] and (door == 'Closes securely') and (controls == 'Working') and (not microwave_issues)
        if all_normal and working_status == 'Yes' and (damage in ['None', 'Minor']):
            return {'pathway': 'Reuse / Resale', 'severity': 'Good condition', 'reason': 'The microwave is reported to heat normally, its door closes securely, and its main functions are working without reported safety concerns.', 'action': 'Consider continued use, donation or resale after a basic functionality check and cleaning.'}
        if len(microwave_issues) >= 2 or working_status == 'No' or heating == 'Not heating':
            microwave_pathway = 'Repair / Recycling assessment'
            microwave_reason = 'The microwave has multiple reported functional problems or is not operating normally: ' + '; '.join(microwave_issues) + '.'
            microwave_action = 'Arrange professional diagnosis and obtain a repair estimate. If repair is not viable, use an authorized e-waste recycler.'
        elif microwave_issues:
            microwave_pathway = 'Repair assessment'
            microwave_reason = 'A microwave function requires attention: ' + '; '.join(microwave_issues) + '.'
            microwave_action = 'Have the affected component professionally inspected and obtain a repair estimate before deciding on reuse or resale.'
        else:
            microwave_pathway = 'Inspection before reuse / resale'
            microwave_reason = "The microwave's reported condition is incomplete or uncertain. Its functionality should be confirmed before reuse or resale."
            microwave_action = 'Arrange a safe functionality check by a qualified person before deciding on reuse, repair or recycling.'
        if repair_cost is not None and replacement_cost is not None and (replacement_cost > 0):
            ratio = repair_cost / replacement_cost
            if ratio >= 0.6:
                microwave_pathway = 'Recycling assessment'
                microwave_reason += ' The estimated repair cost is high relative to replacement cost.'
                microwave_action = 'Compare replacement options. If repair is not economically viable, send the microwave to an authorized e-waste recycler.'
            elif ratio <= 0.4 and repair_cost > 0:
                microwave_pathway = 'Repair assessment'
                microwave_reason += ' The estimated repair cost is relatively low compared with replacement cost.'
                microwave_action = 'Obtain a professional repair quote and confirm the appliance can be safely restored before proceeding.'
        return {'pathway': microwave_pathway, 'severity': severity, 'reason': microwave_reason, 'action': microwave_action, 'microwave_issues': microwave_issues}
    if any((data.get(key) is not None for key in ('tv_display', 'tv_sound', 'tv_power'))):
        tv_display = data.get('tv_display', 'Unknown')
        tv_sound = data.get('tv_sound', 'Unknown')
        tv_power = data.get('tv_power', 'Unknown')
        working_status = data.get('working_status', 'Unknown')
        display_issue = tv_display not in ['Normal', 'Unknown']
        sound_issue = tv_sound not in ['Normal', 'Unknown']
        power_issue = tv_power not in ['Turns on normally', 'Unknown']
        tv_issues = []
        if display_issue:
            tv_issues.append(tv_display)
        if sound_issue:
            tv_issues.append(tv_sound)
        if power_issue:
            tv_issues.append(tv_power)
        tv_all_verified = tv_display == 'Normal' and tv_sound == 'Normal' and (tv_power == 'Turns on normally')
        if tv_all_verified and working_status == 'Yes' and (damage in ['None', 'Minor']):
            return {'pathway': 'Reuse / Resale', 'severity': 'Good condition', 'reason': 'The TV is reported to function normally, with no reported display, sound or power issues.', 'action': 'Consider continued use, donation or resale after basic testing.'}
        if tv_display in ['Cracked screen', 'No display']:
            tv_severity = 'Severe'
        elif display_issue or power_issue:
            tv_severity = 'Moderate'
        elif sound_issue:
            tv_severity = 'Minor'
        else:
            tv_severity = severity
        if working_status == 'No' or tv_power == 'Does not turn on':
            tv_pathway = 'Repair / Recycling assessment'
            tv_reason = 'The TV is reported as non-functional or unable to power on.'
            tv_action = 'Get a professional diagnosis and repair estimate. If repair is not viable, use an authorized e-waste recycler.'
        elif tv_display in ['Cracked screen', 'No display']:
            tv_pathway = 'Screen repair / Recycling assessment'
            tv_reason = 'The reported display condition may require major repair or replacement of display components.'
            tv_action = "Obtain a screen repair estimate and compare it with the TV's replacement value before deciding."
        elif tv_issues:
            tv_pathway = 'Repair assessment'
            tv_reason = 'The TV has reported condition issues: ' + ', '.join(tv_issues) + '.'
            tv_action = 'Have the affected components inspected and obtain a repair estimate before deciding on reuse or resale.'
        else:
            tv_pathway = 'Inspection before reuse / resale'
            tv_reason = "The TV's reported condition requires further verification."
            tv_action = 'Test the TV thoroughly and obtain a repair estimate if any issue is confirmed.'
        if tv_issues and repair_cost is not None and (replacement_cost is not None) and (replacement_cost > 0):
            ratio = repair_cost / replacement_cost
            if ratio >= 0.6:
                tv_pathway = 'Recycling assessment'
                tv_reason += ' The estimated repair cost is high relative to replacement cost.'
                tv_action = 'Consider replacement. If repair is not economically viable, send the TV to an authorized e-waste recycler.'
            elif ratio <= 0.4 and repair_cost > 0:
                tv_pathway = 'Repair'
                tv_reason += ' The estimated repair cost is relatively low compared with replacement cost.'
                tv_action = 'Obtain a confirmed repair quote and check parts availability before proceeding.'
        return {'pathway': tv_pathway, 'severity': tv_severity, 'reason': tv_reason, 'action': tv_action, 'tv_issues': tv_issues}
    if data.get('mouse_clicks') is not None:
        clicks = data['mouse_clicks']
        scroll = data['mouse_scroll']
        movement = data['mouse_movement']
        connection = data['mouse_connection']
        mouse_prediction = data.get('mouse_prediction', 'Unknown')
        mouse_confidence = data.get('mouse_confidence', 0.0)
        if mouse_confidence < 0.6:
            mouse_prediction = 'Unknown'
        mouse_issues = []
        if clicks in ['One faulty', 'Both faulty']:
            mouse_issues.append('Click buttons: ' + clicks)
        if scroll in ['Intermittent', 'Not working']:
            mouse_issues.append('Scroll wheel: ' + scroll)
        if movement in ['Intermittent', 'Not working']:
            mouse_issues.append('Cursor movement: ' + movement)
        if connection in ['Intermittent', 'Disconnected']:
            mouse_issues.append('Connection: ' + connection)
        all_functional = clicks == 'Both working' and scroll == 'Working' and (movement == 'Smooth') and (connection == 'Stable')
        if working_status == 'No':
            return {'pathway': 'Repair / Recycling assessment', 'severity': severity, 'reason': 'The mouse is reported to be non-functional, regardless of the AI prediction.', 'action': 'Obtain a repair assessment. If repair is not viable, send the mouse to an authorized e-waste recycler.', 'mouse_issues': mouse_issues}
        if all_functional and mouse_prediction == 'NormalMouse' and (damage in ['None', 'Minor']):
            return {'pathway': 'Reuse / Resale', 'severity': 'Good condition', 'reason': 'The mouse is reported to function normally, has little or no visible damage, and the experimental AI classified it as normal.', 'action': 'Consider continued use, donation or resale after basic testing.'}
        if all_functional and mouse_prediction == 'DefectiveMouse':
            return {'pathway': 'Inspection before reuse / resale', 'severity': 'AI finding requires confirmation', 'reason': 'The functional questionnaire indicates normal operation, but the experimental AI classified the mouse as defective. The image prediction may be inaccurate.', 'action': 'Physically test all buttons, scroll wheel, cursor movement and connection. Confirm any visible defect before deciding.'}
        if not mouse_issues and all_functional:
            return {'pathway': 'Inspection before reuse / resale', 'severity': 'Condition requires confirmation', 'reason': 'The mouse is reported to function normally, but the AI prediction or physical condition is inconclusive.', 'action': 'Perform a complete physical test and confirm the condition before reuse or resale.'}
        if len(mouse_issues) >= 2:
            return {'pathway': 'Repair / Recycling assessment', 'severity': severity, 'reason': 'Multiple mouse functions are reported to have problems: ' + '; '.join(mouse_issues) + '.', 'action': 'Obtain a repair assessment. If repair is not viable, send the mouse to an authorized e-waste recycler.', 'mouse_issues': mouse_issues}
        if mouse_issues:
            return {'pathway': 'Repair assessment', 'severity': severity, 'reason': 'A mouse function is reported to have a problem: ' + '; '.join(mouse_issues) + '.', 'action': 'Check the affected component, obtain a repair estimate and test the mouse again before reuse.', 'mouse_issues': mouse_issues}
        return {'pathway': 'Inspection before reuse / resale', 'severity': severity, 'reason': 'The mouse condition could not be confidently determined from the available information.', 'action': 'Perform a complete functionality test and inspect the mouse before deciding.'}
    visual_detections = data.get('visual_detections') or []
    if working and visual_detections and (damage in ['None', 'Minor', 'Unknown']):
        detected_labels = list(dict.fromkeys((item['label'].replace('_', ' ').replace('Dameged-Keys', 'Damaged Keys').title() for item in visual_detections)))
        return {'pathway': 'Inspection before reuse / resale', 'severity': 'Visual finding requires confirmation', 'reason': 'The user-reported condition indicates little or no damage, but the AI visual detector flagged: ' + ', '.join(detected_labels) + '. The visual finding is preliminary and needs human confirmation.', 'action': "Confirm the detected damage. If genuine, obtain a repair estimate and compare it with the device's value before deciding on repair, reuse, resale or responsible recycling.", 'visual_findings': detected_labels}
    if working and damage in ['None', 'Minor']:
        pathway = 'Reuse / Resale'
        reason = 'The device is reported to be functional with little or no visible damage.'
        action = 'Consider continued use, donation, or resale after data removal and basic checks.'
    elif repair_cost is not None and replacement_cost is not None:
        ratio = repair_cost / max(replacement_cost, 1)
        if ratio <= 0.4:
            pathway = 'Repair'
            reason = 'The estimated repair cost is relatively low compared with replacement cost.'
            action = 'Obtain a repair quote and check spare-part availability.'
        elif ratio >= 0.6:
            pathway = 'Recycling assessment'
            reason = 'The estimated repair cost is high relative to replacement cost.'
            action = 'Compare repair options. If repair is not viable, send it to an authorized e-waste channel.'
        else:
            pathway = 'Repair or resale assessment'
            reason = 'The repair-versus-replacement decision is not clear from the estimates.'
            action = 'Compare repair quotes, device age, functionality and market value.'
    elif working:
        pathway = 'Repair / Resale assessment'
        reason = 'The device works, but reported damage requires further evaluation.'
        action = 'Get a repair estimate and check resale value before deciding.'
    else:
        pathway = 'Repair / Recycling assessment'
        reason = 'The device is reported as non-functional. Repair feasibility is unknown.'
        action = 'Obtain a professional assessment. If repair is not viable, use an authorized e-waste recycler.'
    if age >= 7 and (not working) and (pathway == 'Repair'):
        pathway = 'Repair / Recycling assessment'
        reason = 'The device is older and non-functional. Repair feasibility should be carefully evaluated.'
        action = 'Compare repair cost and parts availability; recycle responsibly if repair is not viable.'
    result = {'pathway': pathway, 'severity': severity, 'reason': reason, 'action': action}
    if visual_detections:
        detected_labels = list(dict.fromkeys((item['label'].replace('_', ' ').replace('Dameged-Keys', 'Damaged Keys').title() for item in visual_detections)))
        result['visual_findings'] = detected_labels
    return result