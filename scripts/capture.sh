#!/bin/bash
# Bounded 5-minute packet capture on the default-route interface.
# Usage: scripts/capture.sh
#
# Runs scripts/storage-check.sh before and after the capture. Detects
# the interface with `route get default` (Wi-Fi was `en0` on 3 Dec 2026).
# `tcpdump` rotates at 300 seconds and stops after one file (`-G 300 -W 1`).
# Requires sudo for tcpdump. PCAPs stay on the host and are git-ignored.

set -euo pipefail

BASE="$HOME/home-soc"

"$BASE/scripts/storage-check.sh"

INTERFACE=$(route get default | awk '/interface:/ {print $2; exit}')

if [ -z "$INTERFACE" ]; then
    echo "[ERROR] Network interface not found"
    exit 1
fi

echo ""
echo "===== HOME SOC PACKET CAPTURE ====="
echo "Started: $(date)"
echo "Interface: $INTERFACE"
echo "Duration: 5 minutes"
echo ""

sudo tcpdump \
    -i "$INTERFACE" \
    -n \
    -s 0 \
    -G 300 \
    -W 1 \
    -w "$BASE/captures/capture-%Y%m%d-%H%M%S.pcap"

echo ""
echo "===== CAPTURE COMPLETED ====="
echo "Finished: $(date)"

"$BASE/scripts/storage-check.sh"
