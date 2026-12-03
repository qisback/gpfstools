# gpfstools

Small, standalone tools for IBM Storage Scale (GPFS). Each tool lives in its own
folder with its own README.

| Folder | What it is |
|---|---|
| [nsdperf/](nsdperf/) | IBM's `nsdperf` patched to bind a source address per connection, so multi-rail networks can be tested rail by rail. |
| [PSGpfsApi/](PSGpfsApi/) | PowerShell 7 module for the Storage Scale REST API v2: cmdlets for filesystems, filesets, quotas, snapshots, pools, disks, nodes, NFS/SMB exports and async jobs. |
| [gpfsagent/](gpfsagent/) | Chat with a cluster in plain English: Claude answers questions by calling the Storage Scale REST API v3. Read-only by default; terminal and web UI, runs natively or in Docker. |

No IBM source is included; tools that patch IBM code build from the copy shipped
with Storage Scale.
