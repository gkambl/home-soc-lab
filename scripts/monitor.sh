#!/bin/bash
# One end-to-end monitoring cycle: storage check, capture, analyse, correlate.
# Usage: scripts/monitor.sh
#
# Orchestration: storage-check.sh -> capture.sh -> analyse.sh -> run-soc.sh
# (`run-soc.sh` is the local wrapper that chains triage.sh, deduplicate.sh,
# external IP extraction, and correlate.sh; it is not in this repo yet).
#
# If OPENCTI_TOKEN is unset, it is loaded from $HOME/opencti/docker/.env
# (OPENCTI_ADMIN_TOKEN). The token is never passed as an argument or
# printed. Verifies that capture.sh wrote a new PCAP, and that
# analyse.sh left a `.analysis-complete` marker, before running the
# triage / dedup / correlation steps.

set -euo pipefail

BASE="$HOME/home-soc"

if [ -z "${OPENCTI_TOKEN:-}" ]; then
    export OPENCTI_TOKEN="$(grep '^OPENCTI_ADMIN_TOKEN=' \
        "$HOME/opencti/docker/.env" | cut -d= -f2-)"
fi

: "${OPENCTI_TOKEN:?OpenCTI token unavailable}"

echo "===== HOME SOC AUTOMATED MONITOR ====="
echo "Started: $(date)"

"$BASE/scripts/storage-check.sh"

BEFORE=$(find "$BASE/captures" -name 'capture-*.pcap' |
    sort | tail -1)

"$BASE/scripts/capture.sh"

PCAP=$(find "$BASE/captures" -name 'capture-*.pcap' |
    sort | tail -1)

if [ -z "$PCAP" ] || [ "$PCAP" = "$BEFORE" ]; then
    echo "[ERROR] No new capture found"
    exit 1
fi

"$BASE/scripts/analyse.sh"

NAME=$(basename "$PCAP" .pcap)
OUTPUT="$BASE/logs/$NAME"

test -f "$OUTPUT/.analysis-complete"

"$BASE/scripts/run-soc.sh" "$OUTPUT"

echo ""
echo "===== MONITORING CYCLE COMPLETE ====="
echo "Finished: $(date)"
echo "Results: $OUTPUT"
