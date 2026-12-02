# Audit: mistakes made and lessons learned

**Scope:** the Home SOC lab build from 26 Nov to 2 Dec 2026 · **Written:** 2026-12-02 · **Format:** what I got wrong, what it cost, how I fixed it, and what I do differently now

This is a candid review of my own work on this lab. The lab is a personal learning environment, so none of these mistakes touched anyone else's systems, but several of them are the same mistakes that cause real incidents at work: unbudgeted resources, trusting a tool's output without cross-checking it, running detection without a baseline, and careless handling of secrets. Each item links to the detailed log where the evidence is.

No IP addresses, MAC addresses, hostnames, usernames or token values appear here.

## Summary

| # | Mistake | When | Cost | Status |
| ---: | --- | --- | --- | --- |
| 1 | Docker memory was never budgeted | 26 Nov, 1 Dec | Two outages | Mitigated, ongoing monitoring |
| 2 | Tried to build Zeek locally with Homebrew on an Intel Mac | 26–27 Nov | Hours of build time, no working Zeek | Fixed by containerising |
| 3 | Forgot `docker run -i` when piping a log into a container | 27 Nov | Empty output, time spent debugging | Fixed, documented |
| 4 | Took a false-positive `nmap` ping sweep at face value | 27 Nov | A misleading first result (256 of 256 hosts "up") | Fixed by cross-checking |
| 5 | Ran Suricata ET Open untuned with no host baseline | 1–2 Dec | 98.6% of alerts were noise | Triage built, suppression still to do |
| 6 | Pasted a secret into a shell prompt string | 2 Dec | A token exposed in a terminal and chat | Process fixed, rotation required |
| 7 | Repo documentation drifted behind the work | 2 Dec | Public text contradicted the lab | Fixed in this audit |

## 1. Unbudgeted Docker memory (26 Nov and 1 Dec)

**What happened.** I ran the full OpenCTI stack (Elasticsearch, RabbitMQ, Redis, MinIO, XTM One and two connectors) inside a laptop Docker VM without setting a memory budget for any of it.

- **26 Nov:** Elasticsearch grew past 4 GB of an ~8 GB Docker allocation. That starved the rest of the VM: MinIO reported unhealthy, RabbitMQ health checks timed out, the Docker daemon became unresponsive, and Elasticsearch reported shard errors. See the [incident write-up](troubleshooting/2026-11-26-minio-unhealthy-elasticsearch-memory.md).
- **1 Dec:** right after the Suricata batch run, `docker compose ps` and the OpenCTI web port hung and the daemon socket was unreachable. This time the cause was partly outside Docker. Host swap was at **18.3 GB of 19.5 GB** despite 64 GB of RAM, because Apple Notes was holding about **14.6 GB** of resident memory at 100% CPU next to the ~15.1 GB Docker Desktop VM. See the [1 Dec log](lab-log/2026-12-01-rotating-pcap-suricata-batch-and-docker-tuning.md).

**Mistake.** Looking only at containers being "up", and assuming a stalled stack meant a container problem. On 26 Nov I treated memory as an afterthought; on 1 Dec I did not check host swap until Docker had already stopped responding.

**Fix.** Restarted Docker Desktop and stopped five optional containers (XTM One, its worker, XTM Composer, and the MITRE and ThreatFox connectors) during offline PCAP work. Swap fell from 18.3 GB to 9.3 GB, OpenCTI answered `HTTP 200` in about 5 ms, and Elasticsearch returned to `green` with 17 of 17 primary shards active.

**Do differently.** Budget memory for Elasticsearch explicitly, watch host swap and non-Docker processes alongside `docker stats`, and keep optional connectors stopped during batch ingestion runs.

## 2. Local Homebrew Zeek build on an Intel Mac (26–27 Nov)

