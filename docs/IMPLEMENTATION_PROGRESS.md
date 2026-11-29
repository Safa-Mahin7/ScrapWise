# ScrapWise implementation progress

## Phase A — Baseline

| Area | Initial state | Verification |
| --- | --- | --- |
| Authentication, account onboarding, pickup and transaction APIs | Existing implementation and regression suite | Backend baseline: 117 passed, 2 warnings |
| Household booking, activity and community map | Existing frontend | Flutter baseline launched |
| Daily prices | Unregistered router with syntax error. Correction body misplaced inside audit code. Household price fetch returned an empty list. | Defects reproduced by inspection |
| Platform management and dispatch | Unregistered router. Missing profile restrictions and cluster scoping. | Existing assignment uses an atomic compare-and-set |
| Trader and Collector dashboards | Assigned pickup lists. Trader invitation flow. | Pricing, dispatch UI, maps and weighing UI pending |
| Forecasting, clustering and e-waste | Existing forecasting and DBSCAN. Separate e-waste model integration. | Reuse current APIs and coordinate contract changes |

## Backend recovery

- Repaired price router import and correction placement. Registered both routers and generated OpenAPI successfully with 72 paths.
- Added daily publication uniqueness, role-scoped public fields, deterministic version selection, append-only corrections, timezone-aware observations and Ballari effective dates.
- Added verified, admin-managed Trader service profiles and privacy-safe opportunities. The existing assignment route now checks the same eligibility before the first Trader assignment and records assignment history. Existing algorithms and API payloads are preserved.
- Restricted stored cluster reads to the existing cluster permission. Kept transaction reporting behind the transaction permission.
- Backend recovery used source and fixture checks. The later startup smoke test applied additive indexes to the approved local database.
- Continued through pricing, maps, dispatch, and administration in the phases below.

## Phase B — Daily market prices

- Pricing routes cover publication, history, Trader reports, report review and corrections. Records use INR, an aware observation time and a Ballari effective date. The daily unique publication key includes material, grade, locality, market stage, effective date and version. Actors, review outcomes and correction reasons are stored with their records.
- The shared price board is connected on all four dashboards. Admin and Trader have a management page. Admin publication requires the explicit `prices:manage` permission. Bootstrap permissions remain as provisioned.
- The MongoDB regression fixture verified read restrictions, private source-reference redaction, Trader report isolation, one winner for concurrent corrections, preservation of history and unchanged transaction amounts.
- Main files include `backend/app/routers/scrap_prices.py`, `backend/app/schemas/scrap_price.py`, `backend/app/services/scrap_price_service.py`, `lib/features/prices/market_price_management.dart`, and the existing Household board and service.

## Phases C–E — Maps and collection operations

- Admin Collection Intelligence uses the existing live pending-demand and synthetic forecast APIs plus permission-gated stored DBSCAN summaries. Demo rows without verified geographic mapping remain a labelled list. No new forecast or clustering algorithm.
- Traders see only eligible locality summaries until assignment. Their map uses existing locality reference coordinates. Collector and Trader team maps use authorized assigned records. Existing Household community map and booking remain in place.
- Admin verifies Trader service profiles. Traders assign directly to an eligible Collector on their own team in one existing assignment call. Claim and assignment are a single atomic operation. Collector weighing calls the existing transaction API. Household confirmation and disputes remain in My Pickups.
- The replica-set regression verified one HTTP assignment winner, one conflict and one stored assignment-history entry. An offline regression verifies that an unverified Trader cannot assign a request.
- Main files include `backend/app/routers/platform.py`, `backend/app/services/trader_dispatch.py`, `backend/app/routers/pickup_requests.py`, `lib/features/admin/collection_intelligence.dart`, `lib/features/maps/collection_map.dart` and `lib/features/auth/screens/collection_operations.dart`.

## Phase F — Platform administration

- Admin account status, service profiles, material/locality settings, recovery partners, audit history and collection reports have connected screens. Reports require the explicit transaction-read permission and count only confirmed collections for material weights and performance. E-waste assessment still depends on the teammate's service.
- Main files include `lib/features/admin/account_actions.dart`, `lib/features/admin/platform_settings.dart` and the existing Admin dashboard and API client.

## Verification checkpoints

- Original backend baseline: 117 passed, 2 warnings. Final backend suite: 120 passed, 1 existing Starlette deprecation warning. Isolated replica-set cases cover duplicate observation and correction concurrency, scoped dispatch, one-winner assignment, account status, confirmed-only reporting, and recovery partner verification.
- FastAPI lifespan smoke test passed with the approved loopback MongoDB replica set and `scrapwise_android_manual_test`. Verified /health, 74 OpenAPI paths and unauthenticated 401 responses. Startup applied additive indexes only.
- Flutter verification: `flutter analyze --no-pub` returned no issues, `flutter test --no-pub` passed all 89 tests, and `flutter build web --no-pub` succeeded in 114.6 seconds. The final build is in `build/web`. Analysis and build were repeated after the final brace-only lint fix.
- The already-running port 8000 service was still serving the previous route set at inspection. Restart the existing FastAPI process using the established environment in [LOCAL_ANDROID_OTP.md](LOCAL_ANDROID_OTP.md). Restart Flutter Web with its existing API URL and CORS-enabled port. Keep MongoDB running.

   - Terminal 2: stop the old FastAPI instance, retain its existing local database and OTP settings, then run `.\.venv\Scripts\python.exe -B -m uvicorn backend.app.main:app --host 127.0.0.1 --port 8000`.
   - Terminal 3: restart the web runner with `flutter run -d chrome --web-port=3000 --dart-define=API_BASE_URL=http://127.0.0.1:8000` and its existing Google web client configuration.

