# ScrapWise database architecture and persistence audit

## Executive summary and evidence

29 November 2026, India time. Scope was the ScrapWise_Auth checkout, running loopback FastAPI and only the authorized MongoDB replica set on port 27028, database `scrapwise_android_manual_test`. Evidence consists of source/Git history, MongoDB metadata and queries, HTTP GETs and existing tests. No test writes, startup, migrations or Atlas access occurred. Private values are excluded.

**18 collections, 30 documents, 7 populated collections.** Live records confirm accounts and sessions, a redeemed Trader invitation, verified service scope, three pending bookings, three published buying prices, a DBSCAN run and three audit events. There are no Collectors, assignments, transactions or inventory entries. The running API is healthy but its 84-path OpenAPI omits the current Collector history and receipt routes. The Household e-waste assessment POST is missing in both source and live OpenAPI.

## Original versus updated architecture

Baseline evidence: initial backend/ML commit `617f4ee`, [API contract](API_CONTRACT.md), [data dictionary](DATA_DICTIONARY.md), [auth contract](AUTH_API_CONTRACT.md), [e-waste contract](E_WASTE_API_CONTRACT.md) and [implementation progress](IMPLEMENTATION_PROGRESS.md). The original README is a one-line product description. No separate comprehensive requirements/architecture document was found. The API and dictionary disagree on some fields; distinctions are noted below.

Status legend: **Live** = implemented and verified against actual development data; **Tested** = implemented and verified using isolated test data; **Empty** = implemented but no development records exist yet; **Derived** = dynamically calculated from persisted records; **Artifact** = stored outside MongoDB as an appropriate model artifact or configuration; **Partial** = partially implemented; **Frontend** = frontend only; **Missing** = not implemented; **Broken** = broken integration.

| Feature | Original requirement | Updated requirement | Existing collection or source | Added fields or collections | Status and remaining issue |
|---|---|---|---|---|---|
| Auth and onboarding | Shared backend and role identities; early operational IDs in client payload | Role-bound accounts, OTP, session rotation, recovery, Google, Admin permissions | users and six auth collections | Stable identity and auth fields, approvals, TTL security state, invitation ownership | Live accounts/sessions and Trader redemption; Tested other flows; no linked Google subject or Collector live |
| Invitations and service scope | Trader-assisted collection | Admin-scoped Trader invite, Trader/authorized Admin Collector invite and explicit legacy scope or review | auth_collector_invitations, users | invited_by_user_id, initiator/redeemer, approved_service, locality/material arrays, verification/review object | Live legacy invite and later scoped profile; Tested scoped activation and review |
| Pickup and assignment | pickup_requests; dictionary proposes separate pickup_assignments, selected_kabadiwala_id and address | Actor-bound booking, verified eligibility, Trader/authorized Admin assignment | pickup_requests | materials, notes/address adaptation, assigned collector/actor, assignment_history, transaction and run fields | Live booking and eligibility; Tested assignment; address is not a separate field |
| Transaction | Actual weighing, agreed rate, Household decision; dictionary proposes items, per-line grade/total and confirmation_status | Existing API materials, recorder, entry mode, authoritative total, confirmations/disputes and role histories | collection_transactions | Unique request claim, transaction_status, decision time/source fields | Tested and Empty live; source Collector history missing at runtime; dictionary-only line data absent |
| Pricing | Trader observations in price_updates with history | Admin daily batch, review, multiple stages, effective dates and corrections | scrap_prices, admin_audit_logs | grade/locality/stage, version, batch, source/actors, review and correction metadata | Live one buying batch; Tested correction/review; no actual selling-stage or repeated point |
| Catalog/localities | Standard material IDs and Ballari references | Admin overlays plus active service settings | Code defaults, platform_materials, platform_localities | labels, grades, active, notes and update stamps | Artifact defaults, Empty overlays, Partial propagation to booking/inventory |
| Inventory | No original physical stock ledger | Confirmed line → physical receipt; partial receipt, stock-out, adjustment, balance and sale values | trader_inventory_receipts, trader_inventory_movements, trader_inventory_balances | line ordinals, cumulative grams, deterministic keys, signed events and paise | Tested, Empty live; Partial reconciliation and Admin assignment compatibility |
| Admin oversight | Operational and ML APIs | Role-gated reviews, reports, inventory/market monitoring, Activity Logs | References above and admin_audit_logs | aggregation views, structured actor/target events | Live audit entries; Derived analytics; Partial audit coverage |
| Demand and DBSCAN | Haversine grouping for eligible pickups | Role-safe map and stored run summaries | pickup_requests, pickup_clusters, pickup_cluster_runs | run fields, parameter record, aggregate cells | Live noise and parameters; Tested actual cluster summaries |
| Forecast | Weekly confirmed data and next-week prediction | Confirmed weekly export plus separated prototype | collection_transactions and CSV/JSON/script artifacts | real-source filter, summary and evaluation metadata | Derived real export; Artifact historical demo; Missing operational real forecast and history |
| E-waste | Shared image inference and e_waste_assessments | Household form and separate Admin recovery partner registry | assessment store absent; ewaste_partners exists | independent partner record | Broken assessment, Empty wired registry, Household partner consumption missing |

