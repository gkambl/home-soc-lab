#!/usr/bin/env bash
# Collapse triaged alerts into unique findings.
# Usage: scripts/deduplicate.sh [log-dir]
#
# Reads  <log-dir>/triage.json        (output of scripts/triage.sh)
# Writes <log-dir>/deduplicated.json  (NDJSON, one finding per line)
#
# A finding is a unique (src_ip, dest_ip, signature_id) tuple, with:
#   first_seen, last_seen  earliest / latest alert timestamp for the tuple
#   count                  number of alerts collapsed into it
#   severity, signature    from the alert
#
# The output contains addresses from your network. It stays on the host and
# is covered by .gitignore. Do not commit it.

set -euo pipefail

dir=${1:-${SOC_LOG_DIR:-$HOME/home-soc/logs/batch-01}}
in="$dir/triage.json"
out="$dir/deduplicated.json"

if [[ ! -f "$in" ]]; then
  echo "triage.json not found in: $dir (run scripts/triage.sh first)" >&2
  exit 1
fi

jq -s -c '
  group_by([.src_ip, .dest_ip, .alert.signature_id])
  | map({
      src_ip:       .[0].src_ip,
      dest_ip:      .[0].dest_ip,
      signature_id: .[0].alert.signature_id,
      signature:    .[0].alert.signature,
      severity:     (map(.alert.severity) | min),
      first_seen:   (map(.timestamp) | min),
      last_seen:    (map(.timestamp) | max),
      count:        length
    })
  | sort_by(.first_seen)
  | .[]
' "$in" > "$out"

alerts=$(wc -l < "$in" | tr -d ' ')
findings=$(wc -l < "$out" | tr -d ' ')
echo "triage alerts:  $alerts"
echo "unique findings: $findings"
echo "written to:     $out"
