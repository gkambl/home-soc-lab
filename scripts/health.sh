#!/bin/bash
# Quick status check for the local Home SOC stack.
# Usage: scripts/health.sh
#
# macOS-only: uses `route get default` for the interface and
# `sysctl vm.swapusage` for swap. Prints OpenCTI HTTP status,
# Elasticsearch cluster health, lab directory sizes, free disk,
# and whether tcpdump is running. Read-only; changes nothing.

echo "===== HOME SOC HEALTH CHECK ====="
echo "Date: $(date)"

echo ""
echo "===== NETWORK ====="
route get default | grep interface

echo ""
echo "===== OPENCTI ====="
curl --max-time 10 -s -o /dev/null \
-w "HTTP: %{http_code} | Response: %{time_total}s\n" \
http://localhost:8080

echo ""
echo "===== ELASTICSEARCH ====="
docker exec xtm-elasticsearch-1 \
curl --max-time 10 -s \
'http://localhost:9200/_cluster/health' |
jq '{status,active_shards,unassigned_shards}'

echo ""
echo "===== STORAGE ====="
du -sh "$HOME"/home-soc/*

echo ""
echo "===== AVAILABLE DISK ====="
df -h /

echo ""
echo "===== MAC SWAP ====="
sysctl vm.swapusage

echo ""
echo "===== PACKET CAPTURE PROCESS ====="
pgrep -fl tcpdump || echo "No active capture"

echo ""
echo "===== HEALTH CHECK COMPLETE ====="