## Live collection inventory, types and indexes

Every collection has a unique implicit `_id` index. None has a MongoDB validator. Empty collection field descriptions come from source, not sampled documents. `date` here is BSON datetime unless marked ISO string.

| Collection | Count | Observed fields or expected writer shape | Observed secondary indexes |
|---|---:|---|---|
| users | 4 | Strings user_id, role/status, full_name, mobile/password digest fields; boolean phone_verified; dates created_at/updated_at; optional locality, business, permission/scope arrays, verification flag, approval/activation references and provisioning object | Unique mobile/user_id; unique sparse google_sub, activation_invitation_id; role+status; inviter+role |
| auth_collector_invitations | 1 | Strings invitation_id, role, contact/business, token digest, initiator/redeemer; dates valid_until, created_at/activated_at; current writer can add pending_mobile, inviter and approved_service object | Unique token_hash; unique sparse pending_mobile; TTL expires_at |
| auth_login_attempts | 0 | Rate-limit subject key, count, expiration | TTL expires_at |
| auth_mobile_changes | 0 | user_id, pending change details, expiration | Unique user_id; TTL expires_at |
| auth_otp_challenges | 0 | purpose, mobile, subject, digest, attempts/consumption and expiration | Unique purpose+mobile+subject; TTL expires_at |
| auth_reset_grants | 0 | user_id, token digest, creation/expiry and redemption | Unique token_hash; TTL expires_at |
| auth_sessions | 15 | session_id/user_id, access/refresh digests, used-refresh array, revoked bool, auth_version int, created/access expiry/refresh expiry and optional rotation dates | Unique token_hash, sparse unique refresh_token_hash, used_refresh_token_hashes array index, TTL expires_at |
| pickup_requests | 3 | String request/Household/locality IDs, ISO preferred_date, slot/status/source, run ID/status, nullable cluster_id, coordinates doubles, materials array, notes string/null, timestamp dates; optional assigned actor/collector/history and transaction claim | None |
| pickup_cluster_runs | 1 | String run _id, integer eps_metres and min_samples | None |
| collection_transactions | 0 | transaction/request/Household/locality/Collector/recorder IDs, mode/status/source, embedded materials with measured kg plus agreed rate, numeric total and weighing/confirmation/dispute dates | Unique request_id |
| scrap_prices | 3 | Price/batch/material/grade/locality/stage/currency/status/source/actor strings; ISO observed/effective/publication/update times; rate double, version int; nullable source_reference and rejection_reason, optional correction links | Unique price_id; published-only unique material+grade+locality+stage+effective_date+version; status+material+stage+effective_date, effective_date; initial Trader reports uniquely keyed by reporter+material+grade+locality+stage+observed_at+source_name |
| platform_materials | 0 | material ID, label, category, grade array, active bool, ISO update stamp | Unique material_id |
| platform_localities | 0 | locality ID, active bool, optional service notes, ISO update stamp | Unique locality_id |
| ewaste_partners | 0 | partner ID, name/type, contact/location, verification/active state | Unique partner_id |
| trader_inventory_balances | 0 | deterministic trader:material _id, trader/material, integer grams, update stamp | Trader+material |
| trader_inventory_movements | 0 | trader:operation _id, operation/fingerprint, trader/actor/material, kind, signed grams, dates and optional purpose/reason/ref, receipt linkage or sale paise | Trader+movement_date descending+created_at descending |
| trader_inventory_receipts | 0 | transaction:line _id, trader, transaction, line ordinal/material, cumulative integer received_grams | Trader+transaction+line |
| admin_audit_logs | 3 | audit_id, actor_user_id, action, target_id and ISO created_at strings, details object | created_at; target_id+created_at descending |

