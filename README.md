# ScrapWise

AI-Driven Scrap and E-Waste Management System




ScrapWise is a project designed to support scrap management and responsible electronic waste (e-waste) assessment. It aims to help users identify electronic devices, assess their condition, understand repair possibilities, and make informed decisions regarding reuse, repair, or responsible recycling.



The repository currently includes an AI-powered e-waste assessment module developed as part of the larger ScrapWise project.



\---



\## E-Waste Assessment Module



The e-waste module uses computer vision, machine learning, and condition-based assessment to evaluate electronic devices.



\### Supported Devices



| Device | Identification | Condition Assessment |

|---|---|---|

| Smartphone | YOLO detection and classifier fallback | Functional assessment and experimental screen-damage segmentation |

| Laptop | YOLO detection | Damage detection |

| Keyboard | YOLO detection | Damaged-key detection and functional assessment |

| Mouse | YOLO detection | Defect detection and functional assessment |

| Microwave | YOLO detection | Functional and safety questionnaire |

| Television | YOLO detection | Condition-based assessment |



\### Features



\- Image-based electronic device identification.

\- AI-based damage and defect detection for supported devices.

\- Manual device correction when predictions are uncertain.

\- Device functionality and condition assessment.

\- Repair, reuse, resale, and recycling recommendations.

\- Safety-oriented recommendations for potentially hazardous devices.

\- User-friendly Streamlit interface.



\---



\## Technologies Used



\- Python

\- Streamlit

\- TensorFlow / Keras

\- Ultralytics YOLO

\- NumPy

\- Pillow

\- Computer Vision

\- Machine Learning



\---



\## Project Structure



```text

ScrapWise/

│

├── ml/

│   └── ewaste\_classification/

│       │

│       ├── device\_classifier/

│       │   ├── app.py

│       │   ├── requirements.txt

│       │   ├── models/

│       │   │   ├── device\_classifier\_best.keras

│       │   │   ├── class\_names.json

│       │   │   └── evaluation\_results.json

│       │   │

│       │   └── evaluation/

│       │       ├── test\_app\_identification.py

│       │       ├── test\_general\_assessment.py

│       │       ├── test\_keyboard\_assessment.py

│       │       ├── test\_mouse\_assessment.py

│       │       └── test\_tv\_microwave\_assessment.py

│       │

│       ├── models/

│       │   └── smartphone\_damage\_deeplab.keras

│       │

│       ├── laptop\_damage/

│       │   └── best.pt

│       │

│       ├── keyboard\_damage/

│       │   └── best.pt

│       │

│       ├── mouse\_defect/

│       │   └── best.pt

│       │

│       └── requirements.txt

│

├── README.md

└── .gitignore

```



\*Note: The structure above represents the relevant ML module files. Additional project components and research files may exist in the repository.\*



\---



\## Installation and Setup



\### 1. Clone the repository



Clone the ScrapWise repository and switch to the e-waste development branch.



```bash

git clone <repository-url>

cd ScrapWise

git checkout feature/ewaste-ml

```



\### 2. Create a virtual environment



```bash

python -m venv scrapwise-ewaste

```



Activate the environment on Windows PowerShell:



```powershell

.\\scrapwise-ewaste\\Scripts\\Activate.ps1

```



\### 3. Install dependencies



```bash

pip install -r ml/ewaste\_classification/device\_classifier/requirements.txt

```



\---



\## Running the Application



From the repository root, run:



```bash

python -m streamlit run ml/ewaste\_classification/device\_classifier/app.py

```



Streamlit will launch the application in your browser.



Upload an electronic device image, review the AI identification result, correct the device category if necessary, and complete the condition assessment to receive a recommendation.



\---



\## Required Model Files



The application requires trained model files for its supported AI features.



| Model | Purpose |

|---|---|

| `device\_classifier\_best.keras` | Device classification fallback |

| `best.pt` — laptop | Laptop damage detection |

| `best.pt` — keyboard | Keyboard defect detection |

| `best.pt` — mouse | Mouse defect detection |

| `yolov8n.pt` | General object detection |

| `smartphone\_damage\_deeplab.keras` | Experimental smartphone screen-damage segmentation |



The trained models are stored in their respective project directories.



\---



\## Model Evaluation



\### Device Identification



Evaluation on the available test samples:



| Device | Correct Predictions | Accuracy |

|---|---:|---:|

| Keyboard | 17/17 | 100% |

| Laptop | 18/18 | 100% |

| Microwave | 14/15 | 93.33% |

| Mouse | 16/16 | 100% |

| Smartphone | 22/23 | 95.65% |

| TV | 13/20 | 65.00% |

| \*\*Overall\*\* | \*\*100/109\*\* | \*\*91.74%\*\* |



These results represent the evaluated test samples and should not be interpreted as guaranteed real-world accuracy.



Television identification requires further improvement.



\### Smartphone Damage Segmentation



The experimental smartphone damage segmentation model achieved the following results on its held-out evaluation set:



| Metric | Score |

|---|---:|

| Dice Score | 0.5390 |

| Intersection over Union (IoU) | 0.3689 |



This model is experimental and has limitations in accurately identifying damage boundaries.



\---



\## Testing



The module includes regression tests for device identification and assessment logic.



Run the tests individually from the repository root:



```bash

python ml/ewaste\_classification/device\_classifier/evaluation/test\_general\_assessment.py

```



```bash

python ml/ewaste\_classification/device\_classifier/evaluation/test\_keyboard\_assessment.py

```



```bash

python ml/ewaste\_classification/device\_classifier/evaluation/test\_mouse\_assessment.py

```



```bash

python ml/ewaste\_classification/device\_classifier/evaluation/test\_tv\_microwave\_assessment.py

```



```bash

python ml/ewaste\_classification/device\_classifier/evaluation/test\_app\_identification.py

```



The assessment regression tests cover 49 test cases for the assessment logic.



Regression tests validate application logic and do not measure AI model accuracy.



\---



\## Recommendations



Depending on the device condition and assessment results, the application may recommend:



\- Reuse

\- Resale assessment

\- Repair

\- Repair or recycling assessment

\- Recycling assessment

\- Professional safety inspection

\- Inspection before resale



Recommendations are decision-support suggestions and are not a substitute for professional inspection.



\---



\## Limitations



\- Device identification accuracy varies by device category.

\- Television identification currently requires further improvement.

\- Damage detection depends on image quality, lighting, camera angle, and training data.

\- Smartphone damage segmentation is experimental.

\- AI predictions may be incorrect and can be manually corrected.

\- Functional assessments rely partly on user-provided information.

\- The application does not replace professional electrical or safety inspections.



\---



\## Training



Training-related dependencies are available in:



```text

ml/ewaste\_classification/requirements.txt

```



The project uses TensorFlow and Ultralytics for model development and training.



Training datasets are not required to run the application using the available trained models.



\---



\## Integration



The e-waste assessment module is developed as an independent component of the larger ScrapWise platform.



It can be integrated into the main dashboard as an e-waste assessment category. Dashboard integration, authentication, database connectivity, and other platform-level functionality are handled separately.



\---



\## Responsible E-Waste Management



ScrapWise aims to encourage responsible handling of electronic waste, promote repair and reuse wherever feasible, and support appropriate recycling pathways for electronic devices.



\---



\## Development Branch



```text

feature/ewaste-ml

```



\---



\## Project Status



The e-waste assessment module has completed its initial implementation, model integration, and regression testing.



Further improvements are planned for model accuracy, device identification, damage detection, usability, and integration with the main ScrapWise dashboard.



