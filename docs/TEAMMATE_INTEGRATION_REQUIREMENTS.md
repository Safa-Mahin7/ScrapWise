# Teammate integration and platform merge

## Merge boundary and branch

The platform work is based on `dd070bb` from `feature/auth-identity`. It includes the four role dashboards, identity, catalog and locality overlays, pricing, Trader dispatch, Collector history and Trader inventory. Safa owns the final integration and the collection/forecast algorithms. Sindhu owns e-waste inference. No teammate branch was merged or modified during this handoff.

1. Review and commit the intended platform paths on `feature/platform-dashboards-inventory` before publishing that branch. Review the full working tree because much of the completed platform code has never been committed, including the current routers, dashboards, translations, tests and docs. Leave local credentials, OTP files, live data, logs and build outputs outside the commit.
2. Safa should fetch the reviewed platform branch and both teammate branches into a separate integration branch. Resolve shared backend entry-point conflicts by retaining auth, platform, pricing and inventory registrations alongside teammate routers. Retain the existing transaction and pickup API contracts, authenticated route guards, startup index verification and all four active Flutter role routes. Avoid accepting either side wholesale in `backend/app/main.py`, pickup routes, `lib/app/router.dart`, shared configuration or dependency files.
3. Keep dependencies for platform and ML compatible in the shared environment. Run backend integration tests on an isolated replica set, Flutter analysis/tests and web build. Compare FastAPI OpenAPI before and after merging. Complete the authorized four-role manual check before claiming live verification.

## Data and constraints

The collection-level inventory, field types, observed indexes and logical Mermaid diagram are in [the database audit](DATABASE_ARCHITECTURE_AUDIT.md). Counts were rechecked after the platform restart: 18 collections and 30 documents, comprising four users, 15 sessions, one redeemed Trader invitation, three bookings, three published prices, one cluster run and three audit events. One each of Household, Trader and Admin is active and phone-verified. There is no active Collector, assigned pickup, transaction or inventory document. Existing real prices only cover one published batch; versioning, reports and movement writes are verified in isolation.

The ownership fix adds `pickup_requests.assigned_trader_id` and `assignment_history[].trader_id` on new assignments. `assigned_by_user_id` and `assignment_history[].actor_user_id` still record the assigning Admin or Trader. The owning Trader is the assigned Collector's inviting Trader, independently of the actor. A receipt requires a confirmed transaction, its claimed pickup, a matching Collector and the owning Trader. Rows without the new field use a read-time fallback only when the assigned Collector belongs to the Trader and the recorded actor was that Trader or a recognized Admin. Explicit ownership must agree with Collector membership. An explicit null/mismatch or unresolved legacy actor grants no inventory ownership. The Admin inventory query applies compatible rules. No historic rows were backfilled and no new indexes were needed for this correction.

Retain unique user IDs and mobiles, sparse unique Google subjects and activation IDs, unique invitation credential digest and sparse pending mobile, auth TTL indexes, unique `collection_transactions.request_id` and scoped price uniqueness/version checks. Receipt `_id` is transaction:line, movement `_id` is Trader:operation and balance `_id` is Trader:material; related secondary indexes support dashboard queries. One MongoDB transaction protects receipt, balance and ledger writes. Negative movements compare against available grams, replay compares operation payload, and receipts are capped at confirmed line weight. These are physical stock records. Household transaction rates stay independent of market references and stock sales.

## API and RBAC preservation

Active verified account sessions use the shared Bearer dependency. Admin access still requires explicit capability names. Paths below share the stated prefix.

