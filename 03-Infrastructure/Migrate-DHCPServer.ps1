<#
.SYNOPSIS
    Exports or imports Windows DHCP Server configuration, scopes, leases, and reservations.
.DESCRIPTION
    Run with -Action Export on the source DHCP server, copy the XML file to the target server,
    and run with -Action Import on the target DHCP server during an off-hours maintenance window.
.PARAMETER Action
    'Export' or 'Import'.
.PARAMETER ExportPath
    Full path to the XML file used for export/import.
.PARAMETER BackupPath
    Backup directory required by Import-DhcpServer (used only during Import).
.EXAMPLE
    .\Migrate-DHCPServer.ps1 -Action Export -ExportPath "C:\MigrationAudit\dhcp_export.xml"
.EXAMPLE
    .\Migrate-DHCPServer.ps1 -Action Import -ExportPath "C:\MigrationAudit\dhcp_export.xml"
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory)] [ValidateSet("Export", "Import")] [string]$Action,
    [Parameter(Mandatory)] [string]$ExportPath,
    [string]$BackupPath = "C:\DHCPBackup"
)

$ErrorActionPreference = "Stop"

if ($Action -eq "Export") {
    $parentDir = Split-Path -Path $ExportPath -Parent
    if ($parentDir) { New-Item -ItemType Directory -Path $parentDir -Force | Out-Null }

    Write-Host "Exporting DHCP configuration, scopes, leases, and reservations to $ExportPath..." -ForegroundColor Cyan
    Export-DhcpServer -ComputerName $env:COMPUTERNAME -Leases -File $ExportPath -Verbose
    Write-Host "DHCP Export completed successfully." -ForegroundColor Green
}
elseif ($Action -eq "Import") {
    if (-not (Test-Path $ExportPath)) {
        throw "Export file not found: $ExportPath"
    }
    New-Item -ItemType Directory -Path $BackupPath -Force | Out-Null

    Write-Host "Importing DHCP configuration from $ExportPath..." -ForegroundColor Cyan
    Import-DhcpServer -ComputerName $env:COMPUTERNAME -File $ExportPath -BackupPath $BackupPath -Leases -ScopeOverwrite -Force -Verbose

    Write-Host "Reminder: Update Scope Options (Option 6 DNS, Option 4 Time) if server IPs changed, then deactivate the old DHCP scope." -ForegroundColor Yellow
    Write-Host "DHCP Import completed successfully." -ForegroundColor Green
}
