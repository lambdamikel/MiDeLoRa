#!/bin/sh
# Copies MiDeLoRa to a Symbolics Lisp machine running Genera, over FTP:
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
HOST=${1:?usage: $0 ADDRESS [DIRECTORY]}
DIR=${2:->lispm>midelora>}
SRC=$(cd "$(dirname "$0")" && pwd)
FTP="curl -sS -P - -u lisp-machine:x"
url() { printf 'ftp://%s/%s' "$HOST" "$(printf '%s' "$1" | sed 's/>/%3E/g')"; }
put() {   # put PATH-BELOW-SRC
  d=$(dirname "$1"); n=$(basename "$1" | tr 'A-Z' 'a-z')
  if [ "$d" = . ]; then target="$DIR$n"; else target="$DIR$(echo "$d" | tr '/A-Z' '>a-z')>$n"; fi
  tr '\r' '\n' < "$SRC/$1" | $FTP -B --crlf -T - "$(url "$target")"
}
if [ -n "$ONLY" ]; then
  for f in $ONLY; do put "$f"; done
  echo "Copied $ONLY to $HOST:$DIR"; exit 0
fi
for d in "" basic-graph tables persistence graph-visualizer tools thematic-substrate \
         lracer query prover "prover>dl-benchmark-suite" "prover>lubm" "prover>results"; do
  $FTP -Q "MKD $DIR${d:+$d>}" "ftp://$HOST/" -o /dev/null 2>/dev/null || true
done
cd "$SRC"
for f in *.lisp basic-graph/*.lisp tables/*.lisp persistence/*.lisp graph-visualizer/*.lisp \
         tools/*.lisp thematic-substrate/*.lisp lracer/*.lisp query/*.lisp prover/*.lisp \
         prover/dl-benchmark-suite/*.lisp; do
  put "$f"
done
echo "MiDeLoRa copied to $HOST:$DIR"
