# ScrapWise v2 integration handover

`integration/scrapwise-v2` is the proposed new platform integration baseline. It carries the existing history through `dd070bb` and the complete updated platform. Treat it as the starting point for Safa's integration branch. It does not replace the earlier branches or contain the unmerged e-waste feature.

## Included application

- Flutter Web and Android source, with Admin, Household, Trader and Collector dashboards, assets, five language catalogs and generated localization source. Existing account and session routing are shared.
- FastAPI registration, authentication and RBAC, Trader and Collector invitations, Trader service coverage, assignment and household-confirmed weighing, price publication and history, Collector history and receipt visibility, plus physical inventory and Admin monitoring.
- One MongoDB replica-set database for persistent records. Stored availability and discovery use authorized pickup records. Administrative monitoring derives counts and summaries from the same data.
- Existing heatmap, DBSCAN, demo forecasting artifacts and API contracts. The historical forecast remains explicitly synthetic. The e-waste partner directory and Household assessment client are included. Inference is pending.
- Python and Flutter dependency manifests, test coverage and setup documentation. Build output, caches, credentials and local database records are outside the source snapshot.

[Database inventory, observed indexes and Mermaid relationships](DATABASE_ARCHITECTURE_AUDIT.md) · [API, RBAC and startup contracts](TEAMMATE_INTEGRATION_REQUIREMENTS.md) · [Implementation and verification history](IMPLEMENTATION_PROGRESS.md)

## Data ownership and fixes

Accounts, OTP and sessions use the shared auth data stores. Invitations persist approvals and Collector–Trader membership. Requests retain the Household and assigned Collector. Assignments distinguish `assigned_by_user_id` (actor) from `assigned_trader_id` (owning Trader). Legacy ownership requires Collector membership plus a recognized Admin or the owner as assignment actor. An assigned pickup links to one confirmed or disputed collection transaction. The transaction price is independent of market rates.

The confirmed transaction and line ordinal identify a physical receipt. Receipt, balance and ledger writes commit together. Deterministic document keys, conditional balance updates and the unique transaction request index protect against duplicate collection, replay and negative stock. Price publications retain effective dates and history, with atomic batch audit logging. The approved development database has 18 collections. Its account, pickup, price and audit records were preserved. It has no active Collector, assigned pickup, transaction or inventory movement, so authenticated four-role write-through verification remains pending.

Collector history and receipt paths are verified in the running 86-path OpenAPI. The stale backend was refreshed and the web listener served the rebuilt bundle. The most recent application verification passed 125 backend and 125 Flutter tests, with clean analysis and a successful web build. The integration packaging did not change application behavior. [Live verification steps and manual OTP checkpoint](TEAMMATE_INTEGRATION_REQUIREMENTS.md#live-four-role-checkpoint)

## Startup

Use the repository root and existing Python environment, or create a virtual environment and install `requirements.txt` and `requirements-auth-dev.txt`. Run `flutter pub get`. Use the approved writable local MongoDB replica set and valid transaction index. Configure `AUTH_OTP_SECRET` privately before requesting any OTP. Preserve the existing Google client/audience configuration when testing Google sign-in.

```powershell
$env:MONGODB_URI='mongodb://127.0.0.1:27028/?replicaSet=scrapwiseTestRs&directConnection=true'
$env:DATABASE_NAME='scrapwise_android_manual_test'
$env:SCRAPWISE_ENV='development'
$env:AUTH_SMS_PROVIDER='local_file'
$env:AUTH_LOCAL_OTP_ENABLED='1'
$env:PYTHON_DOTENV_DISABLED='1'
.\.venv\Scripts\python.exe -B -m uvicorn backend.app.main:app --host 127.0.0.1 --port 8000
```

From another terminal run `flutter run -d chrome --web-port=3000 --dart-define=API_BASE_URL=http://127.0.0.1:8000` with the existing Google Web define where configured. Visit `/health` and `/openapi.json` on port 8000 before opening the four dashboard routes. [Private OTP setup](LOCAL_ANDROID_OTP.md) · [Google Web setup](GOOGLE_AUTH_WEB_SETUP.md)

## Merge strategy and pending integrations

Safa should start a separate integration branch from the published baseline. Preserve router registrations, dependency constraints, four role routes and existing authenticated pickup/transaction contracts while merging teammate contributions. Keep release fixtures and real data separate. Run isolated replica-set and Flutter tests after conflict resolution, then perform the authorized four-role walkthrough.

Safa owns the real-data forecast integration. The protected confirmed-weekly export provides material/locality/week weights with source labels and no identifying Household data. Validate geography, material normalization, duplicate line counts and refresh cadence before switching from the historical synthetic forecast. Keep the existing DBSCAN and heatmap algorithms and validate with authorized data.

Sindhu's e-waste branch contains her separate inference implementation. Material composition, recovery estimation and the authenticated FastAPI/multipart integration remain pending. Wire the shared Household client to the agreed response and storage contract. Keep model ownership with Sindhu and the final merge with Safa. [Forecast and e-waste integration contracts](TEAMMATE_INTEGRATION_REQUIREMENTS.md)

## Earlier branch comparison

GitHub refs were refreshed without merging. Before the baseline commit, the local ancestry had the following differences.

| Remote branch | Head | Local-only / remote-only commits | Integration decision |
|---|---|---:|---|
| feature/auth-identity | dd070bb | 0 / 0 | Direct parent of the complete platform snapshot. Keep the shared auth contracts and role-bound sessions. |
| feature/frontend | 701fb52 | 5 / 0 | Frontend and authentication foundations are already in the ancestry. The current dashboard implementation extends those foundations. |
| feature/scrap-ml | 617f4ee | 7 / 0 | Existing forecasting, DBSCAN and collection sources are already in the ancestry. Safa's real-data pipeline integration is pending. |
| feature/ewaste-ml | eeb621f | 8 / 2 | Two unmerged commits add the Streamlit classifier and trained Keras/YOLO weights. Integrate separately with Sindhu and Safa. Model binaries were not fetched for this comparison. |

The release audit checked candidate source, test and documentation paths, the Household image metadata, and inherited ML artifacts. Existing survey data has no contact column or detected email/mobile entries, and synthetic outputs remain separately labeled. No local database export, OTP delivery file, environment file, credential or build artifact entered the intended snapshot. Phone-shaped test literals and schema examples are illustrative.
