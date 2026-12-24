#requires -Version 5.1
<#
.SYNOPSIS
Install and start the Kali Mobile Bridge on this Windows PC.

.DESCRIPTION
Copies the bridge to %LOCALAPPDATA%\KaliMobile, installs its Python
dependencies (aiohttp plus pywinpty for a real ConPTY terminal), creates or
keeps a strong access token in %LOCALAPPDATA%\KaliMobile\token, installs a
hidden startup launcher, and starts the bridge on 0.0.0.0:8787.

The bridge then runs Windows shells and whatever tools are installed on
Windows. It does not install Kali Linux. For the full Kali toolset, use the
Docker container or run the bridge on a Kali host instead.

.PARAMETER Port
Bridge port (default 8787).

.PARAMETER NoStartup
Do not create the hidden logon launcher.

.PARAMETER NoStart
Do not start the bridge now.
#>
[CmdletBinding()]
param(
    [ValidateRange(1, 65535)]
    [int]$Port = 8787,
    [switch]$NoStartup,
    [switch]$NoStart
)

$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
$sourceBridge = Join-Path $repoRoot 'bridge\kali_bridge.py'
if (-not (Test-Path -LiteralPath $sourceBridge)) {
    throw "Could not find bridge\kali_bridge.py next to scripts\. Run this from a clone of KaliLinuxMobile."
}

$pythonCommand = Get-Command python -ErrorAction SilentlyContinue
if (-not $pythonCommand) {
    throw 'Python 3.10+ was not found on PATH. Install Python from python.org, then run this script again.'
}
# Use python.exe (not pythonw.exe): the bridge prints a startup banner, and
# pythonw has no stdout. The startup launcher and Start-Process both run this
# console process with a hidden window.
$python = $pythonCommand.Source

Write-Host '==> Installing Python dependencies (aiohttp, pywinpty)'
& $python -m pip install --quiet --disable-pip-version-check 'aiohttp>=3.9,<4' 'pywinpty>=2.0'
if ($LASTEXITCODE -ne 0) {
    throw 'pip install failed.'
}

$installDir = Join-Path $env:LOCALAPPDATA 'KaliMobile'
New-Item -ItemType Directory -Force -Path $installDir | Out-Null
$bridgePath = Join-Path $installDir 'kali_bridge.py'
Copy-Item -LiteralPath $sourceBridge -Destination $bridgePath -Force

$tokenFile = Join-Path $installDir 'token'
$needsToken = $true
if (Test-Path -LiteralPath $tokenFile) {
    $existing = (Get-Content -LiteralPath $tokenFile -Raw -ErrorAction SilentlyContinue)
    if ($existing -and $existing.Trim().Length -ge 32) {
        $needsToken = $false
    }
}
if ($needsToken) {
    $newToken = (& $python -c 'import secrets; print(secrets.token_urlsafe(32))').Trim()
    [System.IO.File]::WriteAllText($tokenFile, $newToken + "`n", (New-Object System.Text.UTF8Encoding($false)))
    Write-Host '==> Generated a new access token (not printed).'
    try {
        & icacls $tokenFile /inheritance:r /grant:r "$($env:USERNAME):(F)" | Out-Null
    } catch {
        Write-Verbose 'Could not tighten token file ACLs; the file is still inside your user profile.'
    }
}

if (-not $NoStartup) {
    $startupDir = [Environment]::GetFolderPath('Startup')
    $vbsPath = Join-Path $startupDir 'KaliMobileBridge.vbs'
    $runLine = '"' + $python + '" "' + $bridgePath + '" --host 0.0.0.0 --port ' + $Port + ' --token-file "' + $tokenFile + '"'
    $vbsRunLine = $runLine -replace '"', '""'
    $vbs = @"
' Starts the Kali Mobile Bridge hidden at logon. Installed by setup-windows-bridge.ps1.
Set shell = CreateObject("WScript.Shell")
shell.Run "$vbsRunLine", 0, False
"@
    Set-Content -LiteralPath $vbsPath -Value $vbs -Encoding ASCII
    Write-Host "==> Installed hidden logon launcher: $vbsPath"
}

if (-not $NoStart) {
    $listener = Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue
    if ($listener) {
        Write-Host "==> Port $Port is already listening. Leaving the existing process alone."
        Write-Host '    If that is an older bridge, stop its python process first, then run this script again.'
    } else {
        $argumentList = @($bridgePath, '--host', '0.0.0.0', '--port', "$Port", '--token-file', $tokenFile)
        Start-Process -FilePath $python -ArgumentList $argumentList -WindowStyle Hidden | Out-Null
    }
}

$token = (Get-Content -LiteralPath $tokenFile -Raw).Trim()
$headers = @{ Authorization = "Bearer $token" }
$health = $null
for ($attempt = 0; $attempt -lt 20 -and -not $health; $attempt++) {
    Start-Sleep -Milliseconds 500
    try {
        $health = Invoke-RestMethod -Uri "http://127.0.0.1:$Port/api/v1/health" -Headers $headers -TimeoutSec 2
    } catch {
        $health = $null
    }
}

if (-not $health) {
    throw "The bridge did not answer on port $Port. Check that Python and pywinpty are installed, then run: $python `"$bridgePath`" --host 0.0.0.0 --port $Port --token-file `"$tokenFile`""
}

Write-Host ''
Write-Host '=================================================================='
Write-Host ' Kali Mobile Bridge is running on this PC'
Write-Host '=================================================================='
Write-Host (" Bridge version : {0}" -f $health.version)
Write-Host (" Host           : {0} (Kali detected: {1})" -f $health.hostname, $health.is_kali)
Write-Host (" Token file     : {0}" -f $tokenFile)
Write-Host ' Access token   : stored in the token file above (not printed)'
Write-Host ''
Write-Host ' Server addresses:'
$addresses = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
    Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' } |
    Sort-Object InterfaceAlias -Unique
foreach ($address in $addresses) {
    Write-Host ("   http://{0}:{1}   ({2})" -f $address.IPAddress, $Port, $address.InterfaceAlias)
}
Write-Host ''
Write-Host ' This is a Windows host: the app will show a "not Kali" notice and most'
Write-Host ' Kali tools will be missing. Point the app at a Kali/Docker bridge for the'
Write-Host ' full Kali toolset, or run tools installed on Windows.'
Write-Host '=================================================================='