**What happened.** I started `brew install zeek` on the Intel MacBook Pro and left it running overnight. On this platform Homebrew builds the formulae from source. `openssl@4` alone took **17 hours 53 minutes**; `python@3.15` then built but failed to link because Python 3.13 framework symlinks already existed in `/usr/local/bin`; `sphinx-doc` failed with `No module named pip.__main__`. At the end there was no Zeek on the `PATH`.

**Mistake.** Committing to a long source build on a platform where the package manager clearly was not going to give me a binary, instead of checking for a container image first.

**Fix.** Ran both tools in Docker instead: the official Zeek image and `jasonish/suricata` (Suricata 8.0.8). Runs are now reproducible and nothing needs to be installed on the host. The commands are in [`scripts/zeek-pcap.sh`](../scripts/zeek-pcap.sh) and [`scripts/suricata-pcap.sh`](../scripts/suricata-pcap.sh). See the [27 Nov log](lab-log/2026-11-27-zeek-suricata-docker.md).

**Do differently.** Time-box local builds, and for lab tooling default to a container image first.

## 3. The `docker run -i` bug (27 Nov)

**What happened.** Piping `conn.log` into `zeek-cut` through `docker run` printed nothing, with no error.

**Cause.** Without `-i`, Docker does not attach the container's stdin, so the redirected file never reaches the process.

**Fix.** Add `-i` (`docker run --rm -i … zeek-cut … < conn.log`), or cut the columns on the host with `awk`. Both variants are documented in the [27 Nov log](lab-log/2026-11-27-zeek-suricata-docker.md) and in the comments of [`scripts/zeek-pcap.sh`](../scripts/zeek-pcap.sh).

**Do differently.** Any containerised command that reads stdin needs `-i`. When a pipeline prints nothing without an error, check stdin handling before blaming the data.

## 4. Trusting a false-positive `nmap` ping sweep (27 Nov)

**What happened.** An `nmap` ping sweep of the home `/24` reported **256 of 256 hosts up in 130.59 seconds**, including the broadcast address. That is not a usable asset list.

**Cause.** On a home network that result is not credible. The likely cause is the ISP router, or an unprivileged scan method, answering for addresses that are not present. `arp -a` showed only five to seven real neighbours.

**Fix.** Cross-check any sweep against the ARP table, use an ARP ping scan with root (`sudo nmap -sn -PR`), and validate identities with mDNS (`dns-sd`). That produced a defensible inventory: 7 devices, 5 identified (71.4%). One host that never answered ping was still in the ARP cache, so "no ICMP reply" is not proof a host is absent. See [LAN asset discovery](lab-log/2026-11-27-lan-asset-discovery.md).

**Do differently.** Never treat one tool's "hosts up" as an inventory without a second, independent source.

## 5. Running Suricata ET Open untuned, with no host baseline (1–2 Dec)

**What happened.** I replayed 37 minutes of live capture through Suricata with the ET Open ruleset and no tuning. It raised **2,051 alerts**, of which **2,022 (98.6%)** were routine noise: 800 `Ethertype unknown`, 1,215 STUN Binding Request/Response alerts, and 7 excessive-retransmission alerts. The remaining 29 included traffic from software I run on purpose: the NinjaOne RMM agent and local AirPlay traffic on TCP port 7000.

**Mistake.** I had no baseline of what normal looked like on this host before turning detection on, so every alert looked equally interesting and the signal was hard to find. I also had no process for checking an alert against the machine before deciding what it meant.

**Fix.**

- Built [`scripts/triage.sh`](../scripts/triage.sh) (2,051 → 29) and [`scripts/deduplicate.sh`](../scripts/deduplicate.sh) (29 → 24 unique findings). Severity 1 and 2 alerts are never filtered out.
- Verified findings against the host before suppressing anything: `ninjarmm-macagent` is running locally, and port 7000 is the macOS `ControlCenter` process (AirPlay Receiver).
- Planned explicit threshold/suppression rules for the confirmed-benign traffic instead of silencing signatures wholesale.

