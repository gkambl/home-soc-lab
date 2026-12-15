# Home SOC lab

A personal, self-hosted threat-intelligence and network-monitoring lab. I stood up OpenCTI on Docker Compose on a Mac in November 2026, then recovered the stack after it ran itself out of memory. Between 26 Nov and 3 Dec 2026 I built a capture-and-detection pipeline in front of it: rotating `tcpdump` captures, Suricata 8.0.8 and Zeek in Docker, scripted alert triage and deduplication, a live check of external IPs against OpenCTI's GraphQL API, and an automated monitoring loop with storage checks and a read-only retention preview.

This README is what was set up, what broke, and what I got wrong. It does not include compose files with credentials, hostnames, IP addresses, API keys or `.env` values.

1–3 Dec numbers, in brief: 1.17M packets captured with 0 kernel drops on 1 Dec. 2,051 raw Suricata ET Open alerts in about 37 minutes, 98.6% of them routine noise. 29 alerts left after triage, 24 unique findings after dedup. 0 of 16 external IPs matched in OpenCTI. On 3 Dec the automated loop completed three 5-minute cycles (16,857, 10,816 and 51,735 packets, 0 kernel drops; OpenCTI matches 0 of 2, 0 of 2 and 0 of 4). Retention preview ran twice and still deleted nothing. A health check at 15:10 CET showed OpenCTI `HTTP 200` in 4.98 ms, Elasticsearch green, and swap down to 2.10 GB used (it was 18.3 GB on 1 Dec). Longer write-up of what I got wrong: [Audit: mistakes made and lessons learned](docs/audit-mistakes-and-lessons-learned.md).

## What is running

OpenCTI, with:

- Elasticsearch
- RabbitMQ
- Redis
- MinIO
- XTM One
- Connectors for MITRE ATT&CK and ThreatFox

The stack is up. The optional XTM One and connector containers can be stopped during batch capture work to free memory (see the [1 Dec log](docs/lab-log/2026-12-01-rotating-pcap-suricata-batch-and-docker-tuning.md)).

## Outage and fix (November 2026)

After the stack had been running for a long time:

- The Docker daemon became unresponsive
- OpenCTI was unhealthy
- Elasticsearch reported shard errors
- RabbitMQ health checks were timing out and connections were being reset

Root cause was resource exhaustion. Elasticsearch was using more than 4 GB of an ~8 GB Docker allocation.

What I did:

- Checked the engine and compose status (`docker info`, `docker compose ps`)
- Checked Elasticsearch cluster and shard health
- Trimmed non-essential connectors
- Restarted the services in order
- Verified the service with an HTTP 200

## Lessons learned

- A long-running OpenCTI stack on a laptop-sized Docker allocation can be starved by Elasticsearch heap and shards. Budget memory explicitly, and watch shard health, not only container "up" status.
- Health-check timeouts on RabbitMQ showed up as connection resets once the node was already under memory pressure. Fix the resource limit; don't just restart the one failing container.
- Trimming connectors you aren't using is a valid way to get a lab back to a stable baseline before you add more feeds.

## Troubleshooting

- [2026-11-26: MinIO reported unhealthy on `docker compose up`, caused by Elasticsearch starving the Docker VM](docs/troubleshooting/2026-11-26-minio-unhealthy-elasticsearch-memory.md)

## Lab log