| Prefix | Methods and routes | Scope |
|---|---|---|
| /api/auth | POST register/household, google/register, google/login, google/link, trader/apply, otp/resend, otp/verify, login, refresh, logout, password/forgot, password/reset, mobile/change/request, mobile/change/resend, mobile/change/confirm; GET me | Public bootstrapping uses existing OTP/password/Google verification. Account/session changes bind to current identity or grant. |
| /api/auth | POST collector/invitations, admin/collector/invitations, admin/trader/invitations; POST collector/activate/request-otp, collector/activate, trader/activate/request-otp, trader/activate | Active Trader for own invitation; `accounts:manage` for Admin invitations; role-bound activation requires invitation and mobile OTP. |
| /api/auth/admin | GET overview, users, invitations, pickups, capabilities; POST traders/{user_id}/approve and /reject | Account operations require `accounts:manage`, pickup listing requires `pickups:read_all`; capabilities is current Admin. |
| /api/platform/admin | GET overview, audit-logs, pickups, reports; POST users/{user_id}/suspend and /reactivate | Overview filters by permission; account management and logs use `accounts:manage`; pickup list uses `pickups:read_all`; reports use `transactions:read_all`. |
| /api/platform | GET materials, localities, ewaste/partners; POST admin/materials, admin/localities/service-area; GET/POST admin/ewaste/partners; POST admin/ewaste/partners/{partner_id} | Authenticated shared reads; `accounts:manage` for Admin settings. |
| /api/platform | POST trader/service-request; GET trader/profile, trader/opportunities, trader/collectors, trader/workspace, trader/analytics; GET and POST admin/traders/{trader_id}/service-request; POST admin/traders/{trader_id}/service-area | Trader scoped to own profile/team/eligibility; Admin requires `accounts:manage`. |
| /api/platform/collector | GET pickups, history, history/{transaction_id}/receipt | Own assigned work and transaction state only. |
| /api/platform | GET trader/inventory and admin/inventory; POST trader/inventory/movements | Own Trader stock/read/write; Admin read requires `transactions:read_all`. |
| /api/prices | GET published, history, my-reports, submissions; POST report, submissions/{price_id}/approve, submissions/{price_id}/reject, publish, publish-batch, corrections/{price_id} | Role/stage-scoped reads; Trader own reports; Admin moderation/publication/correction requires `prices:manage`. |
| /api/platform/intelligence | GET clusters, evaluation, quality | Admin permissions `pickups:cluster`, `pickups:read_all`, `accounts:manage` respectively. Quality response filters restricted counts. |
| /api/pickups | POST base, {request_id}/assignment, cluster; GET my, pending, heatmap, localities/ballari | Household submission/history, scoped pending work, own-team Trader assignment or Admin with `pickups:assign`, Admin heatmap/cluster permissions. |
| /api/transactions | POST base, {transaction_id}/confirm and /dispute; GET my and confirmed-weekly | Authorized assigned Collector/own-team Trader or permitted Admin recording; Household decisions and own read; weekly export is Admin `transactions:read_all`. |

See [auth contract](AUTH_API_CONTRACT.md) for account security and [API contract](API_CONTRACT.md) for operational payloads. Live OpenAPI is authoritative for current methods and schemas.

## Forecast integration for Safa

`GET /api/transactions/confirmed-weekly` is protected by `transactions:read_all`. It returns a JSON array of aggregate rows with `locality_id`, `material_type`, `week_start_date` (ISO Monday in Asia/Kolkata from weighed_at), `actual_collected_kg` (aggregate of measured line weights), `confirmed_transaction_count`, `participating_households_count` (distinct households), and `data_source: real_collector_transaction`. Only confirmed, real-source transaction rows are selected. The current count increments per matching material line, so a transaction that repeats a material may contribute more than once to that count. No raw household IDs or contact/coordinate data are exported. Empty input returns an empty list. Align material spelling and legacy date/quantity handling before training. Confirm the intended count definition with Safa.

Keep the real-data job separate from the existing `synthetic_prototype` file until it has enough actual confirmed input and validated locality/material mappings. Preserve response compatibility for Admin and Trader forecast clients, including locality/material totals, explicit start/end, source and forecast type. Expose refresh time/provenance when agreed. Safa owns scheduling the seven-day refresh, material/locality validation, DBSCAN and heatmap checks and final merge. The current server still serves the historical demo CSV for 9–15 November 2026. There is no live forecast claim.

## E-waste integration for Sindhu and Safa

The current Flutter client submits multipart POST `/api/e-waste/assessments` with the image and `household_id`. Optional fields are `device_brand`, `device_model`, `device_age_years` and `user_reported_issues`. Authorize using the verified Household session and validate the supplied identity. The response contract expects `assessment_id`, `household_id`, `predicted_device_type`, `condition`, numeric `confidence`, `recommended_action`, `recoverable_materials` and `assessment_status`. Material entries use `material`, nullable numeric `estimated_quantity` and `unit`. Expected action values are repair, resale, recycle and manual_inspection. Agree response semantics for questionnaire-only flows and unsupported material estimates before wiring; avoid fabricated data. The separate recovery-partner directory is already registered.

