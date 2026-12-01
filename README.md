# Windows Server Migration Toolkit

A reusable, parameterized PowerShell toolkit for migrating legacy Windows Server Domain Controllers, DHCP servers, and SMB File Servers to modern Windows Server (2022/2025).

## Golden Rule: Business Hours vs. Off-Hours
- **Business Hours (Read-Only):** Discovery, inventory, health checks, and planning ONLY. Never run heavy file copies or make live infrastructure changes while users are working.
- **Off-Hours (Changes & Heavy Lifting):** Initial Robocopy seeds, final cutover syncs, DHCP scope cutovers, FSMO transfers, and GPO/Intune drive mapping switches.

---

## Repository Structure

```text
windows-server-migration-toolkit/
├── README.md
├── 01-Discovery/
│   └── Get-ServerMigrationInventory.ps1   # Read-only audit (safe for business hours)
├── 02-FileMigration/
│   └── Invoke-RobocopyMigration.ps1       # Off-hours file copy (Seed & Cutover modes)
├── 03-Infrastructure/
│   ├── Migrate-DHCPServer.ps1             # Export/Import DHCP scopes & reservations
│   └── Transfer-FSMORoles.ps1             # AD replication check + FSMO transfer + NTP
└── 04-ClientCleanup/
    └── Clear-StaleRDSMappings.ps1         # Cleans stale mapped drives & Quick Access
```

---

## 4-Phase Migration Workflow

### Phase 1: Discovery & Inventory (Business Hours — Read-Only)
Run the discovery script on the legacy server to capture all installed roles, SMB shares, share permissions, FSMO roles, DHCP scopes/reservations, and custom scheduled tasks.
```powershell
.\01-Discovery\Get-ServerMigrationInventory.ps1 -OutputPath "C:\MigrationAudit"
```

### Phase 2: File Share Migration (Off-Hours)
**Step 1 — Initial Seed (Non-destructive):** Copies all data, timestamps, ownership, and NTFS ACLs without deleting anything at the destination.
```powershell
.\02-FileMigration\Invoke-RobocopyMigration.ps1 -SourcePath "\\OLD-SRV\Data" -DestPath "D:\Shares\Data" -Mode Seed
```

**Step 2 — Final Cutover (After freezing writes on the old server):** Mirrors final changes and deletes files that were removed on the source.
```powershell
.\02-FileMigration\Invoke-RobocopyMigration.ps1 -SourcePath "\\OLD-SRV\Data" -DestPath "D:\Shares\Data" -Mode Cutover
```

### Phase 3: Infrastructure Cutover (Off-Hours)
**Migrate DHCP (Scopes, Leases & Reservations):**
```powershell
# Export from old DHCP server
.\03-Infrastructure\Migrate-DHCPServer.ps1 -Action Export -ExportPath "C:\MigrationAudit\dhcp_export.xml"

# Import on new DHCP server
.\03-Infrastructure\Migrate-DHCPServer.ps1 -Action Import -ExportPath "C:\MigrationAudit\dhcp_export.xml"
```

**Transfer All 5 FSMO Roles & Configure External NTP:**
```powershell
.\03-Infrastructure\Transfer-FSMORoles.ps1 -TargetDC "NEW-DC01" -NtpPeers "0.pool.ntp.org,1.pool.ntp.org"
```

### Phase 4: Client & RDS Cleanup (Cutover Window)
Run in the user context (via GPO logon script or Intune) to remove stale persistent drives pointing to the retired server and clear broken Quick Access shortcuts.
```powershell
.\04-ClientCleanup\Clear-StaleRDSMappings.ps1 -OldServerName "OLD-SRV" -ClearQuickAccess
```

---

## Pre-Decommission "Scream Test"
Before demoting or deleting the old server:
1. Disable SMB shares on the old server (or set them Read-Only) to prevent split-brain writes.
2. Monitor DNS and Security logs for 1 week to catch any hardcoded IPs (printers, scanners, servers).
3. Power off the old server for 48–72 hours. If zero issues are reported, power it back on and gracefully demote AD DS.
