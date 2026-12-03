#!/usr/bin/env bash
# Build nsdperf with the source-address patch, from IBM's own sample source.
#
#   build-nsdperf.sh [--src FILE] [--out DIR] [--rdma auto|yes|no] [--cxx g++]
#
# nsdperf is IBM's network benchmark for Storage Scale. It ships as source in the
# gpfs.base package at /usr/lpp/mmfs/samples/net/nsdperf.C. This script:
#
#   1. copies that file to a private temporary directory (IBM's installed files
#      are never modified),
#   2. checks it is the version the patch was made against,
#   3. applies nsdperf-srcbind.patch to the copy,
#   4. compiles it to DIR/nsdperf (TCP) and, if the RDMA headers are present or
#      --rdma yes is given, DIR/nsdperf-rdma (-DRDMA, -libverbs -lrdmacm).
#
# Nothing is downloaded. Needs: g++ (gcc-c++), patch; for RDMA also
# libibverbs-devel and librdmacm-devel (rdma-core-devel).
#
# Exit codes: 0 built; 2 bad arguments; 3 a precondition failed (message says what to
# do); 4 the patch did not apply; 5 the compile failed.
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PATCH="${HERE}/nsdperf-srcbind.patch"
SRC="/usr/lpp/mmfs/samples/net/nsdperf.C"
OUT="."
RDMA="auto"
CXX="${CXX:-g++}"
EXPECT_VERSION="1.32"

die() { printf '[NSDB-%s] %s\n' "$2" "$3" >&2; exit "$1"; }

while [ $# -gt 0 ]; do
    case "$1" in
        --src)  SRC="${2:-}"; shift 2 ;;
        --out)  OUT="${2:-}"; shift 2 ;;
        --rdma) RDMA="${2:-}"; shift 2 ;;
        --cxx)  CXX="${2:-}"; shift 2 ;;
        -h|--help) sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) die 2 001 "unknown argument '$1'. Use --src FILE, --out DIR, --rdma auto|yes|no, --cxx COMPILER." ;;
    esac
done
case "$RDMA" in auto|yes|no) ;; *) die 2 002 "--rdma takes auto, yes or no, not '$RDMA'." ;; esac

[ -r "$SRC" ] || die 3 003 "cannot read $SRC. The nsdperf source comes with the gpfs.base package (samples/net); install it, or pass --src with a copy of nsdperf.C taken from the Storage Scale media."
[ -r "$PATCH" ] || die 3 004 "the patch $PATCH is missing from this directory."
command -v "$CXX" >/dev/null 2>&1 || die 3 005 "$CXX is not installed. Install gcc-c++ (RHEL) or g++ (Debian) from the site's package mirror."
command -v patch >/dev/null 2>&1 || die 3 006 "patch is not installed. Install the 'patch' package from the site's package mirror."

got="$(sed -n 's/^static const string version = "\([^"]*\)";.*/\1/p' "$SRC" | head -1)"
[ "$got" = "$EXPECT_VERSION" ] || die 3 007 "$SRC is nsdperf version '${got:-unknown}'; the patch was made against $EXPECT_VERSION. Check the patch against the new source (patch --dry-run) and update EXPECT_VERSION in this script."

mkdir -p "$OUT" || die 3 008 "cannot create $OUT."
WORK="$(mktemp -d "${TMPDIR:-/tmp}/nsdperf-build.XXXXXX")" || die 3 009 "cannot make a temporary directory."
trap 'rm -rf "$WORK"' EXIT
cp "$SRC" "${WORK}/nsdperf.C" || die 3 010 "cannot copy $SRC."
( cd "$WORK" && patch -p1 --no-backup-if-mismatch -s -i "$PATCH" >/dev/null 2>"${WORK}/patch.err" ) \
    || { cat "${WORK}/patch.err" >&2; die 4 011 "nsdperf-srcbind.patch does not apply to $SRC. The file differs from the one the patch was made against; the original is untouched."; }

OPT="-O2"
LIBS="-lpthread -lrt"
"$CXX" $OPT -o "${OUT}/nsdperf" "${WORK}/nsdperf.C" $LIBS 2>"${WORK}/cc.err" \
    || { tail -20 "${WORK}/cc.err" >&2; die 5 012 "the TCP build failed."; }
echo "built ${OUT}/nsdperf (TCP, source-address patch)"

have_rdma_headers() {
    printf '#include <infiniband/verbs.h>\n#include <rdma/rdma_cma.h>\nint main(){return 0;}\n' \
        | "$CXX" -x c++ -fsyntax-only - >/dev/null 2>&1
}
if [ "$RDMA" = "yes" ] || { [ "$RDMA" = "auto" ] && have_rdma_headers; }; then
    "$CXX" $OPT -DRDMA -o "${OUT}/nsdperf-rdma" "${WORK}/nsdperf.C" $LIBS -libverbs -lrdmacm 2>"${WORK}/cc.err" \
        || { tail -20 "${WORK}/cc.err" >&2; die 5 013 "the RDMA build failed. Install libibverbs-devel and librdmacm-devel, or use --rdma no."; }
    echo "built ${OUT}/nsdperf-rdma (RDMA verbs, source-address patch)"
else
    echo "no RDMA build: the verbs headers are not installed (use --rdma yes to insist)"
fi
printf 'nsdperf %s + nsdperf-srcbind.patch\n' "$got" > "${OUT}/nsdperf.build"
exit 0