- [2026-11-26: tcpdump baseline and Zeek install](docs/lab-log/2026-11-26-tcpdump-baseline-and-zeek-install.md)
- [2026-11-27: Zeek and Suricata in Docker](docs/lab-log/2026-11-27-zeek-suricata-docker.md)
- [2026-11-27: LAN asset discovery](docs/lab-log/2026-11-27-lan-asset-discovery.md)
- [2026-12-01: Rotating packet capture, Suricata batch run, and Docker tuning](docs/lab-log/2026-12-01-rotating-pcap-suricata-batch-and-docker-tuning.md)
- [2026-12-02: Alert triage, deduplication, and OpenCTI correlation](docs/lab-log/2026-12-02-triage-deduplication-and-opencti-correlation.md)
- [2026-12-03: Automated monitoring loop and retention preview](docs/lab-log/2026-12-03-automated-monitoring-loop-and-retention.md)
- [2026-12-07: Oops, I did something wrong again (full stack start and a trim)](docs/lab-log/2026-12-07-oops-full-stack-start-and-trim.md)
- [2026-12-08: One capture through the pipeline (stream alerts and two IPv6 quirks)](docs/lab-log/2026-12-08-stream-alerts-and-ipv6-quirks.md)
- [2026-12-08: IPv6 own-address fix and a protected-capture emergency-stop test](docs/lab-log/2026-12-08-protected-capture-and-emergency-stop-test.md)
- [2026-12-08: A shared lock for the SOC scripts](docs/lab-log/2026-12-08-shared-soc-lock.md)
- [2026-12-08: Interrupting the monitor mid-capture](docs/lab-log/2026-12-08-monitor-interrupt-test.md)
- [2026-12-08: Setting up the OpenCTI dashboard](docs/lab-log/2026-12-08-opencti-dashboard-setup.md)
- [2026-12-08: Previewing a monitoring report for OpenCTI](docs/lab-log/2026-12-08-publish-report-preview.md)
- [2026-12-08: Hooking report publishing into the monitor](docs/lab-log/2026-12-08-automated-opencti-publishing.md)
- [2026-12-14: Checking that Suricata read the whole capture](docs/lab-log/2026-12-14-packet-coverage-check.md)
- [2026-12-14: First clean monitor run, end to end](docs/lab-log/2026-12-14-first-clean-monitor-run.md)
- [2026-12-15: Daily reports and a catchup script](docs/lab-log/2026-12-15-daily-report-catchup.md)
- [2026-12-15: Matching against OpenCTI indicators, not just observables](docs/lab-log/2026-12-15-stix-indicator-matching.md)
- [2026-12-15: Testing positive indicator matches and adding STIX matching to the monitor](docs/lab-log/2026-12-15-stix-matching-in-monitor.md)
- [2026-12-15: First cycle with indicator matching](docs/lab-log/2026-12-15-first-cycle-with-indicator-matching.md)

## Audit

- [Audit: mistakes made and lessons learned](docs/audit-mistakes-and-lessons-learned.md): seven real mistakes from the lab build (Docker memory, a failed local Zeek build, a missing `docker run -i`, a false-positive ping sweep, untuned Suricata noise, a token-handling slip, and documentation drift), with the fix for each.

## Scripts

| Script | What it does |
| --- | --- |
| [`scripts/zeek-pcap.sh`](scripts/zeek-pcap.sh) | Analyse a local pcap with Zeek in Docker |
| [`scripts/suricata-pcap.sh`](scripts/suricata-pcap.sh) | Analyse a local pcap with Suricata in Docker (ET Open rules) |
| [`scripts/triage.sh`](scripts/triage.sh) | Filter raw Suricata alerts down to a triage set; severity 1 and 2 are never dropped |
| [`scripts/deduplicate.sh`](scripts/deduplicate.sh) | Group triaged alerts into unique `(src_ip, dest_ip, signature_id)` findings with `first_seen`, `last_seen` and `count` |
| [`scripts/correlate.sh`](scripts/correlate.sh) | Look up a list of external IPs as observables in a local OpenCTI instance over GraphQL; the token comes from the environment, never an argument |
| [`scripts/run-soc.sh`](scripts/run-soc.sh) | One-shot wrapper: triage → dedup → extract public IPs (global, non-multicast only) → `correlate.sh`. Needs `OPENCTI_TOKEN` in the environment |
| [`scripts/storage-check.sh`](scripts/storage-check.sh) | Enforce a 20 GiB capture cap and a 100 GiB free-disk floor; used before and after a run |
| [`scripts/capture.sh`](scripts/capture.sh) | Detect the default-route interface and run a bounded 5-minute `tcpdump` window (`-G 300 -W 1`), with a storage check before and after |
| [`scripts/analyse.sh`](scripts/analyse.sh) | Analyse the latest PCAP with Suricata 8.0.8 in Docker (`--runmode single`, `--cpus=2`); refuse if `tcpdump` is still running; write an idempotent `.analysis-complete` marker after a non-empty `eve.json` |
| [`scripts/monitor.sh`](scripts/monitor.sh) | One end-to-end cycle: storage check → capture → analyse → `run-soc.sh` (triage, dedup, correlation). Loads `OPENCTI_TOKEN` from the OpenCTI `.env` if unset; verifies a new PCAP and `.analysis-complete` before correlating |
| [`scripts/retention.sh`](scripts/retention.sh) | Read-only retention preview for PCAPs older than 24 hours. A cleanup candidate needs `.analysis-complete`, `.pipeline-complete`, and a clean `correlation.txt`, and is skipped if a `.preserve` marker or a copy in `evidence/` exists. Deletes nothing |
| [`scripts/health.sh`](scripts/health.sh) | Quick status check: default-route interface, OpenCTI HTTP status, Elasticsearch cluster health, lab directory sizes, free disk, Mac swap, and whether `tcpdump` is running. macOS-only (`route get`, `sysctl vm.swapusage`) |

