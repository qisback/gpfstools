# gpfstools

Small, standalone tools for IBM Storage Scale (GPFS). Each tool lives in its own
folder with its own README.

| Folder | What it is |
|---|---|
| [nsdperf/](nsdperf/) | IBM's `nsdperf` patched to bind a source address per connection, so multi-rail networks can be tested rail by rail. |

No IBM source is included; tools that patch IBM code build from the copy shipped
with Storage Scale.