`pickup_clusters` is created when summaries are written, so it is absent for this noise-only snapshot. `pickup_assignments`, `price_updates`, `weekly_collection_aggregates`, `e_waste_assessments` and prediction history are absent. No unused populated collection was found.

## Live integrity and missing data

- Users include one active verified Household, one pending-phone Household, one active verified Trader and one active verified Admin. No active Collector or linked Google subject. All 15 sessions reference existing users, 9 are revoked, and no duplicate session IDs were found. This does not establish current session validity.
- The redeemed legacy Trader invitation lacks approved_service, and its actor, redeemer and activation backlink resolve. Trader coverage is verified for Cowl Bazar and five materials. Its later Admin service-area audit exists.
- All three pickups reference a valid Household, use recognized materials/locality and valid coordinates, have unique request IDs in the snapshot and are pending and unassigned. One has null notes. Each links to the stored DBSCAN run (500 m, min 2), with noise classification and null cluster ID.
- Three Admin-direct v1 standard Ballari-wide Household-buying prices form one batch. Reporter/verifier references resolve. Optional source references are null. No Trader observations, resale prices, subsequent date or correction are present.
- Audit has one permissions grant, one bulk publication and one service update. Two actors resolve to users. The permissions-grant actor does not resolve and requires provenance classification. Targets are polymorphic, including a batch ID, so checking all as user FKs would be incorrect. All three publication audit price references resolve within the audited batch. No pickup/Household, session/user or invitation/user orphan was found. No logical ID duplicates were seen for users, pickups, prices, audit events or sessions, and all three pickup schedules have a recognized slot and a date. Empty transactions and inventory preclude live forward/backlink and balance reconciliation checks.

## Entity relationships

References are logical unless covered by the observed indexes. Material/locality represent code defaults and the corresponding optional overrides.

