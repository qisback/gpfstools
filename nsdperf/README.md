# nsdperf with a source address per connection

IBM's `nsdperf` measures the network the way Storage Scale's NSD client and server
use it (see `README` next to the source in `/usr/lpp/mmfs/samples/net`). It is
shipped as source in the `gpfs.base` package, and you compile it yourself.

## Why a patch

Stock nsdperf takes destination hosts only; the kernel picks the source address.
On a multi-rail node where every rail has its own address and its own routing
table (source-based routing, which is what Storage Scale's multi-rail over TCP
needs), that choice is wrong or arbitrary: connections to several rails of one
server all leave from one address, so the "multi-rail" test uses one rail.

`nsdperf-srcbind.patch` adds one thing and changes nothing else: an environment
variable read by the process that opens the connection,

```
NSDPERF_SRC_MAP="DEST=SRC[@DEV],DEST=SRC[@DEV],..."
```

Each outgoing TCP connection to `DEST` is `bind()`-ed to the local address `SRC`
before `connect()`, and with `@DEV` also bound to that device (`SO_BINDTODEVICE`).
A destination not listed is left to the kernel; with the variable unset the
program behaves exactly as IBM's. A source that cannot be bound is reported,
never silently ignored. The wire protocol and the version string (1.32) are
unchanged, so patched and stock builds interoperate.

Set it on the process that starts the connections: each **client** node's
`nsdperf -s` (clients open the data connections) and the node you run the
controller on.

## Building

```bash
nsdperf/build-nsdperf.sh --out /opt/nsdperf           # from /usr/lpp/mmfs/samples/net
nsdperf/build-nsdperf.sh --src /media/nsdperf.C --out ./bin --rdma yes
```

The script copies IBM's `nsdperf.C` to a temporary directory, refuses a version
other than the one the patch was made for, applies the patch to the copy, and
compiles `nsdperf` (TCP) and, when `libibverbs-devel` and `librdmacm-devel` are
present or `--rdma yes` is given, `nsdperf-rdma`. IBM's installed files are never
modified, and nothing is downloaded. Needs `g++` and `patch`.

## Testing

```bash
NSDPERF_C=/usr/lpp/mmfs/samples/net/nsdperf.C nsdperf/tests/test_nsdperf.sh
```

Checks the refusals, that the patch applies, that the installed source is left
alone, and, on loopback, that a mapped connection really leaves from the chosen
source (127.0.0.2) and an unmapped one does not. IBM's source is not in this
repository; without it the source-dependent tests are skipped and say so.

## Re-basing on a new nsdperf

If a new Storage Scale release changes `nsdperf.C`, `build-nsdperf.sh` stops with
exit 3 (version) or 4 (patch does not apply). Re-apply the hunk by hand, regenerate
the patch with `diff -u`, and update `EXPECT_VERSION`.
