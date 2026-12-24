# Local Android registration with no SMS charges

Use Windows PowerShell on the PC that runs MongoDB and the Android toolchain. Set `AUTH_LOCAL_OTP_CONSOLE_ENABLED=1` to print each generated OTP directly in the FastAPI terminal. Output is limited to `AUTH_SMS_PROVIDER=local_file` in the guarded development setup. If the setting is unset, local OTPs use the protected file under `%LOCALAPPDATA%\Temp`. The app still needs the correct, unexpired code to activate the account.

## Start the local API

The existing MongoDB replica set must be running and writable at `127.0.0.1:27028`. Open a dedicated PowerShell window and run:

```powershell
Set-Location 'C:\Users\mehna\Projects\ScrapWise_Auth_Integration'
$env:SCRAPWISE_ENV = 'development'
$env:AUTH_SMS_PROVIDER = 'local_file'
$env:AUTH_LOCAL_OTP_ENABLED = '1'
$env:AUTH_LOCAL_OTP_CONSOLE_ENABLED = '1'
$env:PYTHON_DOTENV_DISABLED = '1'
$env:MONGODB_URI = 'mongodb://127.0.0.1:27028/?replicaSet=scrapwiseTestRs&directConnection=true'
$env:DATABASE_NAME = 'scrapwise_android_manual_test'

$otpKeyBytes = New-Object byte[] 32
$rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
try { $rng.GetBytes($otpKeyBytes) } finally { $rng.Dispose() }
$env:AUTH_OTP_SECRET = [Convert]::ToBase64String($otpKeyBytes)
Remove-Variable otpKeyBytes, rng

@'
from backend.app import database
from backend.app.services.collection_transaction_index import ensure_collection_transaction_index

if not database.LOCAL_OTP_CONFIGURED:
    raise SystemExit("Local OTP startup guard refused the database")
try:
    hello = database.client.admin.command("hello")
    if (hello.get("setName"), hello.get("me"), hello.get("isWritablePrimary")) != (
        "scrapwiseTestRs", "127.0.0.1:27028", True
    ):
        raise SystemExit("Expected the writable local scrapwiseTestRs primary")
    ensure_collection_transaction_index(database.collection_transactions, apply=True)
finally:
    database.client.close()
'@ | .\.venv\Scripts\python.exe -B -
if ($LASTEXITCODE -ne 0) { throw 'Local MongoDB preparation failed. FastAPI was not started.' }

.\.venv\Scripts\python.exe -B -m uvicorn backend.app.main:app --host 127.0.0.1 --port 8000
```

The index preparation command targets only the disposable manual-test database. FastAPI also creates its usual authentication indexes there at startup. Existing `APP_ENV` or `ENVIRONMENT` values must be `development` or absent. Keep this shell and its generated OTP secret for the session, then close it when finished.

## Connect the Android phone

Enable USB debugging, connect one phone via USB, and accept its debugging prompt. In a second PowerShell window run:

```powershell
Set-Location 'C:\Users\mehna\Projects\ScrapWise_Auth_Integration'
$adbCommand = Get-Command adb.exe -ErrorAction SilentlyContinue
$adb = if ($adbCommand) { $adbCommand.Source } else {
    $sdk = if ($env:ANDROID_HOME) { $env:ANDROID_HOME } elseif ($env:ANDROID_SDK_ROOT) {
        $env:ANDROID_SDK_ROOT
    } else { Join-Path $env:LOCALAPPDATA 'Android\Sdk' }
    Join-Path $sdk 'platform-tools\adb.exe'
}
if (-not (Test-Path -LiteralPath $adb)) { throw 'Set ANDROID_HOME to the installed Android SDK with Platform-Tools.' }
& $adb devices
& $adb -d reverse tcp:8000 tcp:8000
if ($LASTEXITCODE -ne 0) { throw 'Connect and authorize one USB Android phone.' }
$phone = (& $adb -d get-serialno).Trim()
flutter run -d $phone --debug --dart-define=API_BASE_URL=http://127.0.0.1:8000
```

## Register, verify and sign in

1. In the app, start household registration using a test mobile number and password. The app should advance to the verification screen. Before verification, the account cannot sign in.
2. With console output enabled, copy the line marked `purpose=registration` from Terminal 2. For password recovery, use the line marked `purpose=password_reset`. Each line is printed when that exact request is delivered.
3. In the app, submit the code, then sign in using the same mobile number and password. If console output is disabled, the fallback file retrieval block below can read either purpose and displays it in a local Windows dialog.

```powershell
$mobile = Read-Host '10-digit Indian test mobile used in registration or recovery'
if ($mobile -notmatch '^[6-9][0-9]{9}$') { throw 'Enter exactly ten digits.' }
$purpose = Read-Host 'OTP purpose (registration or password_reset)'
if ($purpose -notin @('registration', 'password_reset')) { throw 'Unsupported OTP purpose.' }
$sink = Join-Path $env:LOCALAPPDATA 'Temp'
$delivery = Get-ChildItem -LiteralPath $sink -Filter 'scrapwise-otp-*.json' -File |
    Sort-Object LastWriteTimeUtc -Descending |
    ForEach-Object {
        $record = Get-Content -Raw -LiteralPath $_.FullName | ConvertFrom-Json
        if ($record.mobile -eq "+91$mobile" -and $record.purpose -eq $purpose) {
            [pscustomobject]@{ Path = $_.FullName; Code = $record.code }
        }
    } |
    Select-Object -First 1
if (-not $delivery) { throw 'No local registration OTP found for that number.' }
Add-Type -AssemblyName System.Windows.Forms
try {
    [void][System.Windows.Forms.MessageBox]::Show([string]$delivery.Code, 'ScrapWise local OTP')
} finally {
    Remove-Item -LiteralPath $delivery.Path
    Remove-Variable delivery
}
```

After testing, stop FastAPI with Ctrl+C, close the server shell, and remove the USB reverse mapping in the ADB window:

```powershell
& $adb -d reverse --remove tcp:8000
```
