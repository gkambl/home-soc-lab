#!/usr/bin/env bash
# Check external IPs against observables in a local OpenCTI instance.
# Usage: scripts/correlate.sh [log-dir]
#
# Reads <log-dir>/external-ips.txt (one public IP per line; build it locally
# from the triage output and keep it out of git).
#
# Auth: export OPENCTI_TOKEN in your shell BEFORE running. Load it from the
# OpenCTI .env file without echoing it or typing it onto a command line:
#
#   export OPENCTI_TOKEN="$(grep '^OPENCTI_ADMIN_TOKEN=' .env | cut -d= -f2-)"
#
# Optional: OPENCTI_URL (default http://localhost:8080/graphql).
#
# Output is one line per IP: [MATCH], [NO MATCH] or [ERROR], then a summary.
# A match means an observable with exactly that value exists in OpenCTI.
# "No match" only means OpenCTI has no such observable. It is not a verdict
# that the address is safe.

set -euo pipefail

dir=${1:-${SOC_LOG_DIR:-$HOME/home-soc/logs/batch-01}}
url=${OPENCTI_URL:-http://localhost:8080/graphql}
list="$dir/external-ips.txt"

: "${OPENCTI_TOKEN:?OpenCTI token is not loaded (see header of this script)}"

if [[ ! -f "$list" ]]; then
  echo "external-ips.txt not found in: $dir" >&2
  exit 1
fi

echo "===== HOME SOC THREAT INTELLIGENCE ====="
echo "Date: $(date)"
echo ""

total=0
matched=0
errors=0

while IFS= read -r ip; do
  [[ -z "$ip" ]] && continue
  total=$((total + 1))

  query=$(jq -nc --arg ip "$ip" \
    '{query: ("{ stixCyberObservables(search: " +
    ($ip | tojson) +
    ", first: 100) { edges { node { id entity_type observable_value } } } }")}')

  if response=$(curl --fail --max-time 15 -sS \
      -X POST "$url" \
      -H "Content-Type: application/json" \
      -H "Authorization: Bearer $OPENCTI_TOKEN" \
      -d "$query"); then

    if echo "$response" | jq -e \
        '.errors or (.data.stixCyberObservables.edges | type != "array")' \
        >/dev/null; then
      echo "[ERROR] $ip - API query failed"
      errors=$((errors + 1))
    else
      count=$(echo "$response" | jq --arg ip "$ip" \
        '[.data.stixCyberObservables.edges[].node |
        select(.observable_value == $ip)] | length')

      if [[ "$count" -gt 0 ]]; then
        echo "[MATCH] $ip - $count observables"
        matched=$((matched + 1))
      else
        echo "[NO MATCH] $ip"
      fi
    fi
  else
    echo "[ERROR] $ip - Connection failed"
    errors=$((errors + 1))
  fi

  sleep 1
done < "$list"

echo ""
echo "Summary: $matched/$total matched, $errors errors"
