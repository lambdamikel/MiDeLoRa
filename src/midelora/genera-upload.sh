#!/bin/sh
# Copies MiDeLoRa to a Symbolics Lisp machine running Genera, over FTP:
#   src/midelora/genera-upload.sh --stage LOCAL-DIRECTORY
#
# --stage writes the same files, with the same names and contents, below a local
# directory instead (for a distribution, see Symbolics-XL1200-Programs).
#
#   src/midelora/genera-upload.sh ADDRESS [DIRECTORY]   e.g.  src/midelora/genera-upload.sh 192.168.1.15
#
# DIRECTORY defaults to >lispm>midelora> on the machine's LMFS (the home directory
# of the LISP-MACHINE user).  Only the Lisp sources go over (about 170 files), not
# the test data in prover/lubm, prover/KBs and below prover/dl-benchmark-suite.
# Everything goes in ASCII mode, so that the line ends become Genera's Return
# character; the files with old Macintosh line ends (CR) get Unix ones first.
# Set ONLY to a list of files (paths below src/midelora/) to copy just those,
# e.g. ONLY="prover/tools.lisp tools/heap.lisp".
set -e
STAGE=
if [ "$1" = --stage ]; then STAGE=${2:?usage: $0 --stage LOCAL-DIRECTORY}; fi
HOST=${1:?usage: $0 ADDRESS [DIRECTORY]}
DIR=${2:->lispm>midelora>}
[ -n "$STAGE" ] && DIR=
SRC=$(cd "$(dirname "$0")" && pwd)
FTP="curl -sS -P - -u lisp-machine:x"
url() { printf 'ftp://%s/%s' "$HOST" "$(printf '%s' "$1" | sed 's/>/%3E/g')"; }
send() {   # send TARGET: standard input to the machine's file TARGET (or below $STAGE)
  if [ -n "$STAGE" ]; then
    f="$STAGE/$(printf '%s' "$1" | tr '>' '/')"; mkdir -p "$(dirname "$f")"; cat > "$f"
  else
    $FTP -B --crlf -T - "$(url "$1")"
  fi
}
put() {   # put PATH-BELOW-SRC
  d=$(dirname "$1"); n=$(basename "$1" | tr 'A-Z' 'a-z')
  if [ "$d" = . ]; then target="$DIR$n"; else target="$DIR$(echo "$d" | tr '/A-Z' '>a-z')>$n"; fi
  tr '\r' '\n' < "$SRC/$1" | send "$target"
}
if [ -n "$ONLY" ]; then
  for f in $ONLY; do put "$f"; done
  echo "Copied $ONLY to $HOST:$DIR"; exit 0
fi
[ -n "$STAGE" ] || for d in "" basic-graph tables persistence graph-visualizer tools thematic-substrate \
         lracer query prover "prover>dl-benchmark-suite" "prover>lubm" "prover>results"; do
  $FTP -Q "MKD $DIR${d:+$d>}" "ftp://$HOST/" -o /dev/null 2>/dev/null || true
done
cd "$SRC"
for f in *.lisp basic-graph/*.lisp tables/*.lisp persistence/*.lisp graph-visualizer/*.lisp \
         tools/*.lisp thematic-substrate/*.lisp lracer/*.lisp query/*.lisp prover/*.lisp \
         prover/dl-benchmark-suite/*.lisp; do
  put "$f"
done
echo "MiDeLoRa copied to ${STAGE:-$HOST:$DIR}"
