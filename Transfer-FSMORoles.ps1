<#
.SYNOPSIS
    Transfers all 5 Active Directory FSMO roles to a target Domain Controller and configures NTP.
.DESCRIPTION
    Checks AD replication summary first, transfers all 5 FSMO roles gracefully to the specified
    TargetDC, and configures external NTP on the new PDC Emulator.
.PARAMETER TargetDC
    Hostname or FQDN of the target Domain Controller that will receive all 5 FSMO roles.
.PARAMETER NtpPeers
    Comma-separated list of external NTP servers for the new PDC Emulator.
.EXAMPLE
    .\Transfer-FSMORoles.ps1 -TargetDC "NEW-DC01" -NtpPeers "0.pool.ntp.org,1.pool.ntp.org"
#>

[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)] [string]$TargetDC,
    [string]$NtpPeers = "0.pool.ntp.org,1.pool.ntp.org"
)

$ErrorActionPreference = "Stop"
Import-Module ActiveDirectory

Write-Host "Step 1: Checking AD Replication Summary..." -ForegroundColor Cyan
repadmin /replsummary

Write-Host "Step 2: Transferring all 5 FSMO roles to $TargetDC..." -ForegroundColor Cyan
if ($PSCmdlet.ShouldProcess($TargetDC, "Transfer all 5 FSMO roles")) {
    Move-ADDirectoryServerOperationMasterRole -Identity $TargetDC -OperationMasterRole SchemaMaster, DomainNamingMaster, PDCEmulator, RIDMaster, InfrastructureMaster -Confirm:$false
    Write-Host "FSMO roles transferred. Verifying new role holders..." -ForegroundColor Green
    netdom query fsmo
}

Write-Host "Step 3: Configuring external NTP ($NtpPeers) on new PDC Emulator ($TargetDC)..." -ForegroundColor Cyan
Invoke-Command -ComputerName $TargetDC -ScriptBlock {
    param($Peers)
    w32tm /config /manualpeerlist:$Peers /syncfromflags:manual /reliable:YES /update
    Restart-Service w32time
    w32tm /resync
    w32tm /query /status
} -ArgumentList $NtpPeers

Write-Host "Done! Remember to disable hypervisor host time sync on $TargetDC." -ForegroundColor Yellow
