<#
.SYNOPSIS
    Read-only discovery script for Windows Server (DC / File / DHCP) migrations.
.DESCRIPTION
    Collects installed roles, SMB shares and share permissions, AD/FSMO roles,
    DHCP scopes/reservations, and non-Microsoft scheduled tasks into a dated folder.
    100% read-only and safe to run during business hours.
.PARAMETER OutputPath
    Folder path where the CSV inventory files will be saved.
.EXAMPLE
    .\Get-ServerMigrationInventory.ps1 -OutputPath "C:\MigrationAudit"
#>

[CmdletBinding()]
param(
    [string]$OutputPath = "C:\MigrationAudit\$($env:COMPUTERNAME)_$(Get-Date -Format 'yyyyMMdd_HHmm')"
)

$ErrorActionPreference = "Continue"
New-Item -ItemType Directory -Path $OutputPath -Force | Out-Null
Write-Host "Collecting read-only inventory for $env:COMPUTERNAME..." -ForegroundColor Cyan

# 1. Installed Roles & Features
Write-Host " - Exporting Installed Roles & Features..."
Get-WindowsFeature | Where-Object Installed | Select-Object DisplayName, Name, FeatureType |
    Export-Csv "$OutputPath\01_InstalledRoles.csv" -NoTypeInformation

# 2. SMB Shares & Share Permissions
Write-Host " - Exporting SMB Shares & Share Permissions..."
Get-SmbShare | Where-Object { $_.Special -eq $false } | ForEach-Object {
    $share = $_
    Get-SmbShareAccess -Name $share.Name | Select-Object @{N='ShareName';E={$share.Name}},
        @{N='Path';E={$share.Path}}, AccountName, AccessControlType, AccessRight
} | Export-Csv "$OutputPath\02_SMBShares_And_Permissions.csv" -NoTypeInformation

# 3. Active Directory & FSMO (if AD DS is installed)
if (Get-WindowsFeature -Name AD-Domain-Services | Where-Object Installed) {
    Write-Host " - Exporting AD Domain & FSMO Roles..."
    Import-Module ActiveDirectory
    Get-ADDomain | Select-Object DNSRoot, DomainMode, PDCEmulator, RIDMaster, InfrastructureMaster |
        Export-Csv "$OutputPath\03_AD_Domain_FSMO.csv" -NoTypeInformation
    Get-ADForest | Select-Object Name, ForestMode, SchemaMaster, DomainNamingMaster |
        Export-Csv "$OutputPath\03_AD_Forest_FSMO.csv" -NoTypeInformation
}

# 4. DHCP Scopes & Reservations (if DHCP is installed)
if (Get-WindowsFeature -Name DHCP | Where-Object Installed) {
    Write-Host " - Exporting DHCP Scopes & Reservations..."
    Get-DhcpServerv4Scope | Export-Csv "$OutputPath\04_DHCP_Scopes.csv" -NoTypeInformation
    Get-DhcpServerv4Scope | ForEach-Object {
        Get-DhcpServerv4Reservation -ScopeId $_.ScopeId
    } | Export-Csv "$OutputPath\04_DHCP_Reservations.csv" -NoTypeInformation
}

# 5. Non-Microsoft Scheduled Tasks
Write-Host " - Exporting Custom Scheduled Tasks..."
Get-ScheduledTask | Where-Object { $_.TaskPath -notlike "\Microsoft\*" } |
    Select-Object TaskName, TaskPath, State |
    Export-Csv "$OutputPath\05_CustomScheduledTasks.csv" -NoTypeInformation

Write-Host "Done! Inventory saved to: $OutputPath" -ForegroundColor Green