```mermaid
erDiagram
  USER ||--o{ AUTH_SESSION : "owns"
  USER ||--o{ MOBILE_CHANGE : "requests"
  USER ||--o{ RESET_GRANT : "recovers"
  USER o|--o{ OTP_CHALLENGE : "verifies"
  USER ||--o{ INVITATION : "initiates"
  USER o|--o{ INVITATION : "sponsors as Trader"
  INVITATION o|--o| USER : "activates"
  USER o|--o{ USER : "Trader invites Collector"
  USER ||--o{ PICKUP : "Household books"
  USER o|--o{ PICKUP : "Collector assigned"
  USER o|--o{ PICKUP : "Trader or Admin assigns"
  LOCALITY ||--o{ PICKUP : "scheduled in"
  PICKUP }o--o{ MATERIAL : "requests"
  CLUSTER_RUN o|--o{ PICKUP : "latest classification"
  CLUSTER_RUN ||--o{ PICKUP_CLUSTER : "summarizes"
  PICKUP ||--o| TRANSACTION : "claimed by"
  USER ||--o{ TRANSACTION : "Collector weighs"
  USER ||--o{ TRANSACTION : "recorder submits"
  USER ||--o{ TRANSACTION : "Household decides"
  TRANSACTION ||--|{ TRANSACTION_LINE : "embeds"
  MATERIAL ||--o{ TRANSACTION_LINE : "measured as"
  TRANSACTION_LINE ||--o| RECEIPT : "accumulated in"
  RECEIPT o|--o{ MOVEMENT : "physical receipt"
  USER ||--o{ MOVEMENT : "Trader posts"
  USER ||--o{ BALANCE : "Trader holds"
  MATERIAL ||--o{ BALANCE : "stock by"
  BALANCE ||--o{ MOVEMENT : "changes"
  MATERIAL ||--o{ MOVEMENT : "recorded for"
  MATERIAL ||--o{ PRICE : "rate for"
  LOCALITY o|--o{ PRICE : "market scope"
  USER ||--o{ PRICE : "reports or verifies"
  PRICE o|--o{ PRICE : "supersedes"
  USER o|--o{ AUDIT_EVENT : "actor"
  USER ||--o{ ASSESSMENT : "Household contract only"
```

AUTH_LOGIN_ATTEMPTS is expiring operational state keyed by throttling subject. EWASTE_PARTNER is a separate registry without a link to pickups or assessments. ASSESSMENT is contractual only.

## Frontend, API and database mapping

Flutter state below is presentation state except client-side auth token storage and locale preference. Draft inputs, map filters, image selections and unsubmitted edits intentionally remain transient. Active routes are distinguished from older generic dashboard source.

| Screen and Flutter controller | API and backend | Source and classification |
|---|---|---|
| Login/Registration, Trader application, OTP, Password and Account screens; AuthService and SessionController (ChangeNotifier) | /api/auth/register/household, trader/apply, otp, login, refresh, logout, me, google/register/login/link, password and mobile routes; auth router/dependencies | users and auth stores. Live accounts/session state, Tested Google, recovery and rotation. External Google verification and development OTP delivery are not MongoDB stores. |
| Admin Trader/Collector Management, ManagedInvitationDialog and activation forms; AdminApi and widget state | /api/auth/admin/users, admin/invitations, admin/{trader,collector}/invitations, collector/invitations, {trader,collector}/activate and request-otp; auth router | users/invitations, Live Trader, Tested Collector/role ownership |
| Trader Business Profile/Admin review; TraderDashboard state and AdminApi | /api/platform/trader/profile, trader/service-request and admin/traders/{id}/{service-request,service-area}; platform router | users nested review and effective coverage plus audit. Live direct update, Tested reviews |
| Household Community Collection/Booking/My Pickups; HouseholdApiService and widget state | /api/pickups/localities/ballari, POST /api/pickups, /api/pickups/my; pickup router/service | code localities, pickup_requests, Live. Booking concatenates address into notes and uses the bundled 12 material names |
| Trader Home/Opportunities/Team/Collection Intelligence; ConsumerState and Dio | /api/platform/trader/{workspace,opportunities,collectors,analytics}, localities/materials and POST /api/pickups/{id}/assignment; platform, trader_dispatch, pickup service | pickups, transactions, users/team/invitations, scope and aggregate reads. Live eligible records, Tested assignment |
| Collector Home/My Pickups/History and WeighingScreen; scoped futures/Dio | /api/platform/collector/{pickups,history}, history/{id}/receipt and POST /api/transactions; platform and collection service | pickups/users/transactions/receipts. Tested source, Broken history/receipt on running server. Pending assignment details include authorized phone lookup and notes. |
| Household collection history and decisions; HouseholdApiService | /api/transactions/my and /api/transactions/{id}/{confirm,dispute}; transaction router/service | collection_transactions, Tested and Empty |
| Admin Daily Market Prices/Market Intelligence, DailyPriceEditor and MarketPriceManagement; Dio and form state | /api/platform/{materials,localities}, /api/prices/{published,history,publish,publish-batch,report,my-reports,submissions,corrections/...}; price router/service | scrap_prices and audit; Live published; Tested review/versioning |
| Household Local Price Board, Trader market rates, Collector form reference; HouseholdApiService and market widgets | /api/prices/published and /history; scope/stage filters and effective version selection | Shared scrap_prices. Household/Collector limited to Household buying. Trader distinguishes procurement/sale. Agreed amounts are independent. |
| Trader Inventory/Admin Inventory Monitoring; InventoryWorkspace state and Dio | /api/platform/{trader,admin}/inventory and Trader /movements; inventory router | Receipt, movement and balance collections plus confirmed source joins and reference prices for valuation. Tested, Empty |
| Admin Platform Overview, account controls, Reports, Collection Analytics and Pickup Management; AdminDashboard futures/AdminApi | /api/platform/admin/{overview,pickups,reports,users/...}, /api/auth/admin/{capabilities,users,...} | Derived from users/invitations/pickups/transactions/prices. User writes and audit persisted. Operational or transaction aggregates check relevant permission. |
| Admin Account and Security Activity Logs, Material and Locality Settings; PlatformSettings | /api/platform/admin/{audit-logs,materials,localities/service-area} and shared reads | Live audit, Empty overrides, Artifact base catalog |
| Admin Geospatial Analytics/Trader Intelligence; async layer/dashboard state | /api/pickups/{heatmap,cluster}, /api/platform/intelligence/clusters and Trader workspace | Derived demand, Live DBSCAN metadata and point classifications. Trader demand is coarse for unassigned points; exact assignment coordinates are scoped. |
| Admin Predictive Analytics/Model Performance and Trader Forecast; async workspace state | /api/forecast, /api/platform/intelligence/{evaluation,quality}; protected /api/transactions/confirmed-weekly exists separately | Artifact CSV/JSON, derived real quality counts and confirmed export, Missing linkage to operational forecast |
| Household E-Waste Intelligence and guide; EWasteTab/HouseholdApiService | multipart POST /api/e-waste/assessments, absent handler; guide uses static content | Broken inference; Frontend guide; expected assessments collection absent |
| Admin E-Waste Management; PlatformSettings | /api/platform/admin/ewaste/partners add/update/list and /api/platform/ewaste/partners read | ewaste_partners, Empty. No active Household registry consumer found. |