The triage, deduplication and correlation scripts write files that contain network addresses. Those files stay on the host and are git-ignored.

## Roadmap

Pipeline:

```text
monitor.sh: storage-check.sh → capture.sh (tcpdump, 5 min) → analyse.sh (Suricata 8.0.8)
         → run-soc.sh (triage.sh → deduplicate.sh → external IPs → correlate.sh) → OpenCTI
retention.sh (read-only preview, not part of the live cycle)
```

Goal: find out whether anyone is attacking the home network.

Each log records the network interface used in that session (`en8` for the Ethernet sessions on 26–27 Nov, `en0` for the Wi-Fi sessions on 1 Dec and 3 Dec).

**Done (27 Nov 2026):** analysed the 26 Nov pcap with Zeek and Suricata in Docker, after a Homebrew Zeek install failed on the Intel Mac. About 20 unique external IPv4 destinations; the traffic was expected. Suricata raised two severity-3 alerts for excessive retransmissions on outbound TLS, triaged as benign. Notes: [Zeek and Suricata in Docker](docs/lab-log/2026-11-27-zeek-suricata-docker.md). Helper scripts: [`scripts/zeek-pcap.sh`](scripts/zeek-pcap.sh), [`scripts/suricata-pcap.sh`](scripts/suricata-pcap.sh).

**Done (1 Dec 2026):** captured 1.17M packets (~904 MB across 8 rotating 5-minute PCAPs, 0 kernel drops) and ran Suricata 8.0.8 in batch mode. Zero severity 1 or 2 alerts; 2,051 severity-3 alerts, mostly STUN and unknown-ethertype noise, plus expected NinjaOne RMM traffic. Diagnosed a Docker stall caused by host swap pressure and trimmed five non-essential containers, returning OpenCTI to 5 ms responses and Elasticsearch to green. Notes: [Rotating packet capture, Suricata batch run, and Docker tuning](docs/lab-log/2026-12-01-rotating-pcap-suricata-batch-and-docker-tuning.md).

**Done (2 Dec 2026):** quantified the noise (2,022 of 2,051 alerts, 98.6%, were routine), built `triage.sh` (2,051 → 29) and `deduplicate.sh` (29 → 24 unique findings), verified the NinjaOne RMM agent and the AirPlay Receiver (`ControlCenter`, TCP port 7000) on the host, extracted 16 unique external IPs, and ran the first live GraphQL correlation against OpenCTI `v7.260921.0` with `correlate.sh` (0 of 16 matches). Later that day I wrapped triage, dedup, public IP extraction and correlate into [`scripts/run-soc.sh`](scripts/run-soc.sh) (one run, about 19 s, same 2,051 → 29 → 24 → 16 → 0 of 16 result), and ran a first [`scripts/health.sh`](scripts/health.sh) check at 12:48 CET (OpenCTI `HTTP 200` in about 5.8 ms, Elasticsearch green, swap 6,117 MB used of 7,168 MB). Notes: [Alert triage, deduplication, and OpenCTI correlation](docs/lab-log/2026-12-02-triage-deduplication-and-opencti-correlation.md). Review of my own mistakes: [Audit](docs/audit-mistakes-and-lessons-learned.md).

**Done (3 Dec 2026):** automated the rotating capture, analysis and correlation cycle, and added a read-only retention preview. `storage-check.sh`, `capture.sh`, `analyse.sh` and `monitor.sh` completed three verified 5-minute runs (16,857, 10,816 and 51,735 packets, 0 kernel drops; 12 → 3, 11 → 2 and 15 → 6 alerts after triage; OpenCTI 0 of 2, 0 of 2 and 0 of 4). In the afternoon I tightened `retention.sh` so a cleanup candidate also needs `.pipeline-complete`, and is skipped if a `.preserve` marker or a copy in `evidence/` exists. Both previews (14:59 and 15:01 CET) still preserved all eight 1 Dec PCAPs (0 cleanup candidates, 0 files deleted). A [`scripts/health.sh`](scripts/health.sh) check at 15:10 CET showed OpenCTI `HTTP 200` in 4.98 ms, Elasticsearch green (17 active shards), 472 GiB free, and swap at 2.10 GB used (down from 18.3 GB on 1 Dec). Notes: [Automated monitoring loop and retention preview](docs/lab-log/2026-12-03-automated-monitoring-loop-and-retention.md). Helper scripts: [`scripts/storage-check.sh`](scripts/storage-check.sh), [`scripts/capture.sh`](scripts/capture.sh), [`scripts/analyse.sh`](scripts/analyse.sh), [`scripts/monitor.sh`](scripts/monitor.sh), [`scripts/retention.sh`](scripts/retention.sh), [`scripts/run-soc.sh`](scripts/run-soc.sh), [`scripts/health.sh`](scripts/health.sh).