**Still open.** The suppression rules are not written yet, and 8 Go HTTP client alerts are not yet matched to a local process. See the [2 Dec log](lab-log/2026-12-02-triage-deduplication-and-opencti-correlation.md).

**Do differently.** Baseline the host first, verify before suppressing, and build triage on top of the ruleset before reading raw output.

## 6. Shell token-hygiene slip (2 Dec)

**What happened.** While setting up the OpenCTI API check, an API token ended up inside the prompt string of an interactive `read -s` command. `read -s` hides what you type at the prompt, but a prompt string is just text on the command line, so the value was visible in the terminal and was captured wherever that terminal output was shared.

**Impact.** A credential for a local, non-public lab instance was exposed in a terminal session and in the transcript of a working conversation. The value is deliberately **not** recorded in this repository or in this document, and `gitleaks` was run on the repo to confirm nothing was committed.

**Fix.**

- Load the token from the `.env` file into a shell variable without typing or pasting it: `export OPENCTI_TOKEN="$(grep '^OPENCTI_ADMIN_TOKEN=' .env | cut -d= -f2-)"`.
- [`scripts/correlate.sh`](../scripts/correlate.sh) refuses to run unless `OPENCTI_TOKEN` is already in the environment, and never accepts a token as an argument.
- Treat any token that has appeared in a terminal, chat or log as exposed, and **rotate it**.

**Do differently.** Never type a secret onto a command line, including inside prompt text. Load secrets from a file or a secret store, keep `.env` git-ignored (it is), and rotate immediately if one leaks.

## 7. Repo hygiene and documentation drift (2 Dec audit)

**What happened.** The lab moved faster than the write-ups. A review of the three repos that mention it (this one, the profile README and the resume site) found the public text contradicting the lab.

**Findings and fixes made in this audit:**

- **`README.md` described itself as "a draft for a planned public repo".** The repo is public and has a lab log. Line removed and the intro rewritten.
- **The roadmap said capture and Suricata work was "in progress" or "not done".** The 27 Nov Zeek/Suricata analysis and the 1 Dec rotating capture were finished, and the 2 Dec triage and correlation work was missing entirely. Roadmap rewritten to separate done, in progress and not done.
- **A stale "in progress" item** pointed at a 27 Nov live capture on `en8` whose results were never recorded. It was replaced with an accurate statement.
- **Interface names looked inconsistent** (`en8` in the 26–27 Nov logs, `en0` in the 1 Dec log). They are not a typo: the 26–27 Nov sessions record the Ethernet interface and the 1 Dec session records the Wi-Fi interface. The README now says each log records the interface used in that session.
- **The three pipeline scripts were not in the repo.** `triage.sh`, `deduplicate.sh` and `correlate.sh` were added to `scripts/`, with no hardcoded addresses, tokens or user paths.
- **`.gitignore` did not cover the new local outputs** (`triage.json`, `deduplicated.json`, `external-ips.txt`, `correlation.txt`), which contain network addresses. Added.
- **The profile README and the resume site still said** the traffic-capture pipeline was "not done". Both were updated to describe the working pipeline.
- **`gitleaks` found no leaks** in any of the three repos before or after the changes, and a pattern scan found no IP addresses, MAC addresses, usernames or hostnames in the new or changed files.

**Do differently.** Update the README and roadmap in the same commit as the lab log, and run a secret and address scan before every push.

## What I would do next

1. Write and document the Suricata suppression rules for confirmed-benign traffic, starting with the NinjaOne RMM agent.
2. Match the remaining Go HTTP client alerts to a local process.
3. Set explicit Docker memory limits for Elasticsearch and add a swap check to the batch-run routine.
4. Rotate the exposed token, and move API access to a scoped, non-admin token.
5. Register the confirmed LAN assets in OpenCTI and feed curated findings in, then re-run the correlation.

Back to the [lab README](../README.md).