## Trader–Collector ownership, lifecycle and constraints

- Identity uniqueness is enforced for mobile/user_id and sparse Google/activation keys. Sessions check current user status, verification and permissions. No database foreign-key or role constraints exist.
- Invitations reserve pending_mobile. Application queries enforce valid_until and later re-invitation releases the expired reservation. TTL targets legacy expires_at, so new expired documents are retained unless expressly cleaned up. Activation inserts the user and updates the invitation separately. Unique identity and invitation activation indices prevent a second user redemption; interruption can leave incomplete invitation metadata.
- Collector membership is users.invited_by_user_id copied from the accepted invitation. Trader assignment checks team membership, active verification and first-assignment coverage before an atomic compare-and-set on observed assignment fields, pending state and absence of transaction claim. Actor/time is embedded in assignment_history. Unassigned Trader views redact Household identity, notes and exact coordinates.
- Booking status stays pending on assignment. The UI derives Assigned from the linkage. Recording validates session identity, assigned Collector, Household/locality and recorder, then atomically claims the pickup and inserts a single transaction in a replica-set transaction. Household decision compare-and-set changes awaiting status to confirmed/disputed in the transaction with corresponding timestamp. Pickup status itself is not changed by confirmation/dispute. A formal post-dispute resolution workflow was not found.
- Authoritative actual weight, agreed rate and rounded total are persisted independently of market prices. Current transaction schema validates sign but lacks explicit finite bounds/precision and does not compare submitted materials against the requested or central catalog. No normal route rewrites historical amounts; database-level immutability is absent.
- Pickup request ID, transaction ID, invitation ID, session ID and audit ID have no corresponding unique secondary index here. Transaction request_id does. Pickup requests have no secondary index for identity, scoping or scheduling queries. Mixed BSON and ISO-string timestamp fields need explicit normalization for cross-module joins/filters.

