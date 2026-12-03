# PSGpfsApi

PowerShell module for the IBM Storage Scale (GPFS) management REST API v2
(`/scalemgmt/v2`, served by the Storage Scale GUI node). Lets you script cluster
administration from PowerShell: list and change filesystems, filesets, quotas,
snapshots, pools, disks, nodes, NFS exports and SMB shares, and wait on the
asynchronous jobs the API returns.

Requires PowerShell 7.0 or later.

## Install

Copy this folder into a directory on `$env:PSModulePath`, or import it directly:

```powershell
Import-Module ./PSGpfsApi/PSGpfsApi.psd1
```

## Connect

```powershell
$cred = Get-Credential               # a Storage Scale GUI user
Connect-GpfsServer -Server gui.example.com -Credential $cred
# self-signed lab certificate:
Connect-GpfsServer -Server gui.example.com -Credential $cred -SkipCertificateCheck
```

`Connect-GpfsServer` calls `GET /cluster` to prove the connection before
keeping the session. Authentication is HTTP Basic. `Disconnect-GpfsServer`
drops the session.

### Saved profiles

Connection settings (never passwords) can be kept in
`%USERPROFILE%\.PSGpfsApi\config.json`. `Config/gpfs-config.json` shows the shape.

```powershell
New-GpfsConfigurationProfile -Name lab -Server gui.example.com -Username admin -SetActive
Import-GpfsConfiguration -Credential $cred            # connect with the active profile
Select-GpfsConfigurationProfile prod                  # switch the active profile
```

## Commands

| Area | Commands |
|---|---|
| Session | `Connect-GpfsServer`, `Disconnect-GpfsServer` |
| Cluster | `Get-GpfsCluster`, `Get/Set-GpfsClusterAuditLog`, `Get/Set-GpfsClusterConfig` |
| Profiles | `Get/Set/Import/Export-GpfsConfiguration`, `New-GpfsConfigurationProfile`, `Select-GpfsConfigurationProfile` |
| Nodes | `Get/Set/Remove-GpfsNode` |
| Filesystems | `Get/New/Set/Remove-GpfsFilesystem` |
| Filesets | `Get/New/Set/Remove-GpfsFileset`, `Register-GpfsFileset` (link), `Unregister-GpfsFileset` (unlink) |
| Quotas | `Get/New/Set/Remove-GpfsQuota` |
| Snapshots | `Get/New/Remove-GpfsSnapshot` |
| Policies | `Get/Set-GpfsPolicy` |
| Pools | `Get/New/Set/Remove-GpfsPool` |
| Disks | `Get/Add/Remove-GpfsDisk` |
| NFS | `Get/New/Set/Remove-GpfsNfsExport` |
| SMB | `Get/New/Set/Remove-GpfsSmbShare` |
| Jobs | `Get/Remove-GpfsJob`, `Wait-GpfsJob` |

Every command that changes something supports `-WhatIf` and `-Confirm`; removals
are `ConfirmImpact = High`, so PowerShell asks before running them by default.
Create and update commands take a `-Settings` hashtable that is sent as the JSON
request body, using the field names from IBM's REST API documentation.

## Examples

```powershell
Get-GpfsFilesystem
Get-GpfsFileset gpfs0
Get-GpfsQuota gpfs0 -QuotaType FILESET

# Most changes are asynchronous: the API returns a job to wait on.
$r = New-GpfsSnapshot gpfs0 -Settings @{ snapshotName = 'before-upgrade' }
Wait-GpfsJob $r.jobs[0].jobId
```

Errors from the API are raised with the HTTP status and the API's own message.
