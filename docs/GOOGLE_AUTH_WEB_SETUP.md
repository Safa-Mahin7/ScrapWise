# ScrapWise Google Authentication Web Setup & Testing

This guide covers configuring and running real Google Sign-In and Google Sign-Up for ScrapWise on **Flutter Web (Chrome)** against the local FastAPI backend and local MongoDB replica set.

## 1. Google Cloud Console Setup

1. Open [Google Cloud Console](https://console.cloud.google.com/) and select or create your project.
2. Go to **APIs & Services > OAuth consent screen** (or **Google Auth Platform > Branding / Audience**):
   - Choose **External** user type (for personal Gmail / external test accounts).
   - Fill in App name (`ScrapWise`), User support email, and Developer contact email.
   - Save and continue through Scopes (default `openid`, `email`, `profile` are sufficient).
   - Under **Test users** (while publishing status is **Testing**), add the exact Gmail / Google accounts you will use during demonstration.
3. Go to **APIs & Services > Credentials** (or **Clients**) and click **Create Credentials > OAuth client ID**:
   - Application type: **Web application**
   - Name: `ScrapWise Web Dev`
   - **Authorized JavaScript origins**:
     ```text
     http://localhost:3000
     ```
   - Leave **Authorized redirect URIs** empty (Google Identity Services button flow returns the ID token via JS callback).
   - Click **Create** and copy the **Client ID** (looks like `<id>.apps.googleusercontent.com`). Do **not** commit any client secret or credentials to Git.

## 2. Environment Variables

Both Flutter Web and FastAPI must use the **same** Web OAuth Client ID:

- **Flutter Web** (`--dart-define`):
  - `API_BASE_URL=http://127.0.0.1:8000`
  - `GOOGLE_WEB_CLIENT_ID=<your-web-client-id>.apps.googleusercontent.com`
- **FastAPI Backend**:
  - `AUTH_GOOGLE_CLIENT_IDS=<your-web-client-id>.apps.googleusercontent.com`
  - `SCRAPWISE_ENV=development`
  - `AUTH_SMS_PROVIDER=local_file`
  - `AUTH_LOCAL_OTP_ENABLED=1`
  - `PYTHON_DOTENV_DISABLED=1`
  - `MONGODB_URI=mongodb://127.0.0.1:27028/?replicaSet=scrapwiseTestRs&directConnection=true`
  - `DATABASE_NAME=scrapwise_android_manual_test`
  - `AUTH_OTP_SECRET=<32+ char base64 secret>`

## 3. Start the Backend (PowerShell Window 1)

Ensure local MongoDB replica set `scrapwiseTestRs` is running on `127.0.0.1:27028`.

```powershell
Set-Location 'C:\Users\mehna\Projects\ScrapWise_Auth'
$env:SCRAPWISE_ENV = 'development'
$env:AUTH_SMS_PROVIDER = 'local_file'
$env:AUTH_LOCAL_OTP_ENABLED = '1'
$env:PYTHON_DOTENV_DISABLED = '1'
$env:MONGODB_URI = 'mongodb://127.0.0.1:27028/?replicaSet=scrapwiseTestRs&directConnection=true'
$env:DATABASE_NAME = 'scrapwise_android_manual_test'
$env:AUTH_GOOGLE_CLIENT_IDS = '<your-web-client-id>.apps.googleusercontent.com'

$otpKeyBytes = New-Object byte[] 32
$rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
try { $rng.GetBytes($otpKeyBytes) } finally { $rng.Dispose() }
$env:AUTH_OTP_SECRET = [Convert]::ToBase64String($otpKeyBytes)
Remove-Variable otpKeyBytes, rng

.\.venv\Scripts\python.exe -B -m uvicorn backend.app.main:app --host 127.0.0.1 --port 8000
```

## 4. Start Flutter Web in Chrome (PowerShell Window 2)

```powershell
Set-Location 'C:\Users\mehna\Projects\ScrapWise_Auth'
$clientId = '<your-web-client-id>.apps.googleusercontent.com'
C:\Users\mehna\dev\flutter\bin\flutter.bat run -d chrome --web-port 3000 --dart-define=API_BASE_URL=http://127.0.0.1:8000 --dart-define=GOOGLE_WEB_CLIENT_ID=$clientId
```

Open `http://localhost:3000` in Chrome (must match the Authorized JavaScript origin `http://localhost:3000` exactly).

## 5. Retrieve Local Development OTP (PowerShell Window 3)

During Household registration (including Google Sign-Up), mobile verification remains mandatory. Run this to view the generated 6-digit OTP:

```powershell
$mobile = Read-Host '10-digit Indian test mobile used in registration'
if ($mobile -notmatch '^[6-9][0-9]{9}$') { throw 'Enter exactly ten digits.' }
$sink = Join-Path $env:LOCALAPPDATA 'Temp'
$delivery = Get-ChildItem -LiteralPath $sink -Filter 'scrapwise-otp-*.json' -File |
    Sort-Object LastWriteTimeUtc -Descending |
    ForEach-Object {
        $record = Get-Content -Raw -LiteralPath $_.FullName | ConvertFrom-Json
        if ($record.mobile -eq "+91$mobile" -and $record.purpose -eq 'registration') {
            [pscustomobject]@{ Path = $_.FullName; Code = $record.code }
        }
    } |
    Select-Object -First 1
if (-not $delivery) { throw 'No local registration OTP found for that number.' }
Write-Host "OTP Code: $($delivery.Code)"
Remove-Item -LiteralPath $delivery.Path
```

## 6. Live Browser Verification Checklist

1. **Unlinked Google Sign-In**: On `/login`, click the Google button, select an unlinked test Google account, and verify ScrapWise rejects it with a 404 message ("No ScrapWise account is linked...").
2. **Google Household Registration + OTP**:
   - On `/register`, click the Google button and select your test Google account.
   - Enter Full Name, 10-digit Mobile Number, and Locality, then click **Continue**.
   - Retrieve the 6-digit OTP via Window 3 and verify on `/otp/registration`.
3. **Google Sign-In & Dashboard Routing**:
   - On `/login`, click the Google button and select the newly registered Google account.
   - Verify navigation to `/dashboard/household`.
4. **Session Persistence & Logout**:
   - Refresh the Chrome tab (`F5`) and verify the session is restored via `/api/auth/me`.
   - Click **Sign out** and verify session revocation and redirect to `/login`.