## Inventory, monitoring and reconciliation

Trader movement writes require a confirmed transaction line and a pickup assigned by that Trader to a member Collector. A physical receipt updates a deterministic transaction:line counter, upserts the Trader/material balance and inserts the append-only movement in the same MongoDB transaction. The counter caps receipts at confirmed grams. Partial receipts record a reason and preserve outstanding quantities. Weight caps are truncated to integer grams. A movement key and fingerprint make same-payload retries idempotent. A guarded balance subtraction prevents negative balances and conflicting concurrent stock-outs. External sale value, when entered, is retained in paise separately from the Household transaction amount. Adjustments require direction and reason. A signed movement plus its reference is the audit trail for that stock change.

Admin Inventory Monitoring reads movement history, totals, pending receipt aggregates and stored balances. Valuations use current procurement references. Reconciliation flags receipt movements whose original transaction is no longer confirmed. No general ledger-to-balance verification or repair workflow was found. Inventory eligibility uses assigned_by_user_id as ownership, so legal Admin-assigned work can be excluded even when the Collector belongs to a Trader. Eligibility must be distinguished from assignment actor. The static inventory CATALOG and booking list also omit Admin-added materials.

## Market pricing, Admin analytics and audit

One shared price store holds Trader observations, review states, direct and batch publications, and correction versions. Purchases and sales are separate stages. Current and historical views use effective dates, version and role-specific stage scope. Public views redact private source references. Corrections append history; they never recalculate any agreed transaction amount. Batch publication and its audit commit atomically. Other price actions retain actor/status fields on their price rows; no separate audit entry for every action is guaranteed.

Reports and Collection Analytics aggregate requests and confirmed quantities from operational records. Market reads are derived from scrap_prices with no independent reporting database. Account suspension/reactivation and their audit use a transaction. Catalog, partner and Trader service writes log separately, leaving a failure window where a domain write commits without the audit. Permission and authorization checks are applied in backend routes for management, pickups, clustering, pricing and transaction reporting.

## ML persistence and teammate compatibility

- Heatmaps derive pending demand from pickup_requests. Trader maps reuse that source with eligible filters and coarse cells until assignment. Current DBSCAN writes pickup membership fields, optional cluster summary documents, and separate parameter metadata. The three live noise classifications are real. Run writes are not published atomically and pickup fields represent latest membership, not complete per-run point history. Processed synthetic DBSCAN CSVs are artifacts only.
- Confirmed-weekly aggregates behind permission checks query confirmed real_collector_transaction records. The running forecast serves the static `ml/scrap_forecasting/evaluation/next_week_forecasts.csv` with synthetic_prototype labels and 9–15 November 2026 dates. `predict_next_week.py` now calculates next Monday in IST at generation time and bridges from the historical weekly series. The served file is unchanged, and the generated model pipeline expected by that script is absent from this checkout. Evaluation metrics and predictions come from CSV/JSON. No real live forecast, per-day predictions, prediction-history capture or verified demo-to-Ballari mapping was found.
- E-waste contract expects shared multipart inference and persisted results. Current Household client is wired to a route that has no registered backend. The GET probe also returned 404. No integrated model, classification records, assessment history or image retention implementation was found here. Teammate branches and deployments were outside scope. Directory management is a separate wired feature with zero rows.
- Original documentation uses PET_plastic and example category or demo locality codes. Current booking normalizes case, while pricing, eligibility and inventory use pet_plastic. Forecast artifacts retain original identifiers. Coordinate normalized IDs, provenance and required historical fields with Safa before joining these datasets. Coordinate assessment identity, upload handling and retention with the e-waste teammate. No algorithm changes were made.

## Existing test coverage and evidence limits

