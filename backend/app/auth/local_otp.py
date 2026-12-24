"""Explicit Windows-only OTP delivery for the disposable Android database."""

import json
import logging
import os
from pathlib import Path
import re
import subprocess
import sys
from threading import Lock
from uuid import uuid4

logger = logging.getLogger(__name__)
_console_output_lock = Lock()

PROVIDER = 'local_file'
MONGODB_URI = 'mongodb://127.0.0.1:27028/?replicaSet=scrapwiseTestRs&directConnection=true'
DATABASE_NAME = 'scrapwise_android_manual_test'
CONSOLE_OUTPUT_SETTING = 'AUTH_LOCAL_OTP_CONSOLE_ENABLED'


def enabled_for(uri: str, database: str) -> bool:
    return (
        sys.platform == 'win32'
        and os.getenv('AUTH_SMS_PROVIDER') == PROVIDER
        and os.getenv('AUTH_LOCAL_OTP_ENABLED') == '1'
        and os.getenv('SCRAPWISE_ENV') == 'development'
        and os.getenv('PYTHON_DOTENV_DISABLED') == '1'
        and all(os.getenv(name, 'development') == 'development'
                for name in ('APP_ENV', 'ENVIRONMENT'))
        and uri == MONGODB_URI == os.getenv('MONGODB_URI')
        and database == DATABASE_NAME == os.getenv('DATABASE_NAME')
    )


def console_output_enabled() -> bool:
    """Enable terminal delivery only for the explicitly approved local setup."""
    return (
        os.getenv(CONSOLE_OUTPUT_SETTING) == '1'
        and os.getenv('AUTH_SMS_PROVIDER') == PROVIDER
        and os.getenv('SCRAPWISE_ENV') == 'development'
    )


def write_console_code(mobile: str, code: str, purpose: str) -> None:
    """Print exactly this local delivery; never emit a full mobile number."""
    if not console_output_enabled():
        raise OSError('Local OTP console output is not enabled for this environment')
    if re.fullmatch(r'\d{6}', code) is None or re.fullmatch(r'[a-zA-Z0-9_]{1,40}', purpose) is None:
        raise ValueError('Invalid local OTP console payload')
    suffix = re.sub(r'\D', '', mobile)[-2:]
    line = f'[LOCAL OTP] purpose={purpose} mobile_suffix={suffix} code={code}'
    with _console_output_lock:
        print(line, flush=True)


