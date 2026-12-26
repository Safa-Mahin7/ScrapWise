# ScrapWise

**AI-Driven Scrap and E-Waste Management System**

An integrated platform for doorstep scrap collection, transparent scrap valuation, e-waste assessment, inventory management and data-driven collection planning.

**Academic project | Computer Science and Engineering (Data Science)**  
Ballari Institute of Technology and Management, Ballari

[Workflow](#5-end-to-end-pickup-workflow) · [Machine learning](#8-machine-learning-modules) · [Database](#10-mongodb-data-design) · [Local setup](#12-running-the-project-locally)

**[Complete mini project report (Word document)](docs/ScrapWise_Final.docx)**

---

## 1. Project overview

ScrapWise connects households, collectors, traders and platform administrators through one application. Instead of relying entirely on unstructured scrap collection, the system provides a digital workflow for pickup requests, actual-weight-based transactions, household confirmation, inventory tracking and recycling intelligence.

The application combines a Flutter frontend, FastAPI backend, MongoDB database and machine learning modules. All four roles operate on the same backend and database, with access controlled according to their responsibilities.

![ScrapWise household dashboard with collection, e-waste, market prices and activity](docs/demo-screenshots/household-dashboard.webp)

*Actual household dashboard from the local academic demonstration. Account identifiers and contact details are masked in the public screenshots.*

### Objectives

- Simplify doorstep scrap collection and tracking.
- Improve transparency through locality-based scrap prices and confirmed transactions.
- Help traders manage collections and inventory.
- Identify nearby compatible pickups using geospatial clustering.
- Estimate future scrap quantities using regression-based forecasting.
- Assist users in identifying electronic waste and choosing safer recovery options.

## 2. Technology stack

| Layer | Technologies |
|---|---|
| Frontend | Flutter, Dart, responsive web UI |
| Backend | Python, FastAPI, Uvicorn, REST APIs |
| Database | MongoDB, PyMongo; local replica set for testing, Atlas for hosted configuration |
| Image assessment | TensorFlow/Keras, MobileNetV2, YOLO, DeepLab-based smartphone segmentation |
| Forecasting | pandas, NumPy, scikit-learn, Random Forest, Extra Trees |
| Pickup clustering | Haversine distance, DBSCAN |
| Maps | Flutter Map, OpenStreetMap tiles |
| Authentication | Account-based sessions and server-side role authorization |
| Deployment | Docker and Azure Container Apps |

## 3. System architecture

```mermaid
flowchart TD
    H[Household] --> F[Flutter application]
    C[Collector] --> F
    T[Trader] --> F
    A[Admin] --> F
    F --> API[FastAPI REST API]
    API --> AUTH[Authentication and role permissions]
    AUTH --> DB[(Shared MongoDB)]
    API --> EW[E-waste assessment models]
    API --> FC[Stored forecasting results]
    API --> CL[DBSCAN pickup clustering]
    CL --> DB
    EW --> F
    FC --> F
```

The frontend communicates with FastAPI using HTTP requests and JSON responses. The backend validates permissions, processes business rules and reads or writes MongoDB documents. The dashboards therefore show shared operational data rather than independent static records.

## 4. User roles and features

| Household | Collector | Trader | Admin |
|---|---|---|---|
| Request scrap pickup | View authorized collection work | View eligible pickup requests | Monitor platform activity |
| Track pickup status | Record measured weight and rate | Coordinate or assign collectors | Manage users, traders and collectors |
| Confirm or dispute collection | Submit collection details | Track inventory and transactions | Manage materials and localities |
| View local prices | Track confirmation status | Monitor fee settlements | Publish scrap prices |
| E-waste image assessment | View assigned operations | Review collection performance | Forecasting and geospatial analytics |
| Rewards and safe recovery guide | | | Revenue, rewards and audit history |

## 5. End-to-end pickup workflow

```mermaid
flowchart TD
    H[Household creates pickup request] --> P{Separate booking fee required?}
    P -->|Demo or manual verification| A[Authorized admin verifies booking]
    P -->|Legacy or no verification required| Q[Eligible pending pickup]
    A --> Q
    Q --> T[Trader reviews eligible pickup]
    T --> C[Trader assigns collector]
    C --> W[Collector weighs scrap and records agreed rates]
    W --> X[Backend calculates collection value]
    X --> HC{Household reviews transaction}
    HC -->|Confirm| D[Confirmed collection]
    HC -->|Dispute| R[Disputed record for review]
    D --> I[Trader inventory and transaction records]
    D --> S[Applicable reward and fee records]
    D --> B[Admin monitoring and reports]
```

### Step 1 — Household: Create a pickup request

Open **Community Collection → Schedule a pickup**. Select the operational locality, enter a pickup address, place the location pin, choose materials, select the date/time slot and review the request. No weight entry is required at booking time; the collector weighs the materials during the visit.

![Household pickup booking with location, materials, schedule and review steps](docs/demo-screenshots/household-pickup.webp)

### Step 2 — Admin: Monitor pickup demand

![Admin Dashboard showing platform overview, operational metrics and management modules](docs/demo-screenshots/admin-dashboard.webp)

The administrator monitors registered users, pending pickups, disputes and audit history. Where separate booking-fee demo mode is enabled, a permitted admin verifies the simulated booking under **Revenue Management** before it becomes eligible for dispatch.

**Admin dashboard capabilities**

- **Platform overview:** registered household count, pending pickups, disputes and audit history.
- **Operations:** user, trader and collector management, pickup management and invitations.
- **Platform management:** daily market prices, materials, localities and e-waste recovery partners.
- **Intelligence and data quality:** geospatial demand, DBSCAN clusters, predictive analytics, market intelligence, collection reports, inventory monitoring and model performance.
- **Revenue and rewards:** booking-fee verification, fee accounting, reward campaigns, wallets and coupons.
- **Account and security:** authorized administrative access and session management.

### Step 3 — Trader: Review eligible requests and assign a collector

The trader sees eligible pickups within its service coverage, active assignments and collectors. Select a pickup, choose an authorized collector and confirm the assignment.

![Trader dashboard showing eligible pickups, active assignments and collection intelligence](docs/demo-screenshots/trader-dashboard.webp)

![Trader assigning a collector to a pickup](docs/demo-screenshots/trader-assignment.webp)

### Step 4 — Collector: Collect and record scrap

The collector opens **My Pickups**, reviews assigned requests, uses the available contact/directions options and selects **Collect Scrap**. At collection, enter the measured weight and agreed rate for each material; the backend calculates the transaction value. The household contact information has been masked in this screenshot.

![Collector dashboard showing assigned pickups and collection actions](docs/demo-screenshots/collector-pickups.webp)

### Step 5 — Household: Confirm the transaction

Open **My Activity / My Pickups**, review the collection record awaiting confirmation, and confirm or dispute it. Confirmation enables the applicable downstream transaction, inventory and reward updates. The household home screenshot above shows a confirmed transaction alongside pending and assigned pickup records.

### Step 6 — Trader and Admin: Review the results

The trader monitors inventory, transactions and settlements. The admin monitors confirmed collections, outstanding demand, revenue/rewards and audit history. Refresh the relevant dashboard data after each action to see the changes from the shared backend.

![Collection report with confirmed recovered weight, value, material distribution and time-slot demand](docs/demo-screenshots/collection-reports.webp)

*Captured demo report: 50 kg of confirmed recovered materials and ₹1,200 in confirmed scrap value for the displayed period. These are recorded test values, not proof of money transferred.*

### Transaction value example

For 5 kg of newspaper at ₹12/kg and 3 kg of cardboard at ₹10/kg:

| Material | Measured weight | Agreed rate | Value |
|---|---:|---:|---:|
| Newspaper | 5 kg | ₹12/kg | ₹60 |
| Cardboard | 3 kg | ₹10/kg | ₹30 |
| **Total** | **8 kg** | | **₹90** |

This is an illustrative calculation, not a recorded payment. The backend calculates the total from actual weights and agreed rates; booking fees follow the configured fee policy.

## 6. Geospatial collection intelligence

The Admin dashboard provides a live map of pending pickup demand, filters by locality, date and time slot, and summaries by locality and material. Traders have a separate view of eligible demand based on their permissions.

![Admin Geospatial Analytics showing live pending demand on the Ballari map](docs/demo-screenshots/admin-geospatial.webp)

*The captured view shows three pending, mappable requests and no invalid coordinates. Map demand counts are distinct from DBSCAN cluster results.*

## 7. Scrap pricing and shared data

An authorized admin can maintain material and locality-specific market-price records.

1. Admin opens **Daily Market Prices** and publishes a valid price.
2. FastAPI validates and saves the price record to MongoDB.
3. Household opens **Local Price Board** and checks the latest applicable rate.
4. Traders and collectors can use applicable prices when coordinating collections.
5. Collection transactions retain the actual agreed rate rather than retroactively changing historical values.

![Market Intelligence with material price history and published historical quotes](docs/demo-screenshots/market-intelligence.webp)

*The captured market reports are indicative historical demo quotes, not live market rates.*

A dashboard may require its own refresh action to fetch updated data. The price board is a reference; the final payout is based on measured weight and agreed rates.

## 8. Machine learning modules

### 8.1 E-waste intelligence

The household can upload or capture an image of an electronic device. The assessment combines computer vision and structured condition questions.

| Component | Purpose |
|---|---|
| MobileNetV2 | Classify the broad electronic device category |
| YOLO | Object and supported visible-damage detection |
| DeepLab-based smartphone segmentation | Identify relevant image regions at pixel level |
| Rule-based assessment | Combine reported condition and supported model outputs into recovery guidance |

Device classification supports six categories: keyboard, laptop, microwave, mouse, smartphone and television.

**Demo:** Household → E-Waste Intelligence → select a device image → review the detected category → confirm the category if necessary → answer condition questions → view recovery guidance.

#### Demonstration: smartphone with a broken screen

| Device image and input | Preliminary AI assessment |
|---|---|
| <img src="docs/demo-screenshots/ewaste-upload.webp" alt="Upload damaged smartphone photograph" width="340"> | <img src="docs/demo-screenshots/ewaste-classification.webp" alt="Smartphone classification and segmentation result" width="340"> |

The captured inference suggests **smartphone** with a model score of **99.99%**, and marks **50.7% of photo pixels** during experimental segmentation. Neither number is a validated dataset accuracy or damage severity score.

![Condition questions and recommended professional inspection pathway](docs/demo-screenshots/ewaste-recommendation.webp)

The reported partially working device, moderate damage, and no liquid exposure led to a recommendation for professional inspection.

The assessment is decision support, not a certified safety diagnosis. Segmentation does not measure damage severity, and classification confidence is not equivalent to independently measured accuracy. Damaged batteries and potentially hazardous components require appropriate professional handling.

### 8.2 Scrap quantity forecasting

The forecasting module predicts the expected scrap quantity in kilograms for the next seven days, by locality and material.

The modelling workflow includes historical or prototype data preparation, feature construction, model training/comparison, evaluation and exporting predictions. The release API serves the saved V2 forecast CSV; it does not retrain the model on every request.

#### Local model evaluation

The following cross-validation results were reported by the project's local `model_comparison.csv`. They are development evaluation figures, not a guarantee of accuracy on real-world demand.

| Model | CV MAE ↓ | CV RMSE ↓ | CV R² ↑ |
|---|---:|---:|---:|
| Extra Trees | **1.4525** | 3.1450 | 0.8365 |
| Four Week Average Baseline | 1.4952 | 3.1502 | 0.8354 |
| Elastic Net | 1.4966 | 3.0982 | 0.8410 |
| Random Forest V2 | 1.4984 | 3.2238 | 0.8280 |
| Original Random Forest | 1.5014 | 3.2229 | 0.8281 |
| Ridge Regression | 1.5065 | **3.0970** | **0.8412** |
| HistGradientBoosting | 1.5308 | 3.3318 | 0.8164 |
| Gradient Boosting | 1.5383 | 3.3685 | 0.8126 |
| Previous Week Baseline | 1.8864 | 4.0374 | 0.7300 |

- **MAE:** Mean absolute prediction error; lower is better.
- **RMSE:** Gives greater weight to larger errors; lower is better.
- **R²:** Measures explained variation; higher is better.

Extra Trees gives the lowest MAE in this comparison, approximately 22.99% lower than the previous-week baseline. Ridge Regression gives the highest R² and lowest RMSE. These are regression metrics, not classification accuracy percentages.

The committed V2 demo forecast covers 12 synthetic localities × 12 materials (144 predictions) for 28 December 2026–3 January 2027. It is explicitly a synthetic prototype and should not be presented as measured Ballari demand. The release handoff notes that the saved V2 model weights and validation artifacts from the laptop are not bundled in the release.

**Demo:** Admin → Predictive Analytics → review locality and material forecasts. API: `GET /api/forecast` and `GET /api/forecast/{locality_id}`.

### 8.3 DBSCAN pickup clustering

Density-Based Spatial Clustering of Applications with Noise (DBSCAN) groups nearby compatible collection requests without specifying the number of clusters in advance.

- Uses GPS coordinates and Haversine distance.
- The default cluster radius is 500 metres, with at least 2 samples.
- Eligible pending requests must be compatible in locality, date, time slot and material combination.
- Requests that cannot form a qualifying group are labelled as noise.
- The resulting groups support collection planning; DBSCAN is not a shortest-route optimizer.

![Stored DBSCAN clusters view with Run DBSCAN button, map, noise and unclustered counts](docs/demo-screenshots/dbscan-clusters.webp)

*Actual captured result: 3 mappable requests, 0 stored clusters, 2 noise points and 1 unclustered request. Radius: 500 m; minimum samples: 2. A valid group requires enough nearby compatible requests; the screenshot is not a positive-cluster demonstration. The unclustered request had not been assigned a stored cluster or noise label in the displayed result.*

**Demo:** Create at least two eligible pending test pickups within 500 metres with matching locality, date, time slot and materials. Open the Admin geospatial/collection intelligence view, choose **Run DBSCAN**, and inspect the stored clusters and noise counts. A larger compatible sample is useful for demonstrating how grouping can reduce separate collection trips.

API: `POST /api/pickups/cluster` and `GET /api/platform/intelligence/clusters`.

DBSCAN is an unsupervised method, so a generic classification accuracy percentage is not an appropriate evaluation metric.

## 9. Revenue and rewards

ScrapWise records platform fees and household rewards separately from the agreed scrap value.

| Mode | Working logic |
|---|---|
| Local separate-fee demo | A test booking is verified by admin; no real money moves. The household receives the agreed scrap value in the accounting workflow without an additional deduction. |
| Manual verification (configured deployment) | Admin verifies an externally received booking fee against the request and reference; not an automated payment gateway. |
| Legacy settlement | The accepted convenience fee is withheld from the household payout and forwarded by the trader. Historical settlement records remain available. |

The local demonstration also displayed legacy settlement totals of two completed pickups, ₹1 in withheld demo fees and ₹0 recorded paid. These figures are test records, not actual earned revenue.

Household rewards are handled through eligible campaigns, wallet/ledger records and coupon issuance or redemption rules. A configured reward does not guarantee an issued coupon; eligibility and issuance conditions must be satisfied.

![Household rewards wallet showing simulated credit balance and reward history](docs/demo-screenshots/household-rewards.webp)

*Demo wallet: ₹15 simulated promotional credits, consisting of ₹5 Welcome Reward and ₹10 Green Contributor. No coupons were available and no credits had been redeemed. These simulated credits cannot be withdrawn or transferred as cash.*

**Demo policy:** No real financial transactions are performed. The repository's [integration handoff](docs/DEMO_INTEGRATION_HANDOFF.md) explains fee modes and known commercial rollout limitations.

## 10. MongoDB data design

All roles use the same database through FastAPI. The local demonstration used a dedicated MongoDB test database with a writable replica set.

| Collection | Data stored |
|---|---|
| `users`, `auth_sessions` | Accounts, roles and sessions |
| `pickup_requests` | Pickup details, assignment and status |
| `collection_transactions` | Measured weights, agreed rates and confirmation |
| `scrap_prices` | Locality/material prices and effective dates |
| `trader_inventory_receipts`, `trader_inventory_balances`, `trader_inventory_movements` | Stock receipts, balances and movement history |
| `platform_materials`, `platform_localities` | Material and locality configuration |
| `household_reward_wallets`, `household_reward_ledger`, `reward_campaigns` | Reward records and campaigns |
| `issued_coupons`, `coupon_redemptions` | Coupon issuance and redemption |
| `platform_fee_assessments`, `platform_fee_payments` | Legacy fee accounting |
| `admin_audit_logs` | Administrative actions |

MongoDB stores operational data; model weights and generated forecast CSVs are kept in the ML project structure, not in user documents. Database credentials and session tokens must remain private.

## 11. Repository structure

```text
ScrapWise/
├── backend/                  FastAPI application, authentication and tests
│   └── app/
│       ├── auth/
│       ├── routers/
│       ├── services/
│       ├── database.py
│       └── main.py
├── lib/                      Flutter application
│   └── features/             Role dashboards and feature modules
├── ml/
│   ├── ewaste_classification/
│   └── scrap_forecasting/
├── docs/                     API, setup, demo screenshots and integration documentation
├── test/                     Flutter tests
├── requirements-deploy.txt
├── Dockerfile
└── README.md
```

## 12. Running the project locally

The project requires Python with compatible ML dependencies, Flutter, a writable MongoDB replica set, the required model files and authorized test accounts. The following is the Windows PowerShell startup procedure for the existing local demo environment; a fresh installation must first follow the repository setup and database preparation instructions.

### Initial installation (new environment only)

```powershell
git clone https://github.com/Safa-Mahin7/ScrapWise.git
cd ScrapWise
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements-deploy.txt
flutter pub get
```

Check the model files and install any separately required weights or dependencies according to the ML module documentation. Do not delete an existing working environment.

### Terminal 1 — MongoDB

Start the existing local MongoDB replica set using its configured data directory and port. The documented demo expects a writable primary at port `27028`, replica set `scrapwiseTestRs`, database `scrapwise_android_manual_test`. Do not point the local demo at a production database.

Follow [Local Android OTP / database setup](docs/LOCAL_ANDROID_OTP.md) for local-only database preparation, including the required unique transaction index and optional test registration configuration. Existing verified test accounts can sign in without registering again.

### Terminal 2 — FastAPI

From the project root, with the local database prepared:

```powershell
$env:SCRAPWISE_ENV = 'development'
$env:MONGODB_URI = 'mongodb://127.0.0.1:27028/?replicaSet=scrapwiseTestRs&directConnection=true'
$env:DATABASE_NAME = 'scrapwise_android_manual_test'
$env:SCRAPWISE_CORS_ORIGINS = 'http://localhost:3000,http://127.0.0.1:3000'
$env:SCRAPWISE_BOOKING_PAYMENT_MODE = 'demo'
.\.venv\Scripts\python.exe -m uvicorn backend.app.main:app --host 127.0.0.1 --port 8000
```

The separate booking-fee demo mode is restricted to the designated Windows development configuration; consult the integration handoff and use the existing verified configuration if more prerequisites apply. Do not set any live payment recipient for the academic demo.

- API documentation: http://127.0.0.1:8000/docs
- Health check: http://127.0.0.1:8000/health

### Terminal 3 — Flutter web

```powershell
flutter run -d web-server --web-port=3000 --dart-define=API_BASE_URL=http://127.0.0.1:8000
```

Open http://localhost:3000 in a browser. Use separate browser profiles for the four roles to avoid sharing session storage. Keep the database, API and frontend processes running.

The captured demo used port 3001. If using that port, the API's configured CORS origins must also include it, and the Flutter web port must match.

### Check connectivity

```powershell
Invoke-RestMethod http://127.0.0.1:8000/health
Invoke-RestMethod http://127.0.0.1:8000/api/forecast
```

A successful health response confirms database connectivity. A successful forecast response confirms access to the saved predictions. Protected endpoints require authorized accounts.

## 13. Testing and current status

The academic demonstration was performed locally using the shared FastAPI backend and a dedicated MongoDB test database. The team reported that the four roles were opened and the faculty demonstration was completed.

The repository handoff records earlier automated backend and Flutter test runs and a successful synthetic DBSCAN regression. The local screenshots show real views for all four roles, a confirmed collection report, smartphone assessment and the small-sample clustering result. They do not independently establish that every end-to-end feature, cloud revision, payment configuration or model has been revalidated on the latest commit.

The project has an existing Azure Container Apps deployment configuration; the academic demo described here was local. Hosted authentication, database connectivity and full end-to-end readiness must be verified before claiming a production-ready release.

## 14. Additional documentation

- [API contract](docs/API_CONTRACT.md)
- [Local development and OTP configuration](docs/LOCAL_ANDROID_OTP.md)
- [Integrated demo handoff and known limitations](docs/DEMO_INTEGRATION_HANDOFF.md)
- [Development history and contributors](https://github.com/Safa-Mahin7/ScrapWise/graphs/contributors)

## 15. Development team

Developed collaboratively by students of Computer Science and Engineering (Data Science), Ballari Institute of Technology and Management.

- Safa Mahin
- Sindhu N
- Mehnaaz

The GitHub commit history and contributor graph contain the team's individual recorded contributions.

---

**ScrapWise — Making scrap collection more transparent, organized and data-driven.**
