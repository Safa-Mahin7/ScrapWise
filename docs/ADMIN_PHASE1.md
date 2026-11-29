# Phase 1 administration and onboarding

## Create the first local Admin

Use an interactive PowerShell terminal on the machine that runs the approved test replica set. Use a mobile number you control and have verified out of band. It must be distinct from every existing account. The command requires both operator confirmation and a mobile OTP.

```powershell
Set-Location 'C:\Users\mehna\Projects\ScrapWise_Auth'
$env:SCRAPWISE_ENV = 'development'
$env:PYTHON_DOTENV_DISABLED = '1'
$env:MONGODB_URI = 'mongodb://127.0.0.1:27028/?replicaSet=scrapwiseTestRs&directConnection=true'
$env:DATABASE_NAME = 'scrapwise_android_manual_test'
$env:AUTH_SMS_PROVIDER = 'local_file'
$env:AUTH_LOCAL_OTP_ENABLED = '1'
$otpBytes = New-Object byte[] 32
$rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
try { $rng.GetBytes($otpBytes) } finally { $rng.Dispose() }
$env:AUTH_OTP_SECRET = [Convert]::ToBase64String($otpBytes)
Remove-Variable otpBytes, rng
.\.venv\Scripts\python.exe -B -m backend.app.auth.bootstrap_admin
```

Enter the Admin name and mobile at the prompts. Type `CREATE LOCAL ADMIN` after checking the normalized mobile shown by the command, then enter and repeat a strong password using the hidden prompts. Use at least 16 characters with letters, numbers, and a symbol. Keep the password in your password manager. Retrieve the OTP for the Admin mobile from the owner-only delivery file described in [Local Android OTP](LOCAL_ANDROID_OTP.md). Enter it in the hidden verification prompt. The account is created after the OTP is consumed.

The command checks the database name and the writable MongoDB primary's reported replica-set and member identity before touching indexes or records. It refuses a reused mobile or an existing Admin. It writes the audit metadata with the account and grants `accounts:manage` and `pickups:read_all`. It grants no pickup assignment, clustering, or transaction-writing permission. Keep .env loading disabled for the bootstrap. Nothing runs automatically on backend startup to create an Admin.

## Manual onboarding verification

1. Start FastAPI using the isolated database and OTP procedure in [Local Android OTP](LOCAL_ANDROID_OTP.md). Keep that server and OTP secret for the full test. Point Flutter at this server. Use only approved test mobile numbers and read local OTPs from the owner-only delivery file.
2. Sign in on the universal login screen as the provisioned Admin. Open Traders and create an invitation with the approved Trader name, mobile, business name, and address. The response is manual delivery required. Share the displayed token through a private channel with the invitee. The token is shown in the creation response and omitted from invitation listings. It expires after seven days.
3. Sign out. From the login screen's Invitations menu, open **Activate trader invitation**. Enter the token and the invited mobile, request the OTP, then enter the OTP and a Trader-chosen password. Sign in as the Trader and check the Trader route. Confirm a used token fails on a second activation.
4. Sign in as Admin. Open Collectors and create an invitation under that active Trader. Search by the Trader's name or mobile if necessary. Use the approved Collector identity. Sign out, open **Activate collector invitation** from the login menu, and complete OTP and password setup. Sign in as the Collector. In the Admin roster, verify the Collector is on the selected Trader's team. Check the invitation status after activation.
5. To verify Trader-created invitations with a separately approved Collector identity, sign in as the Trader and create the invitation from their dashboard. Use the same Collector activation flow. The API derives the Trader association from the authenticated session.
6. To verify self-applications with a separately approved Trader identity, open **Trader application** from the login menu, submit business details and the applicant's password, and verify mobile. Confirm sign-in is blocked pending approval. Review the application as Admin. Approve to enable login. For a separate rejection case, enter a reason and verify the rejected account remains blocked.

## API and storage changes

| Method and path | Access and purpose |
| --- | --- |
| GET `/api/auth/admin/capabilities` | Admin session. Returns account and pickup permissions for navigation. |
| GET `/api/auth/admin/overview` | Admin with `accounts:manage`. Actual account, application, and transaction counts. Pickup counts additionally require `pickups:read_all`. |
| GET `/api/auth/admin/users` | Admin with `accounts:manage`. Supports `role`, `status`, `trader_id`, `search`, `offset`, and `limit`. |
| GET `/api/auth/admin/invitations` | Admin with `accounts:manage`. Paged invitation metadata and status, with token hashes excluded. |
| GET `/api/auth/admin/pickups` | Admin with `pickups:read_all`. Paged oversight with assignment metadata. Exact addresses and coordinates are excluded. |
| POST `/api/auth/admin/trader/invitations` | Admin with `accounts:manage`. Returns a one-time token and manual delivery status. |
| POST `/api/auth/admin/collector/invitations` | Admin with `accounts:manage`. Requires a verified, active Trader ID. |
| POST `/api/auth/trader/activate/request-otp`, `/api/auth/trader/activate` | Invitation-bound OTP, then password setup and activation. |
| POST `/api/auth/admin/traders/{user_id}/approve`, `/api/auth/admin/traders/{user_id}/reject` | Existing routes with `accounts:manage`. Reject accepts an optional `reason`. |

Invitations share the existing invitation collection. New records keep a hashed token, the initiator, the intended Trader team where applicable, and expiry and activation metadata. A sparse unique reservation prevents concurrent pending invitations for the same mobile. The unique users mobile index protects account creation, and a unique activation invitation ID prevents a second account from using the same invitation. Legacy Collector links and the existing Collector API paths remain supported. Existing Admins need an explicit permission review before they can use account management. The bootstrap does not update them.

## Pickup assignment and non-app collectors

The current Trader queue lists pending requests only after assignment to an active Collector on that Trader's team. It does not expose an unassigned service-area queue. Admin can inspect pending work through the oversight page. The existing assignment endpoint continues to enforce its own permissions.

A later dispatch phase can let authorized dispatchers offer requests to eligible Traders using verified service areas and limited locality/material summaries. Acceptance should atomically claim the request, then permit assignment only to a verified Collector on the accepting Trader's team. Exact pickup details should be released only to the authorized team. Declined or expired offers should leave the Household request available to dispatch.

Invite forms use the existing onboarding contract. Optional service localities and materials are displayed when present on an existing account. A non-app Collector needs a separate operator-managed physical-worker identity, verified Trader ownership, and an explicit actor/subject audit contract for transaction recording. This phase leaves existing transaction authorization in place.
