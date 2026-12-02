# Alert triage, deduplication, and OpenCTI correlation

**Date:** 2026-12-02 (Europe/Amsterdam), following the [1 Dec batch run](2026-12-01-rotating-pcap-suricata-batch-and-docker-tuning.md) · **Host:** MacBook Pro, local OpenCTI `v7.260921.0` · **Status:** 2,051 raw alerts reduced to 29 triage alerts and 24 unique findings; 16 external IPs checked against OpenCTI with 0 matches; alert ingestion into OpenCTI not started

## Goal

Turn the raw `eve.json` from the 1 Dec batch run into something a person can actually review, verify the remaining findings against what is running on the host, and run a first live check of the external addresses against the local OpenCTI instance.

No IP addresses (IPv4 or IPv6), MAC addresses, hostnames, usernames or tokens from this session are recorded here or committed to the repo. The scripts write their output files locally; those files contain addresses and are git-ignored.

## How noisy raw Suricata ET Open was

The 1 Dec batch run covered about 37 minutes of traffic on one laptop. Suricata with the ET Open ruleset raised **2,051 alerts** in that time. **2,022 of them (98.6%)** were routine noise that needed no action:

| Alerts | Signature | Share of all alerts |
| ---: | --- | ---: |
| 800 | `SURICATA Ethertype unknown` | 39.0% |
| 524 | `ET INFO Session Traversal Utilities for NAT (STUN Binding Response)` | 25.5% |
| 468 | `ET INFO Session Traversal Utilities for NAT (STUN Binding Request)` | 22.8% |
| 223 | `ET INFO Session Traversal Utilities for NAT (STUN Binding Request On Non-Standard High Port)` | 10.9% |
| 7 | `SURICATA STREAM excessive retransmissions` | 0.3% |
| **2,022** | **Noise total** (the three STUN signatures add up to 1,215) | **98.6%** |

That leaves **29 alerts (1.4%)**. Nothing in the run was severity 1 or 2; every alert was severity 3. The lesson is not that ET Open is bad. An untuned ruleset on a busy home network with video calls, smart-home chatter and Wi-Fi retransmissions will bury the few alerts that matter unless you build a triage step on top of it.

## `scripts/triage.sh`: 2,051 → 29

[`scripts/triage.sh`](../../scripts/triage.sh) reads `eve.json`, keeps only `alert` events, and drops the three known-noise patterns (`STUN Binding`, `Ethertype unknown`, `excessive retransmissions`). The result goes to a local `triage.json`.

The committed script adds one safety rule on top of the ad hoc `jq` filter I used in the terminal: **any alert with severity 1 or 2 is always kept**, even if its signature matches the noise pattern. A noise filter must never be able to hide a high-severity hit. On this batch it makes no difference to the count, because there were no severity 1 or 2 alerts.

Result: **2,051 raw alerts → 29 triage alerts.**

## `scripts/deduplicate.sh`: 29 → 24

Many of the 29 alerts were the same flow seen more than once. [`scripts/deduplicate.sh`](../../scripts/deduplicate.sh) groups `triage.json` by `(src_ip, dest_ip, signature_id)` and writes one finding per group with:

- `first_seen` and `last_seen`
- `count` (how many alerts were collapsed into the finding)
- `severity` and `signature`

Result: **29 triage alerts → 24 unique findings.**

| Signature | Alerts | Findings |
| --- | ---: | ---: |
| `ET INFO Observed Ninja/NinjaOne RMM Domain (ninjarmm.com) in TLS SNI` | 10 | 8 |
| `SURICATA TLS invalid record type` | 8 | 6 |
| `ET USER_AGENTS Go HTTP Client User-Agent` and `ET INFO Go-http-client User-Agent Observed Outbound` | 8 | 8 |
| `SURICATA Applayer Detect protocol only one direction` | 2 | 1 |
| `SURICATA STREAM Packet with invalid timestamp` | 1 | 1 |
| **Total** | **29** | **24** |

## Host verification

Before suppressing or dismissing anything, I checked what was actually running on the Mac:

- **NinjaOne RMM:** the `ninjarmm-macagent` process is running locally. That explains the TLS SNI hits for the NinjaOne domain, so they are expected management traffic from software I know is installed, not an unknown beacon. They stay as a candidate for a documented suppression rule rather than being ignored.
- **TCP port 7000 (`SURICATA Applayer Detect protocol only one direction`):** the listener on port 7000 is the macOS **`ControlCenter`** process, which is the AirPlay Receiver. The other end was a device on the local network with a private (locally administered) Wi-Fi MAC. This is local AirPlay traffic with a one-sided view of the flow, not an external connection.
- **Go HTTP client user agent (8 alerts):** not yet matched to a local process. This one is still open.

## External observable extraction

From the triage output I extracted the **public** destination and source addresses into a local `external-ips.txt`: **16 unique public IPs**. Private LAN addresses were excluded. The list stays on the host, is git-ignored, and none of the addresses were printed into these notes.

## Live OpenCTI correlation

OpenCTI was reachable on `localhost:8080` (HTTP 200). A plain `GET` on `/graphql` returns **405**, which is expected because the endpoint only accepts `POST`. An authenticated `POST` of `{ about { version } }` returned **`7.260921.0`**.

The token was loaded from the OpenCTI `.env` file into a shell variable (see the [audit write-up](../audit-mistakes-and-lessons-learned.md) for the slip that happened on the way). A first manual `stixCyberObservables` search returned no edges for one address, and I then wrapped the query in [`scripts/correlate.sh`](../../scripts/correlate.sh). For each address in `external-ips.txt` it runs the GraphQL search and counts only observables whose `observable_value` matches the address **exactly**, so partial text matches cannot cause false hits. It reports `[MATCH]`, `[NO MATCH]` or `[ERROR]` per address, with a one-second pause between queries.

Result: **0 of 16 external IPs matched an existing observable.** No errors.

How to read a zero:

- It means none of the 16 addresses currently exist as observables in this OpenCTI instance. It is **not** evidence that the addresses are safe.
- OpenCTI only knows what has been fed into it. The ThreatFox and MITRE connectors were among the optional containers trimmed during the [1 Dec Docker tuning](2026-12-01-rotating-pcap-suricata-batch-and-docker-tuning.md), and the lab's own LAN assets have not been registered yet.
- This step proves the pipeline works end to end (capture → Suricata → triage → unique findings → external IPs → OpenCTI API). It does not yet put alerts or observables *into* OpenCTI.

## Pipeline as it stands

```text
tcpdump (rotating) → Suricata 8.0.8 → triage.sh → deduplicate.sh → external IPs → correlate.sh → OpenCTI
```

## Next steps

1. Write the Suricata threshold/suppression rules for the confirmed NinjaOne RMM traffic, and document the baseline.
2. Match the Go HTTP client alerts to a local process.
3. Write a script that extracts `external-ips.txt` from the triage output, so that step is reproducible.
4. Register the confirmed LAN assets in OpenCTI, then feed curated observables from the findings into it, and re-run `correlate.sh`.
5. Automate rotating-capture processing (`captures/` → `processed/`).

Back to the [lab README](../../README.md). See also the [audit of mistakes and lessons learned](../audit-mistakes-and-lessons-learned.md).