## Live verification to resume

1. With provisioned accounts, use a price-authorized Admin and configure the Trader's verified localities and supported materials. Use only a real observed rate and source.
2. Submit the rate as Trader. As Admin, verify and publish it. Check Household and Collector indicative rates and both Trader market stages independently. Correct a rate and open history.
3. Book a pickup through the existing Household service card. Confirm it appears in live Admin demand and is eligible for the matching Trader. Check that an unrelated Trader cannot see the record or field coordinates.
4. Assign it to an authorized Collector and check the Collector map and weighing form. Enter actual weight and the agreed rate. Confirm the transaction appears under the original request in My Pickups. Confirm one real transaction and dispute another if authorized. Check that a price correction does not affect the agreed rate.
5. Verify Chrome laptop and mobile layouts, Urdu RTL, and the account and reporting screens with their actual permissions. Live authenticated verification requires provisioned accounts and genuine source data.

## Permissions and remaining integration checks

| Capability | Required identity or permission |
| --- | --- |
| Read current indicative rates | Authenticated account. Household and Collector reads are limited to the Household buying stage. |
| Report a market rate and view own reports | Active, verified Trader |
| Verify, reject, publish, or correct rates | Admin with `prices:manage` |
| Configure Trader service profiles, accounts, catalog and recovery partners | Admin with `accounts:manage` |
| Read operational pickup oversight and live demand | Admin with `pickups:read_all` |
| Read stored DBSCAN summaries | Admin with `pickups:cluster` |
| View transaction reports | Admin with `transactions:read_all` |
| Assign an available request | Trader with a matching verified profile and an active, verified Collector on their team, or Admin with `pickups:assign` |
| Record Collector weighing and Household confirmation | Assigned Collector and owning Household, through the existing transaction API |

