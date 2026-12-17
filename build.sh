#!/bin/sh
# Build all fenix 8 variants of the Analogue Tactical watch face.
# Uses the Connect IQ SDK from the sibling garmin-core checkout.
set -e
cd "$(dirname "$0")"

ROOT="$(cd .. && pwd)"
SDK="$ROOT/garmin-core/sdk/bin"
KEY="$ROOT/garmin-core/developer_key.der"

if [ ! -x "$SDK/monkeyc" ]; then
    echo "monkeyc not found at $SDK/monkeyc" >&2
    exit 1
fi

mkdir -p build
for d in fenix843mm fenix847mm fenix8pro47mm fenix8solar47mm fenix8solar51mm; do
    echo "== $d"
    "$SDK/monkeyc" -f monkey.jungle -o "build/analogue-tactical-$d.prg" -y "$KEY" -d "$d"
done

echo "== build ok"
echo "Run one variant in the simulator with:"
echo "  $SDK/monkeydo build/analogue-tactical-fenix847mm.prg fenix847mm"
