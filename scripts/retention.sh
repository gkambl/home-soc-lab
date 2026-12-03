#!/bin/bash
# Read-only retention preview for PCAPs older than 24 hours.
# Usage: scripts/retention.sh
#
# Scans $HOME/home-soc/captures for `capture-*.pcap` files with `-mmin +1440`.
# A file is flagged [CLEANUP CANDIDATE] only when all of these hold:
#   $HOME/home-soc/logs/<name>/.analysis-complete
#   $HOME/home-soc/logs/<name>/.pipeline-complete
#   $HOME/home-soc/logs/<name>/correlation.txt
# and correlation.txt contains no lines matching `^\[ERROR\]`,
# and none of these exist:
#   $HOME/home-soc/logs/<name>/.preserve
#   $HOME/home-soc/evidence/<name>.pcap
#   $HOME/home-soc/evidence/<name>
# Otherwise the file is preserved as [PRESERVE - UNVERIFIED] or
# [PRESERVE - CORRELATION ERROR].
#
# This script deletes nothing (`Files deleted: 0`). It is a dry-run preview.

set -euo pipefail

BASE="$HOME/home-soc"
COUNT=0

echo "===== HOME SOC RETENTION PREVIEW ====="
echo "Date: $(date)"
echo "Mode: READ ONLY"
echo ""

while IFS= read -r file; do
    name=$(basename "$file" .pcap)

    if [ -f "$BASE/logs/$name/.analysis-complete" ] &&
       [ -f "$BASE/logs/$name/.pipeline-complete" ] &&
       [ ! -e "$BASE/logs/$name/.preserve" ] &&
       [ ! -e "$BASE/evidence/$name.pcap" ] &&
       [ ! -e "$BASE/evidence/$name" ] &&
       [ -f "$BASE/logs/$name/correlation.txt" ]; then

        if grep -q '^\[ERROR\]' "$BASE/logs/$name/correlation.txt"; then
            echo "[PRESERVE - CORRELATION ERROR] $name"
        else
            echo "[CLEANUP CANDIDATE] $name"
            COUNT=$((COUNT + 1))
        fi
    else
        echo "[PRESERVE - UNVERIFIED] $name"
    fi

done < <(find "$BASE/captures" \
    -type f -name 'capture-*.pcap' -mmin +1440)

echo ""
echo "Cleanup candidates: $COUNT"
echo "Files deleted: 0"
echo "===== RETENTION PREVIEW COMPLETE ====="