# Windows PowerShell 5.1 can pass a protected DACL to CreateFile via FileStream.
# Verify the ACL through the open handle before writing anything to it.
_WRITE_PRIVATE_FILE = r"""
$ErrorActionPreference = 'Stop'
[Console]::InputEncoding = [Text.Encoding]::UTF8
$delivery = [Console]::In.ReadToEnd() | ConvertFrom-Json
$path = [string]$delivery.path
$drive = [IO.DriveInfo]::new([IO.Path]::GetPathRoot($path))
if ($drive.DriveType -ne [IO.DriveType]::Fixed -or $drive.DriveFormat -ne 'NTFS') {
    throw 'Local OTP requires a fixed NTFS drive'
}
$sid = [Security.Principal.WindowsIdentity]::GetCurrent().User
$targetSid = $sid
if (-not [string]::IsNullOrWhiteSpace([string]$delivery.account)) {
    $targetSid = [Security.Principal.NTAccount]::new([string]$delivery.account).Translate(
        [Security.Principal.SecurityIdentifier]
    )
}
$writerRights = [Security.AccessControl.FileSystemRights]::FullControl
$targetRights = [Security.AccessControl.FileSystemRights]::Read -bor
    [Security.AccessControl.FileSystemRights]::Write -bor
    [Security.AccessControl.FileSystemRights]::Delete -bor
    [Security.AccessControl.FileSystemRights]::Synchronize
$security = [Security.AccessControl.FileSecurity]::new()
$security.SetOwner($sid)
$security.SetAccessRuleProtection($true, $false)
$security.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new(
    $sid, $writerRights, [Security.AccessControl.AccessControlType]::Allow
))
if (-not $targetSid.Equals($sid)) {
    $security.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new(
        $targetSid, $targetRights, [Security.AccessControl.AccessControlType]::Allow
    ))
}
$file = [IO.FileStream]::new(
    $path, [IO.FileMode]::CreateNew, $writerRights, [IO.FileShare]::None,
    4096, [IO.FileOptions]::None, $security
)
$complete = $false
try {
    $bytes = [Text.Encoding]::UTF8.GetBytes([string]$delivery.content)
    $file.Write($bytes, 0, $bytes.Length)
    $file.Flush($true)

    # The process can differ from the interactive profile account. Drop its
    # create-time ACE and leave a protected DACL for the intended user only.
    $privateSecurity = [Security.AccessControl.FileSecurity]::new()
    $privateSecurity.SetOwner($sid)
    $privateSecurity.SetAccessRuleProtection($true, $false)
    $privateSecurity.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new(
        $targetSid, $targetRights, [Security.AccessControl.AccessControlType]::Allow
    ))
    $file.SetAccessControl($privateSecurity)

    $actual = $file.GetAccessControl()
    $rules = $actual.GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier])
    if (-not $actual.AreAccessRulesProtected -or
        -not $actual.GetOwner([Security.Principal.SecurityIdentifier]).Equals($sid) -or
        $rules.Count -ne 1 -or $rules[0].IsInherited -or
        -not $rules[0].IdentityReference.Equals($targetSid) -or
        $rules[0].AccessControlType -ne [Security.AccessControl.AccessControlType]::Allow -or
        $rules[0].FileSystemRights -ne $targetRights) {
        throw ('Local OTP ACL verification failed (protected={0}, rules={1}, targetMatch={2}, rights={3}/{4})' -f
            $actual.AreAccessRulesProtected, $rules.Count,
            ($rules.Count -eq 1 -and $rules[0].IdentityReference.Equals($targetSid)),
            $(if ($rules.Count -eq 1) { [int]$rules[0].FileSystemRights } else { -1 }),
            [int]$targetRights)
    }
    $complete = $true
} finally {
    $file.Dispose()
    if (-not $complete) {
        [IO.File]::Delete($path)
    }
}
"""


def write_private_code(mobile: str, code: str, purpose: str) -> None:
    """Write one owner-only temp file without placing the code on the command line."""
    temp = (Path(os.environ['LOCALAPPDATA']) / 'Temp').resolve(strict=True)
    project = Path(__file__).resolve().parents[3]
    if not temp.is_dir() or temp.is_relative_to(project):
        raise OSError('Local OTP requires a temporary directory outside the repository')
    path = temp / f'scrapwise-otp-{uuid4().hex}.json'
    powershell = Path(os.environ['SystemRoot']) / 'System32/WindowsPowerShell/v1.0/powershell.exe'
    content = json.dumps({'mobile': mobile, 'purpose': purpose, 'code': code})
    account = os.getenv('AUTH_LOCAL_OTP_WINDOWS_ACCOUNT', '').strip()
    if not account:
        domain = os.getenv('USERDOMAIN', '').strip()
        username = os.getenv('USERNAME', '').strip()
        if domain and username:
            account = f'{domain}\\{username}'
    try:
        subprocess.run(
            [str(powershell), '-NoProfile', '-NonInteractive', '-Command', _WRITE_PRIVATE_FILE],
            input=json.dumps({
                'path': str(path), 'content': content, 'account': account,
            }).encode('utf-8'),
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            timeout=15,
            check=True,
            creationflags=subprocess.CREATE_NO_WINDOW,
        )
    except subprocess.CalledProcessError as error:
        # PowerShell can report the failing operation, but never log its stdin,
        # which contains the delivery payload.
        diagnostic = (error.stderr or b'').decode('utf-8', errors='replace').strip()
        for secret in (mobile, code):
            if secret:
                diagnostic = diagnostic.replace(secret, '[redacted]')
        logger.error(
            'Local OTP PowerShell writer exited unsuccessfully (returncode=%s): %s',
            error.returncode,
            diagnostic[:1000] or 'no stderr output',
        )
        raise
    except subprocess.TimeoutExpired:
        logger.error('Local OTP PowerShell writer exceeded its 15 second timeout')
        raise
