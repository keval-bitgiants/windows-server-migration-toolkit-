<#
.SYNOPSIS
    Reusable Robocopy wrapper for off-hours File Server migrations.
.DESCRIPTION
    Copies files while preserving NTFS permissions, ownership, auditing, and timestamps.
    Supports two modes:
      - Seed: Non-destructive initial copy (/E).
      - Cutover: Final mirror sync (/MIR) to be run only after freezing source writes.
.PARAMETER SourcePath
    UNC or local path of the source folder.
.PARAMETER DestPath
    Local or UNC path of the destination folder.
.PARAMETER Mode
    Migration mode: 'Seed' (non-destructive) or 'Cutover' (mirror/delete).
.PARAMETER LogFolder
    Folder where timestamped Robocopy logs will be saved.
.EXAMPLE
    .\Invoke-RobocopyMigration.ps1 -SourcePath "\\OLD-SRV\Data" -DestPath "D:\Shares\Data" -Mode Seed
.EXAMPLE
    .\Invoke-RobocopyMigration.ps1 -SourcePath "\\OLD-SRV\Data" -DestPath "D:\Shares\Data" -Mode Cutover
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string]$SourcePath,
    [Parameter(Mandatory)] [string]$DestPath,
    [Parameter(Mandatory)] [ValidateSet("Seed", "Cutover")] [string]$Mode,
    [string]$LogFolder = "C:\MigrationLogs"
)

New-Item -ItemType Directory -Path $LogFolder -Force | Out-Null
$timestamp = Get-Date -Format "yyyyMMdd_HHmm"
$logFile   = Join-Path $LogFolder "Robocopy_${Mode}_${timestamp}.log"

$roboArgs = @(
    $SourcePath,
    $DestPath,
    "/COPYALL",
    "/DCOPY:T",
    "/B",
    "/R:2",
    "/W:2",
    "/MT:16",
    "/NP",
    "/TEE",
    "/LOG:$logFile"
)

if ($Mode -eq "Seed") {
    $roboArgs += "/E"
} else {
    $roboArgs += "/MIR"
}

Write-Host "Starting Robocopy ($Mode) from $SourcePath to $DestPath..." -ForegroundColor Cyan
& robocopy @roboArgs

# Robocopy exit codes 0-7 indicate success; 8+ indicate errors
if ($LASTEXITCODE -lt 8) {
    Write-Host "Completed successfully (Exit Code: $LASTEXITCODE). Log: $logFile" -ForegroundColor Green
} else {
    Write-Warning "Completed with errors (Exit Code: $LASTEXITCODE). Review log: $logFile"
}
