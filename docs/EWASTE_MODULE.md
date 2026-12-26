# E-Waste Intelligence Module

## Purpose

The ScrapWise e-waste module helps households identify electronic devices from an uploaded or captured image and receive preliminary recovery guidance based on device identification and reported condition.

## Supported device categories

- Smartphone
- Laptop
- Television
- Keyboard
- Mouse
- Microwave

## Assessment components

| Component | Role |
| --- | --- |
| MobileNetV2 | Classifies the broad electronic device category. |
| YOLO | Supports object and visible-damage detection where supported. |
| DeepLab-based segmentation | Identifies relevant image regions for smartphones in the experimental segmentation workflow. |
| Rule-based assessment | Combines supported model outputs with structured condition responses to provide recovery guidance. |

## User workflow

1. Open the household dashboard and select E-Waste Intelligence.
2. Upload or capture an image of the electronic device.
3. Review the predicted device category and confirm or correct it if necessary.
4. Answer the condition questions.
5. Review the suggested recovery or professional inspection pathway.

## Example

A smartphone image with a visibly damaged screen can be classified as a smartphone. If the household reports that it is partially working, moderately damaged and has no liquid exposure, the system can recommend professional inspection.

## Interpretation and limitations

- Classification confidence is a model output for an individual image, not overall validation accuracy.
- Segmentation identifies image regions; the percentage of marked pixels is not a damage severity score.
- Guidance is decision support, not a certified safety diagnosis.
- Damaged batteries and potentially hazardous components require appropriate professional handling.

## Integration

The module is available through the household interface and uses the shared ScrapWise application architecture. The frontend communicates with the FastAPI backend, which connects the assessment workflow to the application.

For the overall architecture and demo screenshots, see the [project README](../README.md).
