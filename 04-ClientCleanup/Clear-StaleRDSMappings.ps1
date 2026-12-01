<#
.SYNOPSIS
    Removes stale persistent mapped drives pointing to a retired file server and optionally clears Quick Access cache.
.DESCRIPTION
    Intended to run in the user's session (via GPO logon script or Intune) during/after a file server cutover
    to prevent access errors caused by stale HKCU\Network registry entries and broken Quick Access shortcuts.
.PARAMETER OldServerName
    Hostname (or IP) of the retired file server to remove from persistent mappings.
.PARAMETER ClearQuickAccess
    Switch to clear Windows Explorer Quick Access cache (AutomaticDestinations).
.EXAMPLE
    .\Clear-StaleRDSMappings.ps1 -OldServerName "OLD-SRV" -ClearQuickAccess
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string]$OldServerName,
    [switch]$ClearQuickAccess
)

Write-Host "Scanning HKCU\Network for stale mappings pointing to '$OldServerName'..." -ForegroundColor Cyan
$networkKey = "HKCU:\Network"

if (Test-Path $networkKey) {
    Get-ChildItem -Path $networkKey | ForEach-Object {
        $driveLetter = $_.PSChildName
        $remotePath  = (Get-ItemProperty -Path $_.PSPath).RemotePath

        if ($remotePath -like "*$OldServerName*") {
            Write-Host " - Removing stale drive ${driveLetter}: ($remotePath)" -ForegroundColor Yellow
            net use "${driveLetter}:" /delete /y 2>$null
            Remove-Item -Path $_.PSPath -Force -ErrorAction SilentlyContinue
        }
    }
}

if ($ClearQuickAccess) {
    $qaPath = Join-Path $env:APPDATA "Microsoft\Windows\Recent\AutomaticDestinations\f01b4d95cf55d32a.automaticDestinations-ms"
    if (Test-Path $qaPath) {
        Write-Host " - Clearing Quick Access cache..." -ForegroundColor Yellow
        Remove-Item -Path $qaPath -Force -ErrorAction SilentlyContinue
    }
}

Write-Host "Cleanup complete. Please log off and back on (or run gpupdate /force) to apply new drive mappings." -ForegroundColor Green
