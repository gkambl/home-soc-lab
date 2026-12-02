# Rotating packet capture, Suricata batch run, and Docker resource tuning

**Date:** 2026-12-01, about 15:11–16:00 (Europe/Amsterdam) · **Host:** MacBook Pro (64 GB RAM), Wi-Fi interface `en0` · **Status:** batch 01 captured and triaged (0 high/medium alerts); OpenCTI and Elasticsearch healthy after resource tuning

## Goal

Move from single-file test captures to a structured, rotating packet capture workflow, run Suricata 8.0.8 in batch mode across the full capture set, and establish a first real-world alert baseline while keeping the local OpenCTI stack stable.

No IP addresses (IPv4 or IPv6), MAC addresses, hostnames, or raw packet captures from this session are recorded here or committed to the repo.

## Pre-flight and workspace setup

Before capturing, I confirmed the OpenCTI Docker stack was up (24 containers running, OpenCTI returning `HTTP 200` on `localhost:8080`, Elasticsearch at ~5.87 GiB of the 13.65 GiB Docker VM limit) and verified the ET Open ruleset (`suricata.rules`, 44 MB) from the [previous Suricata setup](2026-11-27-zeek-suricata-docker.md).

I created a private local workspace for captures and logs and ran a 100-packet `tcpdump` smoke test on `en0` (0 kernel drops):

```bash
mkdir -p ~/home-soc/{captures,logs,scripts,processed}
chmod 700 ~/home-soc
sudo tcpdump -i en0 -n -c 100
```

## Rotating capture (batch 01)

Captured ~37 minutes of live traffic on `en0`, rotating PCAP files every 5 minutes (`-G 300`):

```bash
sudo tcpdump -i en0 -n -s 0 -G 300 -w "$HOME/home-soc/captures/capture-%Y%m%d-%H%M%S.pcap"
sudo chown -R "$(id -un)":staff ~/home-soc/captures
```

- **Files written:** 8 rotating PCAPs (5.4 MB to 200 MB each, ~904 MB total on disk)
- **Packets captured:** 1,177,084 (1,177,090 received by filter)
- **Kernel drops:** 0

## Suricata batch processing

Processed the entire capture directory in one containerised Suricata run, capped to 4 CPUs with read-only mounts for the PCAPs and rules:

```bash
mkdir -p ~/home-soc/logs/batch-01
docker run --rm \
  --cpus=4 \
  -v "$HOME/home-soc/captures:/pcap:ro" \
  -v "$HOME/home-soc/logs/batch-01:/var/log/suricata" \
  -v "$HOME/suricata-rules:/var/lib/suricata:ro" \
  jasonish/suricata:latest \
  -r /pcap \
  -l /var/log/suricata
```

- **Engine:** Suricata `8.0.8 RELEASE` (USER mode; threads `RX: 1 W: 16 FM: 1 FR: 1`)
- **Processed:** 8 files, 1,177,084 packets, 930,305,155 bytes (~930 MB)

## Docker stall and memory tuning

Right after the Suricata batch run, `docker compose ps` and `curl http://localhost:8080` hung, and `docker info` reported an unreachable daemon socket.

After restarting Docker Desktop, host diagnostics (`sysctl vm.swapusage`, `memory_pressure`, `ps`) showed why the stack had stalled:

- **Swap pressure:** 18.3 GB of 19.5 GB swap was in use despite 64 GB physical RAM.
- **Contending processes:** Apple Notes (`Notes.app`) was holding ~14.6 GB RSS at 100% CPU alongside the ~15.1 GB Docker Desktop VM.

To give the core OpenCTI stack headroom, I stopped five containers not needed during offline PCAP triage:

```bash
docker compose stop xtm-one xtm-one-worker xtm-composer connector-mitre connector-threatfox
```

**Result after restart and trim:**

- Swap usage dropped from **18.3 GB** to **9.3 GB**.
- OpenCTI responded `HTTP 200` in **5.16 ms**.
- Elasticsearch cluster health returned **`green`** (1 node, 17/17 active primary shards, 0 unassigned).

**Lesson:** when Docker stalls on a laptop lab, check host-level swap and non-Docker processes before blaming the containers, and keep optional connectors stopped during batch ingestion runs.

## Alert triage (`batch-01/eve.json`)

Queried `eve.json` with `jq` for alert counts and any severity 1 or 2 hits:

```bash
jq -r 'select(.event_type=="alert") | .alert.signature' ~/home-soc/logs/batch-01/eve.json | sort | uniq -c | sort -nr
jq -r 'select(.event_type=="alert" and .alert.severity<=2) | [.timestamp,.src_ip,.dest_ip,.alert.signature] | @tsv' ~/home-soc/logs/batch-01/eve.json
```

- **Severity 1 & 2 alerts:** **0**
- **Severity 3 alerts:** **2,051**

| Count | Signature | Triage notes |
| ---: | --- | --- |
| 800 | `SURICATA Ethertype unknown` | Expected LAN/protocol noise |
| 524 | `ET INFO Session Traversal Utilities for NAT (STUN Binding Response)` | Normal WebRTC / NAT traversal |
| 468 | `ET INFO Session Traversal Utilities for NAT (STUN Binding Request)` | Normal WebRTC / NAT traversal |
| 223 | `ET INFO Session Traversal Utilities for NAT (STUN Binding Request On Non-Standard High Port)` | Normal WebRTC / NAT traversal |
| 10 | `ET INFO Observed Ninja/NinjaOne RMM Domain (ninjarmm.com) in TLS SNI` | Expected RMM software on this host; confirmed candidate for documented suppression/tuning |
| 8 | `SURICATA TLS invalid record type` | Minor transport anomaly |
| 7 | `SURICATA STREAM excessive retransmissions` | Wi-Fi / stream retransmission noise |
| 4 | `ET USER_AGENTS Go HTTP Client User-Agent` | Outbound Go client traffic; verify expected local tooling |
| 4 | `ET INFO Go-http-client User-Agent Observed Outbound` | Same traffic matched by informational rule |
| 2 | `SURICATA Applayer Detect protocol only one direction` | Asymmetric/partial flow capture |
| 1 | `SURICATA STREAM Packet with invalid timestamp` | Single-packet stream anomaly |

Over 98% of the alerts are routine STUN and unknown-ethertype noise. The 10 NinjaOne RMM SNI hits are confirmed expected software on this host—a good real-world example of benign RMM traffic to document and tune with a Suricata suppression rule rather than ignoring blindly. The 8 Go HTTP client hits remain to be matched against local tooling.

## Next steps

1. Document a Suricata threshold/suppression config for the confirmed NinjaOne RMM traffic, and verify the Go HTTP client hits against expected local processes.
2. Add a small script in `~/home-soc/scripts` to automate rotating capture processing and move processed PCAPs into `~/home-soc/processed`.
3. Feed curated alerts and observables from `eve.json` into OpenCTI alongside the confirmed assets from [LAN asset discovery](2026-11-27-lan-asset-discovery.md).

**Follow-up (2 Dec):** the alert follow-up (the NinjaOne check in item 1, and item 3) was started in [Alert triage, deduplication, and OpenCTI correlation](2026-12-02-triage-deduplication-and-opencti-correlation.md): the alerts were triaged, deduplicated and checked against OpenCTI, but suppression rules, the Go HTTP client check and ingestion into OpenCTI are still to do.

Back to the [lab README](../../README.md).
