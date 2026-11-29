"""Explicit Windows-only OTP delivery for the disposable Android database."""

import json
import os
from pathlib import Path
import subprocess
import sys
from uuid import uuid4


PROVIDER = 'local_file'
MONGODB_URI = 'mongodb://127.0.0.1:27028/?replicaSet=scrapwiseTestRs&directConnection=true'
DATABASE_NAME = 'scrapwise_android_manual_test'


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
$rights = [Security.AccessControl.FileSystemRights]::FullControl
$security = [Security.AccessControl.FileSecurity]::new()
$security.SetOwner($sid)
$security.SetAccessRuleProtection($true, $false)
$security.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new(
    $sid, $rights, [Security.AccessControl.AccessControlType]::Allow
))
$file = [IO.FileStream]::new(
    $path, [IO.FileMode]::CreateNew, $rights, [IO.FileShare]::None,
    4096, [IO.FileOptions]::None, $security
)
$complete = $false
try {
    $actual = $file.GetAccessControl()
    $rules = $actual.GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier])
    if (-not $actual.AreAccessRulesProtected -or
        -not $actual.GetOwner([Security.Principal.SecurityIdentifier]).Equals($sid) -or
        $rules.Count -ne 1 -or $rules[0].IsInherited -or
        -not $rules[0].IdentityReference.Equals($sid) -or
        $rules[0].AccessControlType -ne [Security.AccessControl.AccessControlType]::Allow -or
        $rules[0].FileSystemRights -ne $rights) {
        throw 'Local OTP file permissions could not be verified'
    }
    $bytes = [Text.Encoding]::UTF8.GetBytes([string]$delivery.content)
    $file.Write($bytes, 0, $bytes.Length)
    $file.Flush($true)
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
    subprocess.run(
        [str(powershell), '-NoProfile', '-NonInteractive', '-Command', _WRITE_PRIVATE_FILE],
        input=json.dumps({'path': str(path), 'content': content}).encode('utf-8'),
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        timeout=15,
        check=True,
        creationflags=subprocess.CREATE_NO_WINDOW,
    )