- A read-only count in `scrapwise_android_manual_test` found one verified active Admin, one Household, zero Traders, zero Collectors, zero price-authorized Admins and zero published rates. A fully authenticated manual walkthrough needs approved identities, an explicitly authorized price publisher, and real market evidence. The bootstrap Admin retained the account and pickup permissions it already had.
- Existing booking identifiers and validation are preserved. Catalog availability is checked by pricing and Trader dispatch. Applying catalog switches to Household booking still needs integration with the existing pickup contract. Existing verified locality coordinates are read-only.
- The forecast artifact is synthetic. Demo values and material breakdowns are available as lists, with no geographic overlay where verified coordinates are unavailable. External e-waste assessment remains dependent on the separate service.
- Shared maps retain visible OpenStreetMap attribution and the configurable tile URL. Tile errors have an unavailable state in the new operational views. [OpenStreetMap tile policy](https://operations.osmfoundation.org/policies/tiles/)
- There was no separate Collector Simple Mode in the starting source. The weighing form uses the same dashboard and transaction API.

## File inventory for this continuation

| Area | Files |
| --- | --- |
| FastAPI registration and indexes | `backend/app/main.py` |
| Recovered routers, pricing schemas and service | `backend/app/routers/platform.py`, `backend/app/routers/scrap_prices.py`, `backend/app/schemas/scrap_price.py`, `backend/app/services/scrap_price_service.py` |
| Dispatch and Admin read models | `backend/app/services/trader_dispatch.py`, `backend/app/routers/pickup_requests.py`, `backend/app/routers/auth.py` |
| Admin navigation, settings and intelligence | `lib/features/admin/admin_api.dart`, `lib/features/admin/admin_dashboard.dart`, `lib/features/admin/account_actions.dart`, `lib/features/admin/platform_settings.dart`, `lib/features/admin/collection_intelligence.dart` |
| Published and reported rates | `lib/features/prices/market_price_management.dart`, `lib/features/household/models/scrap_price_model.dart`, `lib/features/household/services/household_api_service.dart`, `lib/features/household/screens/prices/scrap_price_board_sheet.dart` |
| Shared maps and role workflows | `lib/features/maps/collection_map.dart`, `lib/features/household/widgets/pickup_map.dart`, `lib/features/auth/screens/role_dashboard_screen.dart`, `lib/features/auth/screens/collection_operations.dart` |
| Localization | Five ARB files and generated Dart localizations under `lib/l10n` |
| Verification | `backend/tests/test_collection_transaction_mongodb.py`, `backend/tests/test_pickup_transaction_rbac_offline.py`, `test/household_dashboard_test.dart` |

Safa-owned code touched only at the existing pickup router's assignment entry point. It retains the same request and response contract and adds first-assignment eligibility and history. The existing pickup state machine, transaction service and schemas, heatmap queries, forecasting model, DBSCAN and e-waste models were reused or preserved.

## Continuation point

Automated gates are complete. Resume at the live verification checklist after explicit permission provisioning and activation of approved Tester identities. Confirm the running FastAPI process serves the new OpenAPI routes before opening the four dashboards. Continue catalog enforcement only with the existing pickup API owner or an approved compatible contract change.

## Admin dashboard follow-up

- The running Flutter listener on port 3000 and FastAPI listener on port 8000 were both launched from this workspace. The Dart source served on port 3000 for the router and Admin dashboard matched ScrapWise_Auth and differed from ScrapWise_Git. Chrome used the expected loopback API on port 8000. Each port had one listener.
- The FastAPI Python process was created at 10:48:36 IST on 28 November 2026, before the current main.py modification at 13:40:27 IST. Its live OpenAPI had 46 paths and returned 404 for the platform routes. An app started from the current workspace against the same approved development database exposed 74 paths. Its capability handler evaluated with the existing Admin's stored permissions returned accounts and pickups true, prices, clusters and reports false. The verification used an in-process identity dependency override for this last check and did not create a session or modify account permissions.
- The previous completion report described routes and screens that existed in source, but the primary navigation exposed only the older module list. Price management and reports vanished for the bootstrap Admin, intelligence was an icon, and material, locality, recovery-partner and audit screens were nested under Account. The active dashboard now exposes named destinations on desktop and in the compact drawer. A lock denotes a permission restriction. Missing capability fields produce a separate stale-API notice. A price-restricted Admin can still open the published price board on a current backend.
- Existing Chrome was on the Admin URL before a cache-bypassing refresh. It returned to the public app entry point without an authenticated capability response. A post-restart authenticated browser check needs the user's regular sign-in.
- Restart both verified listeners from their original terminals to retain the database, OTP and Google configuration. In Terminal 2, launch the workspace with an explicit app directory: `.\.venv\Scripts\python.exe -B -m uvicorn backend.app.main:app --app-dir "C:\Users\mehna\Projects\ScrapWise_Auth" --host 127.0.0.1 --port 8000`. Check live OpenAPI for `/api/platform/admin/pickups` and `/api/prices/published` before testing the dashboard.
- Terminal 3 was using `C:\Users\mehna\dev\flutter\bin\flutter.bat`, Chrome at port 3000, the explicit API define `API_BASE_URL=http://127.0.0.1:8000`, and an existing `GOOGLE_WEB_CLIENT_ID` define. Reuse that Google client configuration and the existing `http://localhost:3000` browser origin.

- The debug server's compiled Admin module still lacked the new navigation symbols. The browser had no controlling service worker, so the fix requires restarting the existing Flutter runner, not clearing browser storage.
- Final follow-up checks: 120 backend tests passed, 91 Flutter tests passed, Flutter analysis was clean, and the web build succeeded. Six Admin-focused tests also passed in Chrome using fixtures through the actual Admin route and compact navigation. The Flutter Windows test server returned 404 for CanvasKit, so the Chrome test instance received the matching renderer assets from the local web build. The original Chrome profile and data were not used for that fixture.

## Authorized development Admin permission update

- Verified the writable local `scrapwiseTestRs` primary at `127.0.0.1:27028`, the `scrapwise_android_manual_test` database, and its single active, verified Admin, `local-bootstrap-admin`.
- Granted `prices:manage` for direct publication, Trader submission review/rejection and audited corrections, `transactions:read_all` for reports, and `pickups:cluster` for reading and generating DBSCAN results. The same MongoDB transaction appended an `admin_permissions_granted` audit entry for that account. `accounts:manage` and `pickups:read_all` were already present. Dispatch override, transaction creation, bootstrap defaults, and every other account were outside the grant.
- The running FastAPI listener reports the approved database and exposes the 74-path API. A fresh read of the Admin document evaluated to true for all five dashboard capabilities. Existing sessions get permissions from MongoDB on each authorized request, and signing in again reloads the dashboard capability snapshot. The relogin and same-token paths passed in isolated fixtures. The local Chrome reload supplied no authenticated capability response.
- Added a localized effective-date picker to the Admin direct-publication form and a confirmed Run DBSCAN action on the authorized cluster layer. The run uses the existing defaults and pending-pickup endpoint. No live clustering job was started.
- The expanded pricing replica-set fixture passed direct publication, explicit date, quality/stage and locality, Trader report approval and rejection, versioned correction and history, role-filtered reads for all four roles, and Household/Trader direct-write denials. Confirmed transaction amount remained 42 in the fixture after publication and correction. The backend suite passed 120 tests. The development database still contains zero published reference rates and has no active Trader or Collector, so end-to-end testing with those live roles and real market evidence remains pending.
- The permission change itself does not require a FastAPI restart. Restart Flutter Web with its existing Google/API defines to load the new controls, then sign in as Admin. Use Daily Market Prices, then Manage market prices, then Record market rate for the first verified observation.
- Final Flutter checks passed: clean analysis, 93 tests, successful web build. The signed-in dashboard was reported open in Chrome, but the browser target available to the verifier remained at the public entry point. The live authenticated capability response was not captured.

## Daily pricing workflow correction

- The Community Collection booking selector uses `ScrapMaterial.standardMaterials`. The daily price editor and Local Price Board now reuse those exact 12 IDs, names, icons and six categories. The existing backend registry matches those IDs after case normalization, including the booking ID `PET_plastic` and MongoDB ID `pet_plastic`.
- Direct Admin publication now uses a category-wise editor with previous rates, publication dates, price differences, drafts, search and a changed-only filter. Eligibility still comes from existing catalog settings. Default scope is standard grade, Ballari market and Household buying. Locality, quality and Trader buying/selling remain in expandable controls. The review dialog captures shared source information and publishes one batch. Changing the effective date refreshes the baseline while carrying the edits forward for review.
- `POST /api/prices/publish-batch` requires `prices:manage` and publishes prices and their audit record in one MongoDB transaction. Expected price IDs detect stale edits. The existing unique index prevents conflicting versions. Unchanged rates are skipped, and same-day changes create a new version. Existing transaction storage is outside this operation.
- Existing Trader report/review/correction endpoints remain in use. Daily Market Prices and Market Intelligence share real publication history and a material/scope price chart. Activity Logs moved to Account and Security with the existing permission and audit endpoint.
- No live development price was written. Isolated MongoDB tests exercised mixed changed and unchanged rates, invalid input, duplicate IDs, same-day history, conflicting writes, role-filtered reads and unchanged transaction amounts. Restart FastAPI to load the batch endpoint and Flutter Web to load the editor.

The booking model has one category level and material rows.

| Category | Existing booking materials and IDs |
| --- | --- |
| Paper | Newspaper (`newspaper`), Old Books & Notebooks (`old_books`), Cardboard & Cartons (`cardboard`) |
| Plastic | PET Plastic Bottles (`PET_plastic`), Mixed / Hard Plastic (`mixed_plastic`) |
| Metal | Iron & Cast Iron (`iron`), Steel & Stainless Steel (`steel`), Aluminium (`aluminium`), Copper & Brass (`copper`) |
| Glass | Glass Bottles (`glass`) |
| Textile | Old Textiles / Clothes (`clothes`) |
| Other | Other Dry Scrap (`other`) |
- Final verification: 120 backend tests and 93 Flutter tests passed, Flutter analysis reported no issues, and the web build succeeded. The updated app exposes 75 OpenAPI paths. The running FastAPI process did not yet serve the batch route at the final probe.

## Collection Intelligence corrections

- Demand uses actual authorized pending points aggregated into a fixed geographic grid approximately 250 m on a side at Ballari's latitude. The legend is 1, 2-3, and 4 or more requests per cell, with exact counts on each occupied cell. The existing filters remain available, and locality and material totals include requests without usable coordinates. A request can count toward several materials.
- DBSCAN uses the existing algorithm and configured defaults. The stored-read endpoint joins the latest request-level assignments with their matching summaries, including genuine noise and currently pending unclustered points. The development database had three pending requests, three stored noise assignments and no cluster summaries. Older runs did not record algorithm parameters. New runs record epsilon and minPts without changing how clustering is calculated. The API now excludes MongoDB ObjectIds and non-finite input coordinates from the run response. No development cluster run was initiated.
- The forecast API serves a saved weekly CSV for 9-15 November 2026. The generator targets the next Monday in IST when run, starting after the last synthetic training week (26 October 2026) and recursively estimating intervening weeks. The artifact is historical as of 28 November. Its saved dates are preserved, and the UI distinguishes historical demonstrations from upcoming demonstrations. The weekly artifact has no daily values or verified Ballari geography.
- Collection Intelligence stays inside the dashboard shell. Forecast view adds KPI cards, locality and material comparison charts, period/source details and an expandable sortable table. Demand and cluster maps remain present during refresh and with empty results.

- Final verification: 121 backend tests, 94 Flutter tests and nine Admin tests executed in Chrome passed. Flutter analysis reported no issues. Chrome fixtures exercised the shell, occupied demand cells, noise and unclustered markers on an empty cluster view, historical labels, both forecast charts and table sorting. The Windows runner received its matching local CanvasKit assets after its test server failed to serve them. Live-development checks were read-only and separate from the browser fixtures.

- The Flutter web build succeeded. Restart FastAPI and Flutter Web using the existing local configuration. The final live API probe still returned the previous forecast payload without material aggregates.

## Admin command center redesign

- The Admin-specific theme and grouped, collapsible navigation now keep operational screens and analytics inside the shell. Embedded page navigators retain the shell for price history and report drill-ins. Activity Logs remains under Account and Security.
- The overview uses the existing Admin counts and authorized reports, demand, forecast and price APIs. It shows geographic demand, forecast and market previews, confirmed totals, material composition and recent activity with their original scopes.
- Geospatial Analytics uses the existing demand and DBSCAN layers and retains a Ballari basemap on the forecast tab. The saved forecast remains a historical synthetic demonstration. Predictive Analytics provides a dedicated view of its available weekly locality and material data.
- Market Intelligence uses published rates and paginated, date-filtered history with same-scope comparisons, observed period change and rate standard deviation. It remains separate from the bulk publisher. Collection Analytics extends the existing confirmed-only reports with recovered weight and value, weekly/monthly buckets, material composition, locality quantities and a booking weekday/time-slot matrix.
- Model Performance reads the checked-in metrics and test-prediction artifacts through a permission-checked endpoint. It reports the real held-out sample and period, stored MAE/RMSE/R-squared, signed residual bias, sampled plots, and authorized cluster diagnostics. The source reports a 100% match between its target and current observed quantity. These synthetic evaluation results cannot establish production forecast accuracy.
- Data Quality adds privacy-safe record counts and missing-schedule, invalid-coordinate and unverified-locality indicators. The new endpoints are `/api/platform/intelligence/evaluation` and `/api/platform/intelligence/quality`. Existing accounts, authorizations, MongoDB records, Household layouts, bulk publication and model algorithms were preserved.
- Statistical gaps: the forecast artifact has no daily estimates or verified Ballari coordinates. No known aligned price-and-volume series was wired for correlation, and the evaluation artifacts do not establish a model version. No filled-in confidence intervals or live values were introduced.

- Read-only development data inspection found zero confirmed collection transactions and zero published rates. Populated and empty presentation states were evaluated separately using explicit Admin fixtures. The evaluation artifact contains 2,880 observations for 15 June to 26 October 2026.
- Visual QA found the overview map competing with the full geospatial toolbar. The overview now uses a compact demand preview and leaves filters, layer controls and detailed statistics in Geospatial Analytics.
- Remaining requested scope includes transaction value and completion-time histograms, box plots and aligned price-volume analysis, CSV export, richer data-quality freshness/duplicate checks, and conversion of the management lists to the requested desktop tables and detail drawers. Daily or stacked forecast series and operational actual-vs-predicted forecasts depend on source data that is absent. Existing search, pagination and authorized record actions remain available.

- Chrome visual verification used the actual Flutter renderer with fixture APIs and readable local fonts. Inspected 23 PNGs across the 17 Admin destinations and the responsive states. The overview map was moved into a compact preview, responsive legend overflow was removed, and the dark shell header was corrected for title contrast. The 1440x900 populated viewport, 1920x1080 and 1366x768 empty overview, Kannada tablet, and Hindi, Telugu and Urdu mobile drawers are captured under `.dart_tool/admin-verified`. The Urdu drawer opens from the right. The Chrome basemap tiles were unavailable in the isolated fixture, so geographic overlays were checked against fixture points independently of tile rendering.
- The final project checks included 121 backend tests, 96 Flutter tests, clean analysis, and two Chrome visual tests. Chrome screenshots are fixture verification. No live authenticated Admin session was used for the redesign screenshots.
- The final Flutter web build succeeded in 132.8 seconds. Restart FastAPI and Flutter Web from ScrapWise_Auth using the existing local database, API URL, and Google sign-in settings documented above.

## Daily Market Prices editor regression

- The authenticated Chrome error identified the Newspaper `TextFormField` at `lib/features/prices/daily_price_editor.dart:299:20` in the affected build. The category's `PageStorageKey` was declared at line 447. Flutter's `Expansible` persisted a boolean under that key and its descendant text-field scrollable used the same key to restore a nullable double at `scroll_position.dart:538:90`.
- Category expansion is now tracked by the editor, with stable widget identity and an isolated storage boundary. Rate controllers remain material-scoped. Absent and null rates render as unavailable. Invalid published numeric data disables publication through the load-error state.
- The embedded editor uses the Admin shell heading. The editor has localized material search, a changed-only filter, compact category transitions, and a sticky changed-material count and review/publish action. The existing reviewed batch submission and concurrency baseline IDs are retained.
- The earlier fixture exercised initial rendering and batch submission. The new regression tests close and reopen every category, verify its material rows, and exercise search, draft persistence, invalid rates, and desktop/mobile widths.
- Backend regression suite: 121 passed. The Chrome error was observed on the running local Admin application before the fix.
- Flutter analysis passed with zero issues, all 101 Flutter tests passed, the web build succeeded, and both category interaction regressions passed under Chrome's web runtime.
- In the authenticated Chrome app, FastAPI returned HTTP 200 for capabilities, the 12-material catalog, and published rates. The editor rendered unavailable rates on initial load and subsequently displayed the Admin's published Paper rates, date, and verification status alongside still-unpublished materials. The verification automation performed read-only UI interactions; the Admin published the rates.
- For the installed Flutter debug runner, use hot restart (`R`) or relaunch it from ScrapWise_Auth with the existing Chrome port, API URL, and Google client define. The backend code had no changes.

## Household dashboard polish

- The Household Home keeps the approved recyclables photo and adds a compact greeting and quick actions, four personal summaries, illustrated feature links, a Local Price Board preview, a dated activity timeline and a confirmed recycling impact panel.
- The vector scenes are drawn by the reusable `HouseholdIllustration` widget in `lib/features/household/screens/tabs/household_illustration.dart`. They are drawn locally by Flutter and require no added dependency or asset registration.
- The desktop sidebar includes the signed-in name and a verified locality when available. Compact widths have a menu for all seven destinations. Household destination surfaces share a scoped theme, with the existing booking, map, profile, transaction and price-board flows retained.
- Data comes from existing authorized pickup, collection transaction, published price and price history APIs. Amount and weight totals are restricted to confirmed transactions. The Home price preview prefers the user's locality for standard Household buying rates and falls back to the general Ballari scope. Changes compare against the previous effective day available in the same scope. Missing records and failed loads are represented separately from verified zero activity.
- Availability and overflow coverage includes the five localized builds, an Urdu RTL drawer, verified zero and unavailable data, numeric totals, market stage filtering, price history comparisons, and viewport tests down to 320 logical pixels. The 320px test identified and led to fixes for the title and price row width.
- Backend regression suite: 121 passed with one existing Starlette deprecation warning. No backend code, authentication or database records were changed by this Household implementation.
- The pasted brief was the available visual direction. Its referenced design image was absent from the attachment. The approved recyclables photo remains in use.
- Main files changed: `household_dashboard_screen.dart`, `home_tab.dart`, `household_illustration.dart`, `pickup_booking_model.dart`, `household_api_service.dart`, the five ARB catalogs and generated translations, and `test/household_dashboard_test.dart`.
- Authenticated Chrome returned HTTP 200 for the user session, personal pickups, transactions, published prices and price history. Desktop navigation opened every Household destination and returned Home without captured Flutter rendering errors. Screenshots from 1920, 1440, 1366, 820 and 390px viewports were saved under `.dart_tool/household-verified`. The 320px Urdu layout also passed the Chrome viewport regression.
- Native Android verification remains pending. The local SDK did not expose an ADB target or configured emulator. Web and Flutter widget tests cover mobile layout separately.
- Reload with uppercase `R` in the existing Flutter runner or restart the Chrome runner on port 3000 with `API_BASE_URL=http://127.0.0.1:8000` and the existing Google web client define. FastAPI needs no restart for these frontend changes.
- Final checks: Flutter analysis reported no issues, all 112 Flutter tests passed, the final Household-specific rerun passed all 22 tests, and the five Chrome viewport regressions passed. The final web build succeeded. A source scan found zero emoji code points in the 23 Household Dart files.

## Household Home simplification

- Home now contains the welcome hero, Explore ScrapWise, the Local Price Board preview, and Recent Activity. The hero retains the approved photograph and a single Schedule a pickup action. The summary row, impact card and duplicate shortcuts have been removed.
- Explore retains the four existing service illustrations and routes. The cards use larger artwork and clearer keyboard focus and hover states. Published Household buying rates and effective dates appear in the price preview. The existing pickup and transaction timeline sits next to the preview at desktop widths and below it on mobile.
- My Activity shows confirmed collection count, recovered weight and value inline with transaction history. Disputed and unconfirmed values are excluded from these totals. Booking, price history, transaction decisions and authorization continue through the existing integrations.
- The Household widget regression now checks that Home omits the summary and impact content, and that My Activity shows confirmed totals without including disputed transactions.
- Flutter analysis reported no issues, all 112 Flutter tests passed, and the web build succeeded. The rebuilt app reached the public welcome page in a fresh Chrome tab because a saved Household session was unavailable there.
- Both Chrome fixture layout tests passed at 1440×900 and 390×844. Visual inspection confirmed that the price and activity previews sit side by side on desktop and stack on mobile. The bundled hero photograph matched the approved source file byte for byte. Use uppercase `R` in the existing Flutter runner to load the changes.

## Trader business operations workspace

- T1 audit. The loopback development database has one active Trader with a business profile, zero configured service localities and materials, an unverified service profile and zero active Collectors. The existing eligibility predicate therefore returns zero opportunities. The audit made no account or record changes.
- T2 navigation. The existing protected Trader route now opens a Trader-specific desktop rail and compact drawer. Home leads to eligible requests, shows operational counts and keeps demand, team and market previews in the shell. The Trader interface uses all five application locales and reuses a locally drawn collection illustration.
- T3 operations. Opportunities reuse the verified service-area and material predicate, with bounded pages and locality, material, date and slot filters. Assignment reviews the request and active owned Collector before calling the existing atomic endpoint. Collection Management presents owned assignments and linked measured records. My Collectors shows owned accounts and pending invitations and reuses invitation creation, private code delivery and OTP activation. Business Profile is read-only.
- T4 intelligence. The map uses locality reference points and eligible-request counts for demand, verified locality markers for coverage, and owned pickup locations after assignment. Stored DBSCAN data is limited to aggregates over eligible members of the latest run. The Trader receives no private pre-assignment coordinates and gains no Admin clustering permission. Forecasting displays the original synthetic weekly artifact and dates. Market Intelligence shows published rates by stage and reuses the reports and history workflow.
- T5 analytics. New read-only Trader workspace and analytics endpoints live under `/api/platform/trader`. Collection reads require the authenticated Trader as assignment actor. Transaction joins also require a matching request and Collector. Confirmed weight and Household payouts use only confirmed records. Material, locality, Collector and weekly/monthly breakdowns use linked transaction data.
- T6 integration. Isolated MongoDB tests cover cross-Trader denial, privacy before assignment, authorized assignment and Collector visibility, and exclusion of disputed transactions from confirmed totals. Safa's clustering, forecast, assignment and weighing services retain their existing implementation.
- The final isolation check requires both the Trader assignment actor and a Collector still owned by that Trader. A corrupted fixture linking a Trader to another team's Collector is omitted.
- Remaining coverage and features include authenticated Chrome with the development Trader, Android, a live booking-to-confirmation run, fuller team/collection filters and performance drill-downs, and a quantitative geographic density rendering beyond locality-count markers. Cluster centroids and bulk cluster assignment require a permitted contract. The forecast source has no genuine daily series or verified mapping from its synthetic localities to Ballari.
- To verify with development accounts, restart FastAPI from the ScrapWise_Auth root in its existing local-configured terminal using `.\.venv\Scripts\python.exe -B -m uvicorn backend.app.main:app --host 127.0.0.1 --port 8000`. Retain the development MongoDB and OTP settings. Hot restart Flutter with uppercase `R`, or rerun `flutter run -d chrome --web-port=3000 --dart-define=API_BASE_URL=http://127.0.0.1:8000` with the existing Google client define. Use the Trader login and confirm the service-profile guidance. An approved test Trader with a verified locality and material, an activated owned Collector, and an eligible new test Household request are prerequisites for the live write path. Assign, open the Collector pickup, record measured weights and agreed rates, confirm in Household, then refresh Trader Analytics and Admin reports. Use test records for this sequence.
- Verification results so far: 114 Flutter regression tests and 121 backend tests passed. The isolated Chrome run passed and produced 11 screenshots under `.dart_tool/trader-verified` at 1440×900 desktop and 390×844 compact Urdu. The fixture verified Trader navigation and map overlays. Basemap tiles were unavailable in that isolated browser run. Assignment confirmation and deliberate invitation-code copying were exercised in Flutter tests.
- Final static analysis reported no issues and the final Flutter web bundle built successfully. Chrome captures were refreshed after correcting brand contrast and oversized date and sign-out controls.

## Household–Trader integration and physical inventory

- I1 audit. The existing local database held three pending requests in Cowl Bazar for the existing booking material identifiers. The Trader had no verified service areas or materials, so eligibility returned before searching pickups. The Trader can now submit a coverage request in Business Profile and Admin can review it in the existing service-profile action. A pending request never changes verified coverage. Discovery remains independent of Collector availability.
- I2 mapping. The prior Trader cluster tab generated no map points and demand used a single marker color. Demand now has quantitative locality-count bands, filters and a server timestamp. Stored results have eligible-member counts, material/schedule context, noise and unclustered totals. Cluster markers are locality references, because the Trader read model cannot disclose private household centroids. Assigned markers identify the linked Collector, schedule and status. No teammate-owned ML or collection service changed.
- I3 inventory. Platform routes `GET /api/platform/trader/inventory`, `POST /api/platform/trader/inventory/movements`, and `GET /api/platform/admin/inventory` use three MongoDB collections for balances, movements and receipt claims. Their deterministic unique document keys are Trader/material, Trader/operation, and transaction/line ordinal respectively. Additional indexes support owner, material and movement-date reads. Weight uses integer grams and sales/valuation use integer paise with decimal arithmetic. MongoDB transactions commit ledger and balance together, and receipt claims also commit atomically. Idempotent retries replay the original matching operation. Negative movements require sufficient stock. Historical movements are preserved and a reversed source is flagged for reconciliation.
- I4 Trader interface. Scrap Inventory includes an overview, awaiting receipt, stock in, stock out and adjustments. Eligible source lines appear only once Household confirms and remain pending until the Trader posts a physical receipt. Partial receipt requires an explanation. Movement filters, material/category balances, comparative bars, daily and weekly reads, and Collector receipt totals use the ledger. Valuation distinguishes selling references from procurement references and shows effective dates and sources.
- I5 Admin interface. Inventory Monitoring uses existing reports authorization and is read-only. It reads the same balances and ledger, with Trader, category, material and date filters. Business destination references and agreed rates are excluded from Admin movement data. Storage-locality distribution remains unavailable because the ledger has no verified storage location.
- I6 verification. The original replica-set data directory was used to restart MongoDB, and FastAPI health confirmed `scrapwise_android_manual_test`. OpenAPI exposed both coverage routes and all three inventory routes. The isolated API test created an authenticated Household booking, demonstrated visibility after Admin approval with the Collector suspended, rejected assignment while suspended, then performed authorized assignment, Collector weighing, Household confirmation and Trader receipt. Admin saw the same stock balance. The source Household transaction retained its original payout. Separate fixture tests exercised partial receipts, replay, concurrent receipt and stock-out, reversal flags and authorization.
- Flutter analysis was clean, 116 Flutter tests passed, and the web build succeeded. Two Chrome widget tests passed, covering interactive receipt entry and the read-only Admin workspace at compact Urdu width. These browser tests ran with fixtures. Native Android and an authenticated live write-through demonstration are separate verification items.
- For a live check, open `http://localhost:3000/`, sign in as the existing Trader, open Business Profile, and submit the actual eligible materials and service localities. In Admin, open Trader Management and review the service-profile request. After approval, refresh Trader Opportunities and Collection Intelligence. For a write-through check use approved test identities and records only. Invite and activate a Collector, assign an eligible request, record actual weights and rates, confirm as Household, post the physical receipt, then record a stock-out. Confirm the same balance under Admin Inventory Monitoring.
- Restart commands are in the following block. Keep the original replica set active and start FastAPI and Flutter from the ScrapWise_Auth root. The current static QA build can also be served from `build/web` on loopback port 3000.
    Set-Location 'C:\Users\mehna\Projects\ScrapWise_Auth'
    $env:MONGODB_URI='mongodb://127.0.0.1:27028/?replicaSet=scrapwiseTestRs&directConnection=true'
    $env:DATABASE_NAME='scrapwise_android_manual_test'
    $env:AUTH_SMS_PROVIDER='local_file'
    $env:AUTH_LOCAL_OTP_ENABLED='1'
    $env:SCRAPWISE_ENV='development'
    $env:PYTHON_DOTENV_DISABLED='1'
    .\.venv\Scripts\python.exe -B -m uvicorn backend.app.main:app --host 127.0.0.1 --port 8000

    # In the separate Flutter terminal, retain the existing Google client define:
    flutter run -d chrome --web-port=3000 --dart-define=API_BASE_URL=http://127.0.0.1:8000
- Final regression totals were 123 backend and 117 Flutter tests. Static analysis was clean and the final web build succeeded. The final valuation regression uses the actual API shape, including server-calculated paise and the procurement-reference label. The earlier two Chrome fixture cases passed. The optional final Chrome fixture rerun stalled during browser setup.
- Authenticated Chrome inspection used the existing Trader account with the running FastAPI server. The Trader workspace, profile and inventory endpoints returned HTTP 200. The opportunity page showed the service-profile prerequisite. Ballari OpenStreetMap tiles loaded and displayed the locality legend. The Trader inventory sections were inspected with the current empty ledger, including a compact viewport check of Stock Overview. Live navigation did not submit a coverage request, approve coverage, create a receipt or record a stock-out. The complete write path and Admin read were exercised in isolated MongoDB fixtures.

## Trader onboarding and Collection Intelligence correction

- Root cause. Admin-generated Trader invitations previously omitted approved localities and materials, and activation therefore left service coverage unverified. The existing Trader's empty scope correctly excluded all pending pickups. The Trader map also lacked the heatmap coordinate aggregation used by the pickup service.
- New Trader invitations capture active locality and material IDs from the central catalogs. The backend validates and snapshots the approved scope, then copies it to the verified profile during activation. Existing Traders can receive explicit coverage through Trader Management, Verified service profile. Viewing opportunities remains independent of Collector availability. Assignment continues to require an eligible owned Collector and the existing atomic safeguards.
- Trader Collection Intelligence uses the existing pickup heatmap data with Trader eligibility and selected filters. It renders fixed demand cells of approximately one kilometre, saved DBSCAN membership by locality, separate noise and unclustered counts, and authorized coordinates for owned assignments. Exact unassigned coordinates and Household contact details are excluded. No forecasting, clustering, assignment or transaction algorithm was changed.
- Live development database verification. Saved the approved coverage through the authenticated Admin UI for the existing active Trader only. MongoDB confirmed Cowl Bazar and Newspaper, Old Books, Cardboard, Aluminium and Mixed Plastic. The live read model returned three eligible pickups, two demand cells, zero clusters and zero assigned points. Newspaper returned two requests. The three genuine records are marked as noise in the stored run.
- Regression verification. 123 backend tests and 117 Flutter tests passed. Flutter analysis reported no issues, the web build succeeded and git diff --check passed.
- Chrome verification covered the authenticated Admin save. The updated Trader map still needs a signed-in Chrome render check. Live database and service checks confirmed the Cowl Bazar locality filter, Newspaper filter and exclusion of exact unassigned locations. This dataset has zero owned assignments, so assigned markers were covered by regression tests.

## Simple Collector dashboard

- The authenticated Collector route now opens Home, My Pickups and History. Home reads authorized pending assignments and confirmed collection counts. The account area displays the signed-in Collector, inviting Trader, language selection and sign-out.
- Assigned pickup cards display booking notes (the current booking contract stores address and instructions together), verified Household mobile where available, date, slot and materials. The call and directions actions are disabled when their inputs are unavailable. Directions launch external navigation using the existing assigned pickup coordinates.
- The weighing form uses the existing material catalog and published Household buying rates, with locality-specific standard rates preferred over Ballari-wide prices. The agreed rate is entered separately. The form previews totals, confirms before posting and retains inputs on recoverable errors. The existing transaction service computes authoritative amounts, verifies ownership and prevents duplicate transactions.
- Collector history is scoped to the caller and shows measured weight, agreed amount and Household confirmation or dispute status. Receipt availability appears only in record detail and is read-only. Inventory remains owned by the Trader.
- The authorized development database had no active Collectors and no pending assignments. No development accounts, pickups, assignments, transactions or inventory movements were created for verification. Backend regression tests use isolated MongoDB data.
- Restart from the ScrapWise_Auth workspace using the local FastAPI environment and Flutter command documented above. Restart FastAPI to register the Collector history routes, then restart Flutter or serve the rebuilt web bundle and refresh Chrome. No database migration is required.

- Final automated verification. 123 backend tests and 125 Flutter tests passed, including mobile and desktop constraints, all five languages, Urdu RTL, missing rates and coordinates, negative or zero input rejection, retry preservation, history and receipt visibility. The isolated MongoDB workflow tested booking, assignment, collection submission, Household confirmation and Trader receipt. The backend suite also covers duplicate submissions and Household disputes.
- Flutter analysis reported no issues and the release web build succeeded. The Flutter Chrome test runner could not load the browser suite because its package configuration lacks the runner's `test` entry. The compiled fixture preview was opened directly in Chrome for visual inspection. No authenticated Collector session or native Android run was available.

## Database architecture and persistence audit

- [Database architecture and persistence audit](DATABASE_ARCHITECTURE_AUDIT.md) records the read-only 29 November 2026 inspection of the approved local database. It found 18 collections and 30 documents. Accounts, booking, verified Trader service scope, published prices, audits and DBSCAN run metadata have live evidence. Collector, assignment, transaction and inventory data were absent.
- The current FastAPI process omitted the Collector history and receipt routes present in source. Household assessment submission has no registered backend. Forecasting serves a historical synthetic CSV. The report distinguishes these gaps from intentionally derived data and completed modules with no live rows.
- Documentation only was changed. No database writes, Atlas access, server restart or destructive tests were performed.

## Platform completion before team merge

- Fixed assignment ownership for inventory and Trader collection reads. New writes store the actor separately from the owning Trader inferred from the selected Collector's team. The same atomic assignment check protects the new field. Legacy fallback requires matching Collector membership and a known Admin or the owning Trader as actor. Unrelated Traders cannot view the confirmed line or post its receipt. Historical records were left as stored.
- Backend suite passed 125 tests with one existing Starlette deprecation warning. Isolated replica-set flows covered Trader, Admin and legacy Admin assignment through Collector weighing, Household confirmation, physical receipt and Admin inventory monitoring. The suite also covered retry, concurrent receipt and stock-out, adjustments and Collector authorization.
- Flutter analysis reported no issues, 125 Flutter tests passed, and the release web build succeeded. The existing static loopback web listener serves the rebuilt bootstrap and main JavaScript byte for byte. No dashboard design was changed.
- Restarted the verified FastAPI listener against the approved local database. OpenAPI now exposes 86 paths, including Collector pickup/history/receipt, Trader and Admin Inventory, inventory movement, batch pricing and confirmed-weekly export. Unauthenticated reads on the protected Collector, inventory and export paths returned HTTP 401.
- Rechecked the same 18 collections and 30 documents. No local Collector, assigned pickup, transaction, receipt, balance, stock-out or adjustment exists. No live business records or permissions were written. The live verification checkpoint is authorized sign-in and Collector activation with manually entered OTP.
- Created local `feature/platform-dashboards-inventory` from `dd070bb` and preserved the existing working tree. GitHub did not list that branch. Nothing was committed or pushed in this task. Candidate-path and common credential-pattern scans found no matches. Review intended paths before staging and publishing.
- [Team merge handoff](TEAMMATE_INTEGRATION_REQUIREMENTS.md) includes schema and ownership notes, API and permission inventory, forecast export format, e-waste client requirements, startup and exact four-role checks. Safa's real forecast and validation work, Sindhu's FastAPI/material recovery integration, and the final team merge remain pending.

## Proposed ScrapWise v2 integration baseline

- Renamed the unpublished local platform branch to `integration/scrapwise-v2` while retaining its ancestry and working changes. Refreshed GitHub refs and recorded the branch comparison, deployment setup and pending teammate work in [INTEGRATION_HANDOVER.md](INTEGRATION_HANDOVER.md).
- The baseline packages the already verified application. The latest application checks remain 125 backend tests, 125 Flutter tests, clean analysis, a successful web build and 86 OpenAPI paths. No development database changes were needed for packaging.