**In progress (27 Nov 2026):** LAN asset inventory: 5 of 7 devices identified (71.4%). Two hosts with locally administered (private Wi-Fi) MACs are still unknown. Next: the ISP router's connected-devices page, then register the confirmed assets in OpenCTI. Notes: [LAN asset discovery](docs/lab-log/2026-11-27-lan-asset-discovery.md).

**In progress:** alert baselining. The NinjaOne RMM traffic is confirmed expected and is a candidate for a documented suppression rule; the Go HTTP client alerts are not yet matched to a local process.

**Superseded:** the longer live capture started on 27 Nov (`en8`, kept local, not in this repo) has no results recorded here. The structured rotating capture of 1 Dec replaced it as the working method.

**Not done yet:** write the suppression rules; enable any actual PCAP deletion or archival (retention is still a read-only preview, and the 1 Dec batch lives in `logs/batch-01/` rather than per-file folders); register the confirmed LAN assets as IPv4 observables in the Home SOC Monitoring grouping; and feed curated alerts and observables into OpenCTI (so far the pipeline only reads from it).

## What this repo will not contain

- `.env` files, passwords, tokens, API keys
- Internal IP addresses or hostnames
- Live telemetry, packet captures, or personal traffic
- Suricata output (`eve.json`, `fast.log`) or the local `triage.json`, `deduplicated.json`, `external-ips.txt` and `correlation.txt` files, which contain network addresses
- Copy-pasted vendor licence keys

If example Compose files are added later, they should use placeholders only.

## Skills this lab exercises

OpenCTI, Docker Compose, Elasticsearch operations, threat-intel connectors (MITRE ATT&CK, ThreatFox), packet capture with tcpdump (including rotating and bounded captures), Zeek, Suricata with ET Open rules, alert triage and deduplication with `jq` and shell, noise reduction and baselining, host-side verification of alerts, correlating network indicators against OpenCTI through its GraphQL API, automated monitoring with storage guardrails and idempotent analysis markers, read-only retention policy design, secrets handling, LAN asset discovery (nmap, ARP, mDNS), and troubleshooting.

Troubleshooting evidence: [incident write-up on diagnosing a MinIO healthcheck failure under I/O and memory pressure](docs/troubleshooting/2026-11-26-minio-unhealthy-elasticsearch-memory.md) (health logs, `docker stats`, ruling out disk space, root cause and fix).

Lab log: [tcpdump baseline and Zeek install](docs/lab-log/2026-11-26-tcpdump-baseline-and-zeek-install.md) (SYN vs SYN-ACK filter lesson, local pcap, Intel Homebrew caveat); [Zeek and Suricata in Docker](docs/lab-log/2026-11-27-zeek-suricata-docker.md) (pcap analysis, ET Open rules, alert triage, NDJSON gotcha); [LAN asset discovery](docs/lab-log/2026-11-27-lan-asset-discovery.md) (false-positive ping sweep, mDNS inventory, 5 of 7 assets identified); [Rotating packet capture, Suricata batch run, and Docker tuning](docs/lab-log/2026-12-01-rotating-pcap-suricata-batch-and-docker-tuning.md) (1.17M packets, 0 high/medium alerts, swap/Docker recovery); [Alert triage, deduplication, and OpenCTI correlation](docs/lab-log/2026-12-02-triage-deduplication-and-opencti-correlation.md) (98.6% alert noise, 2,051 → 29 → 24, host verification, 0 of 16 IPs matched in OpenCTI); [Automated monitoring loop and retention preview](docs/lab-log/2026-12-03-automated-monitoring-loop-and-retention.md) (three verified 5-minute cycles, 0 kernel drops, 0 OpenCTI matches, read-only retention preview with 0 files deleted, afternoon health check).

Engineering audit: [mistakes made and lessons learned](docs/audit-mistakes-and-lessons-learned.md) (memory budgeting, tool output you should not trust, untuned detection, token hygiene, documentation drift).

## License

MIT License. See [LICENSE](LICENSE).

Built by [Gouresh Kamble](https://github.com/gkambl).