Prior progress records **123 backend and 125 Flutter tests passing**, clean Flutter analysis and successful web build. The suites were inspected but not rerun in this read-only audit. Backend fixtures that create/drop isolated databases were intentionally left unexecuted.

| Area | Existing regression evidence | Live evidence limit |
|---|---|---|
| Auth/ownership | test_auth_offline.py covers OTP, refresh rotation/replay, scoped permissions, approved invitations and mocked Google linkage | Current users/sessions and redeemed Trader invite; no live claimant or Google provider test |
| Pickup/transactions | test_collection_transaction_mongodb.py and test_pickup_transaction_rbac_offline.py cover one-winner assignment/transaction, rollback, cross-role access and decision states | Live bookings only. No real assignments or financial events |
| Pricing | test_daily_price_publication_is_scoped_and_versioned covers conflicting batches/corrections, role scope, history and transaction independence | Only first published batch exists |
| Inventory | test_inventory_receipts_retries_concurrency_and_reconciliation and coverage-review booking-to-receipt test | Isolated partial/capped receipt, idempotency, concurrent stock-out and reconciliation flag. No live balances |
| ML | Stored cluster/demand and Trader cross-team integration tests, labelled synthetic forecast tests | Live noise-only run and demo forecast artifact |
| Frontend | Collector, Trader, Inventory, Household and pricing widget tests | Fixture UI continuity cannot substitute for current live API or persistence |
| E-waste | Contract and frontend source only | No assessment persistence tests or end-to-end integrated handler |

## Ranked corrections and readiness

| Severity | Recommended correction |
|---|---|
| High | Align the running FastAPI build with Collector history/receipt source before live workflow verification. Confirm with route introspection. |
| High | Implement and verify the missing shared e-waste inference/persistence contract with the model teammate. |
| High | Coordinate finite, bounded transaction numerics and material validation with Safa. Define backward compatibility for existing material lines and negotiated changes. |
| High | Separate assignment actor from Trader ownership so Admin-authorized assignments can feed the correct inventory scope without weakening authorization. |
| Medium | Align central catalog applicability across booking, pricing, eligibility and inventory. Normalize PET identifiers and define disabled record behavior. |
| Medium | Preflight duplicate/orphan checks and plan pickup identity/scoped-query indexes and missing unique identifiers. Design validation and timestamp changes for legacy compatibility. |
| Medium | Resolve permission-grant audit actor provenance. Make critical state/audit pairs recoverable or atomic, and define invitation retention and recovery after partial redemption. |
| Medium | Add ledger/receipt reconciliation rules and define rounding policy. Keep recorded sale and collection value separate. |
| Medium | Define DBSCAN completed-run consistency and history requirements. Keep forecasts visibly historical/demo until teammate-approved actual-data serving exists. |
| Low | Update original field dictionary and API examples for current IDs, roles, dates and expected lazy collections. |

**Readiness.** Authentication, verified Trader scope, booking, pricing publication, audit and live DBSCAN metadata are demonstrably connected to persistent storage. Assignment, transaction and inventory writes are implemented and tested in isolation. Local records cannot demonstrate their full operational workflow. Collector history on the live API, e-waste assessment and operational forecasting remain incomplete. The audit made documentation changes only.

## Post-audit platform verification

The original sections above record the audit snapshot. The subsequent platform pass fixed inventory ownership for Admin-assigned work. New assignments persist `assigned_trader_id` and assignment history `trader_id`, separately from the current and historical actor fields. Inventory accepts legacy records only when the Collector belongs to the Trader and the actor was that Trader or a recognized Admin. No backfill or additional index was applied. The live OpenAPI mismatch was resolved by restarting FastAPI. The 86-path specification exposes Collector history and receipt status, and protected reads reject anonymous requests. Counts remained at 18 collections and 30 documents. See [the merge handoff](TEAMMATE_INTEGRATION_REQUIREMENTS.md) for current contracts and the live verification checkpoint.
