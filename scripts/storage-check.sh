#!/bin/bash
# Enforce a 20 GiB capture cap and a 100 GiB free-disk floor.
# Usage: scripts/storage-check.sh
#
# Measures $HOME/home-soc/captures with `du -sk` and free space on the
# volume that holds the lab workspace with `df -k`. Exits 1 if either
# limit is breached. Safe to call before and after a capture.

set -euo pipefail

BASE="$HOME/home-soc"

MAX_CAPTURE_KB=$((20 * 1024 * 1024))
MIN_FREE_KB=$((100 * 1024 * 1024))

CAPTURE_KB=$(du -sk "$BASE/captures" | awk '{print $1}')
FREE_KB=$(df -k "$BASE" | awk 'NR==2 {print $4}')

echo "===== HOME SOC STORAGE SAFETY ====="
echo "Date: $(date)"
echo ""

echo "Capture storage:"
du -sh "$BASE/captures"

echo ""
echo "Available disk:"
df -h "$BASE"

echo ""

if [ "$CAPTURE_KB" -ge "$MAX_CAPTURE_KB" ]; then
    echo "[WARNING] Capture storage limit reached"
    exit 1
fi

if [ "$FREE_KB" -lt "$MIN_FREE_KB" ]; then
    echo "[WARNING] Insufficient free disk space"
    exit 1
fi

echo "[OK] Capture storage below 20 GiB"
echo "[OK] Available disk above 100 GiB"
echo "[OK] Storage safety check passed"
