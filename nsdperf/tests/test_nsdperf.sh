#!/usr/bin/env bash
# Tests for nsdperf-srcbind: the patch applies, builds, and really binds the source.
#
#   NSDPERF_C=/path/to/nsdperf.C nsdperf/tests/test_nsdperf.sh
#
# nsdperf.C is IBM's and is not in this repo. Take it from the gpfs.base package
# (/usr/lpp/mmfs/samples/net/nsdperf.C) or the media. Without it the source-
# dependent tests are SKIPPED (exit 0), never faked.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
T="${HERE}/.."
SRC="${NSDPERF_C:-/usr/lpp/mmfs/samples/net/nsdperf.C}"
W="$(mktemp -d)"; trap 'kill $(jobs -p) 2>/dev/null; rm -rf "$W"' EXIT
fail=0; pass=0
ok()  { pass=$((pass+1)); echo "ok   $1"; }
bad() { fail=$((fail+1)); echo "FAIL $1"; }
chk() { local n="$1"; shift; if "$@" >"${W}/out" 2>&1; then ok "$n"; else bad "$n"; sed 's/^/     /' "${W}/out" | tail -5; fi; }
refuses() { local n="$1" rc="$2"; shift 2; "$@" >"${W}/out" 2>&1; local g=$?; if [ "$g" = "$rc" ]; then ok "$n"; else bad "$n (rc $g, wanted $rc)"; fi; }

chk "script and patch are present" test -x "${T}/build-nsdperf.sh" -a -s "${T}/nsdperf-srcbind.patch"
chk "script is valid bash" bash -n "${T}/build-nsdperf.sh"
refuses "unknown argument is refused (2)" 2 "${T}/build-nsdperf.sh" --nope
refuses "bad --rdma is refused (2)" 2 "${T}/build-nsdperf.sh" --rdma maybe
refuses "missing source is refused (3)" 3 "${T}/build-nsdperf.sh" --src "${W}/none.C" --out "${W}/o"
printf 'static const string version = "9.99";\n' > "${W}/wrong.C"
refuses "wrong nsdperf version is refused (3)" 3 "${T}/build-nsdperf.sh" --src "${W}/wrong.C" --out "${W}/o"
printf 'static const string version = "1.32";\nint x;\n' > "${W}/nopatch.C"
refuses "right version but different source: patch does not apply (4)" 4 "${T}/build-nsdperf.sh" --src "${W}/nopatch.C" --out "${W}/o"

if [ ! -r "$SRC" ]; then
    echo "SKIP source-dependent tests: no $SRC (set NSDPERF_C)"; echo "pass=$pass fail=$fail skipped"; [ "$fail" = 0 ]; exit
fi
cp "$SRC" "${W}/orig.C"; before="$(sha256sum "$SRC" | cut -d' ' -f1)"
chk "patch applies to IBM's source (dry run)" bash -c "cd '$W' && mkdir d && cp orig.C d/nsdperf.C && cd d && patch -p1 --dry-run -i '${T}/nsdperf-srcbind.patch'"
chk "build succeeds (TCP)" "${T}/build-nsdperf.sh" --src "$SRC" --out "${W}/bin" --rdma no
chk "installed source is untouched" test "$(sha256sum "$SRC" | cut -d' ' -f1)" = "$before"
chk "binary exists" test -x "${W}/bin/nsdperf"
chk "build record written" grep -q 'nsdperf-srcbind' "${W}/bin/nsdperf.build"

# Functional: a connection to 127.0.0.1 must leave from 127.0.0.2.
PORT=$((20000 + RANDOM % 20000))
"${W}/bin/nsdperf" -s -p "$PORT" >"${W}/srv.log" 2>&1 &
sleep 1
( echo "server 127.0.0.1"; sleep 4; echo quit ) | NSDPERF_SRC_MAP="127.0.0.1=127.0.0.2" "${W}/bin/nsdperf" -p "$PORT" >"${W}/ctl.log" 2>&1 &
sleep 2
if command -v ss >/dev/null 2>&1; then
    if ss -tn state established "( dport = :$PORT )" 2>/dev/null | grep -q '127.0.0.2'; then ok "mapped connection leaves from the chosen source (127.0.0.2)"; else bad "mapped connection did not use 127.0.0.2"; ss -tn | tail -5; fi
else echo "SKIP source check: no ss"; fi
wait %2 2>/dev/null
( echo "server 127.0.0.1"; sleep 3; echo quit ) | "${W}/bin/nsdperf" -p "$PORT" >"${W}/ctl2.log" 2>&1 &
sleep 2
if command -v ss >/dev/null 2>&1; then
    if ss -tn state established "( dport = :$PORT )" 2>/dev/null | grep -q '127.0.0.2'; then bad "unmapped run used 127.0.0.2"; else ok "without the map the kernel chooses (patch is inert)"; fi
fi
wait %3 2>/dev/null
( echo "server 127.0.0.1"; echo quit ) | NSDPERF_SRC_MAP="127.0.0.1=203.0.113.9" "${W}/bin/nsdperf" -p "$PORT" >"${W}/ctl3.log" 2>&1
if grep -q 'bind to source 203.0.113.9' "${W}/ctl3.log"; then ok "an unusable source address is reported, not ignored"; else bad "bad source not reported"; tail -3 "${W}/ctl3.log"; fi

if "${T}/build-nsdperf.sh" --src "$SRC" --out "${W}/bin2" --rdma auto 2>&1 | grep -q 'nsdperf-rdma'; then
    chk "RDMA build produced a binary" test -x "${W}/bin2/nsdperf-rdma"
else echo "SKIP RDMA build: no verbs headers here"; fi
echo "pass=$pass fail=$fail"
[ "$fail" = 0 ]