Sindhu's remote `feature/ewaste-ml` head was verified without fetching or merging. Per the team update it contains device classification, smartphone damage segmentation, laptop/keyboard/mouse YOLO assessment, TV/microwave questionnaire, Streamlit inference and trained assets. Material composition, recovery estimates and authenticated FastAPI integration are pending. Decide model artifact delivery, supported upload formats/limits, privacy/retention and assessment persistence together before integration. The running platform still has no assessment route.

## Environment and startup

Use the existing Python virtual environment and `requirements.txt` / `requirements-auth-dev.txt` and Flutter packages from `pubspec.yaml` and its lockfile. The MongoDB server must be a writable replica set for atomic receipt, price-batch and transaction operations. Keep cloud credentials and provider configuration outside source control. Apply an initial unique transaction request index only after a duplicate preflight when setting up a new target; the current database already has it. See [local OTP documentation](LOCAL_ANDROID_OTP.md) for the secret setup and private delivery location and [Google Web configuration](GOOGLE_AUTH_WEB_SETUP.md) for the existing client/audience configuration.

From the platform repository root in Windows PowerShell:

```powershell
$env:MONGODB_URI='mongodb://127.0.0.1:27028/?replicaSet=scrapwiseTestRs&directConnection=true'
$env:DATABASE_NAME='scrapwise_android_manual_test'
$env:SCRAPWISE_ENV='development'
$env:AUTH_SMS_PROVIDER='local_file'
$env:AUTH_LOCAL_OTP_ENABLED='1'
$env:PYTHON_DOTENV_DISABLED='1'
# Configure AUTH_OTP_SECRET as described in LOCAL_ANDROID_OTP.md before requesting an OTP.
.\.venv\Scripts\python.exe -B -m uvicorn backend.app.main:app --host 127.0.0.1 --port 8000
```

From a separate terminal use the existing Google define if applicable:

```powershell
flutter run -d chrome --web-port=3000 --dart-define=API_BASE_URL=http://127.0.0.1:8000
```

The local static alternative is `flutter build web --no-pub --dart-define=API_BASE_URL=http://127.0.0.1:8000` then `.\.venv\Scripts\python.exe -m http.server 3000 --bind 127.0.0.1 --directory build/web`. Use only one web listener. For live inspection after a rebuild, hard refresh `http://localhost:3000/`. Inspect `http://127.0.0.1:8000/health` and `/openapi.json` first. Use the local OTP provider only in the authorized development environment.

## Live four-role checkpoint

Stop before making writes until the owner authorizes the exact accounts, records and genuine price/collection data. Isolated test runs do not count as this check.

1. Open the local web app and sign in as the development Admin. In Daily Market Prices publish authorized observed buying rates with actual effective date and source. Compare the published amount and history against the Household board. Preserve existing entries and use correction history for an authorized correction.
2. Sign in as the verified Household. Use an already authorized real booking or create an approved genuine Community Collection request in the Trader's service area. Record only a private reference for correlating the workflow. Open Trader Pickup Opportunities and confirm the matching request is visible without disclosing private details.
3. With authorization, invite an intended Collector from the same Trader's team. Deliver the one-time invitation securely. Have the Collector submit activation, read the private local OTP using the documented operator procedure, and enter it manually. Keep the OTP and credentials off chat, files committed to Git and screenshots. Stop here if identities, authorization or manual OTP are unavailable.
4. Sign in as Trader and assign the selected request to that active Collector. Sign in as Collector and check My Pickups. Enter actual measured weights and agreed rates, submit once and confirm that History shows awaiting Household confirmation.
5. Sign in as the requesting Household and confirm in My Pickups. Sign in as Trader, verify the line under pending receipts, enter actual physically received weight, and confirm the movement and resulting balance. If physically partial, record the real discrepancy reason.
6. Sign in as Admin and compare the movement, weight and balance under Inventory Monitoring. Use read-only database checks for the pickup owner and actor, transaction status, source receipt, signed movement and balance. Check stock-out or adjustment only if separately authorized with actual quantities.

## Known limitations

The live database has no Collector or inventory chain to verify. The audit's broader work remains: catalog overlay propagation, transaction input validation with Safa, legacy index and timestamp planning, audit atomicity and provenance, invitation retention/recovery, reconciliation tooling and model integration. The platform restart required no data migration. No dashboard layout was changed by the ownership correction.
