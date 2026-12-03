#!/bin/bash
# Analyse the latest local PCAP with Suricata in Docker.
# Usage: scripts/analyse.sh
#
# Refuses to run while `tcpdump` is still active (`pgrep -x tcpdump`).
# Runs scripts/storage-check.sh, then Suricata 8.0.8 in `--runmode single`
# capped to `--cpus=2`. Writes logs to $HOME/home-soc/logs/<capture-name>/.
# If that directory already has a `.analysis-complete` marker, exits 0
# without re-running. If the directory exists without the marker, exits 1
# so an incomplete run cannot be overwritten silently. Requires a
# non-empty eve.json before the marker is written.
#
# Suricata output stays on the host and is git-ignored. Do not commit it.

set -euo pipefail

BASE="$HOME/home-soc"

if pgrep -x tcpdump >/dev/null; then
    echo "[ERROR] Packet capture still running"
    exit 1
fi

"$BASE/scripts/storage-check.sh"

PCAP=$(find "$BASE/captures" -name 'capture-*.pcap' |
    sort | tail -1)

if [ -z "$PCAP" ]; then
    echo "[ERROR] No packet capture found"
    exit 1
fi

NAME=$(basename "$PCAP" .pcap)
OUTPUT="$BASE/logs/$NAME"

if [ -f "$OUTPUT/.analysis-complete" ]; then
    echo "[OK] Capture already analysed"
    exit 0
fi

if [ -e "$OUTPUT" ]; then
    echo "[ERROR] Existing incomplete analysis: $OUTPUT"
    exit 1
fi

mkdir -p "$OUTPUT"

echo ""
echo "===== HOME SOC SURICATA ANALYSIS ====="
echo "Date: $(date)"
echo "Capture: $PCAP"
echo "Output: $OUTPUT"
echo ""

docker run --rm \
    --cpus=2 \
    -v "$PCAP:/pcap/input.pcap:ro" \
    -v "$OUTPUT:/var/log/suricata" \
    -v "$HOME/suricata-rules:/var/lib/suricata:ro" \
    jasonish/suricata:latest \
    --runmode single \
    -r /pcap/input.pcap \
    -l /var/log/suricata

test -s "$OUTPUT/eve.json"
touch "$OUTPUT/.analysis-complete"

echo ""
echo "===== ANALYSIS COMPLETE ====="
echo "Results: $OUTPUT"
