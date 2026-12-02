#!/usr/bin/env bash
# Filter raw Suricata alerts down to the ones worth a human look.
# Usage: scripts/triage.sh [log-dir]
#
# Reads  <log-dir>/eve.json   (Suricata EVE NDJSON, one JSON object per line)
# Writes <log-dir>/triage.json (NDJSON, one alert per line)
#
# Dropped as known routine noise (matched against the alert signature):
#   - STUN Binding Request / Response (WebRTC and NAT traversal)
#   - SURICATA Ethertype unknown
#   - SURICATA STREAM excessive retransmissions
# Override the pattern with NOISE_REGEX if your baseline differs.
#
# Safety rule: any alert with severity 1 or 2 is ALWAYS kept, even if its
# signature matches the noise pattern.
#
# The output contains addresses from your network. It stays on the host and
# is covered by .gitignore. Do not commit it.

set -euo pipefail

dir=${1:-${SOC_LOG_DIR:-$HOME/home-soc/logs/batch-01}}
noise=${NOISE_REGEX:-'STUN Binding|Ethertype unknown|excessive retransmissions'}
in="$dir/eve.json"
out="$dir/triage.json"

if [[ ! -f "$in" ]]; then
  echo "eve.json not found in: $dir" >&2
  exit 1
fi

jq -c --arg noise "$noise" '
  select(.event_type == "alert")
  | select((.alert.severity <= 2) or ((.alert.signature | test($noise)) | not))
' "$in" > "$out"

raw=$(jq -c 'select(.event_type == "alert")' "$in" | wc -l | tr -d ' ')
kept=$(wc -l < "$out" | tr -d ' ')
echo "raw alerts:     $raw"
echo "triage alerts:  $kept"
echo "dropped (noise): $((raw - kept))"
echo "written to:     $out"
