#!/bin/bash
# Wrap triage, dedup, public IP extraction, and correlate.sh into one run.
# Usage: scripts/run-soc.sh [log-dir]
#
# Default is $HOME/home-soc/logs/batch-01. Needs OPENCTI_TOKEN in the
# environment. The inline Python step keeps only global, non-multicast
# addresses. Output (external-ips.txt, correlation.txt) stays on the
# host and is git-ignored. Do not commit it.

set -euo pipefail

BASE="$HOME/home-soc"
DIR="${1:-$BASE/logs/batch-01}"

: "${OPENCTI_TOKEN:?OpenCTI token is not loaded}"

echo "===== HOME SOC PIPELINE ====="
echo "Started: $(date)"
echo ""

"$BASE/scripts/triage.sh" "$DIR"

echo ""
"$BASE/scripts/deduplicate.sh" "$DIR"

echo ""
python3 - "$DIR" <<'PY'
import json
import ipaddress
import sys
from pathlib import Path

base = Path(sys.argv[1])
data = json.loads((base / "deduplicated.json").read_text())
ips = set()

for event in data:
    for field in ("source", "destination"):
        try:
            ip = ipaddress.ip_address(event.get(field))
            if ip.is_global and not ip.is_multicast:
                ips.add(str(ip))
        except (ValueError, TypeError):
            pass

(base / "external-ips.txt").write_text(
    "".join(ip + "\n" for ip in sorted(ips))
)

print("Unique public IPs:", len(ips))
PY

echo ""
"$BASE/scripts/correlate.sh" "$DIR" |
tee "$DIR/correlation.txt"

echo ""
echo "Pipeline completed: $(date)"
