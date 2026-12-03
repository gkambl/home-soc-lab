# Automated monitoring loop and retention preview

**Date:** 2026-12-03, about 10:04–14:59 (Europe/Amsterdam) · **Host:** MacBook Pro, Wi-Fi interface `en0` · **Status:** end-to-end automated monitoring loop verified (2 runs, 0 kernel drops, 0 OpenCTI matches); read-only retention preview tested (0 files deleted)

## Goal

Turn the 1–2 Dec capture, Suricata, triage, deduplication and OpenCTI correlation steps into a single guarded monitoring cycle, with storage limits, an idempotent analysis marker, and a dry-run retention check that cannot delete anything.

No IP addresses (IPv4 or IPv6), MAC addresses, hostnames, usernames or tokens from this session are recorded here or committed to the repo. Packet captures and Suricata output stay on the host and are git-ignored.

## Docker recovery after a session restore

After a session restore, the OpenCTI stack was down because the Docker daemon was not running: `docker compose up -d` failed to connect to `docker.sock`.

I started Docker Desktop and brought the compose project up again. All **24** containers came up cleanly (`Healthy` / `Running`). The rest of the day's capture and correlation work ran against that recovered stack.

## Five new scripts

The scripts live under `scripts/` in this repo and, on the host, under `$HOME/home-soc/scripts`. They use `$HOME`, not a hardcoded username. None of them take a token as an argument.

### 1. `scripts/storage-check.sh`

Enforces a **20 GiB** cap on `$HOME/home-soc/captures` and a **100 GiB** free-disk floor on the volume that holds the lab workspace. It prints `du -sh` and `df -h`, then exits 1 with a warning if either limit is breached.

Verified during the 3 Dec runs: captures were about **905–920 MB**, with about **470 GiB** free on a **932 GiB** volume, so both checks passed.

### 2. `scripts/capture.sh`

Calls `storage-check.sh` before and after a bounded 5-minute `tcpdump` window:

```bash
sudo tcpdump \
    -i "$INTERFACE" \
    -n \
    -s 0 \
    -G 300 \
    -W 1 \
    -w "$HOME/home-soc/captures/capture-%Y%m%d-%H%M%S.pcap"
```

The interface is detected at run time from the default route (`route get default`), not hard-coded. On this host it was Wi-Fi `en0`. `-W 1` stops the capture after a single 5-minute file, so a run cannot keep rotating indefinitely.

### 3. `scripts/analyse.sh`

Refuses to start if `pgrep -x tcpdump` shows a capture still running. After another storage check it takes the latest `capture-*.pcap`, and runs Suricata 8.0.8 in Docker in `--runmode single`, capped to `--cpus=2`, with the PCAP and the ET Open rules mounted read-only.

Output goes to `$HOME/home-soc/logs/<capture-name>/`. The script is idempotent: if `.analysis-complete` is already present it exits 0 and does not re-run. If the output directory exists *without* that marker, it exits 1 so an incomplete run cannot be overwritten silently. The marker is written only after `eve.json` is present and non-empty (`test -s`).

### 4. `scripts/monitor.sh`

Orchestrates one full cycle:

```text
storage-check.sh → capture.sh → analyse.sh → run-soc.sh
```

If `OPENCTI_TOKEN` is unset, it is loaded from `$HOME/opencti/docker/.env` (`OPENCTI_ADMIN_TOKEN`). The token is not printed. Before analysis, the script records the latest PCAP and then checks that `capture.sh` wrote a *new* file. Before correlation, it checks that `.analysis-complete` exists.

`run-soc.sh` is the local wrapper that chains `triage.sh`, `deduplicate.sh`, extraction of public IPs, and `correlate.sh`. It ran successfully on the Mac in both verified cycles. It is **not in this repo yet**; see the note below.

### 5. `scripts/retention.sh`

A **read-only** dry-run preview. It scans `capture-*.pcap` files older than 24 hours (`-mmin +1440`) and never deletes anything (`Files deleted: 0`).

A capture is flagged `[CLEANUP CANDIDATE]` only when **both** `$HOME/home-soc/logs/<name>/.analysis-complete` and `$HOME/home-soc/logs/<name>/correlation.txt` exist, and `correlation.txt` contains no lines matching `^\[ERROR\]`. Otherwise it is preserved as `[PRESERVE - UNVERIFIED]` or `[PRESERVE - CORRELATION ERROR]`.

## Verified runs (3 Dec 2026)

### Manual chained run (about 12:02–12:26 CET)

`capture.sh` and `analyse.sh` were run in sequence, then the local `run-soc.sh` pipeline.

- **Capture:** 16,857 packets, **0 kernel drops**, 8,569,331 bytes (~8.57 MB), interface `en0`
- **Suricata 8.0.8** (`--runmode single`, `--cpus=2`): **12** alerts
- **Triage:** **3** alerts kept (the other 9 were STUN Binding request/response noise, 3 of each STUN signature)
- **Triage breakdown:** 1 NinjaOne RMM TLS SNI, 1 `ET USER_AGENTS Go HTTP Client User-Agent`, 1 `ET INFO Go-http-client User-Agent Observed Outbound`
- **Deduplication:** **3** grouped findings
- **External IPs:** **2** unique public addresses (kept on the host, not recorded here)
- **OpenCTI correlation:** **0 of 2** matches, no errors (completed 12:26 CET)

The NinjaOne SNI hit is the same expected management traffic documented on [2 Dec](2026-12-02-triage-deduplication-and-opencti-correlation.md). The two Go HTTP client alerts are the same unmatched family from that batch; they are still open.

### Automated `monitor.sh` cycle (about 12:27–12:32 CET, ~5 minutes 25 seconds)

One invocation of `monitor.sh` ran the full cycle unattended.

- **Capture:** 10,816 packets, **0 kernel drops**, 5,383,995 bytes (~5.38 MB), interface `en0`
- **Suricata 8.0.8:** **11** alerts
- **Triage:** **2** alerts kept (the other 9 were the same three STUN signatures, 3 each)
- **Triage breakdown:** 1 NinjaOne RMM TLS SNI, 1 `SURICATA STREAM Packet with invalid timestamp`
- **Deduplication:** **2** grouped findings
- **External IPs:** **2** unique public addresses (kept on the host, not recorded here)
- **OpenCTI correlation:** **0 of 2** matches, no errors (completed 12:32 CET)

A zero still means the same thing as on 2 Dec: these addresses are not currently observables in the local OpenCTI instance. It is not evidence that they are safe, and nothing was ingested into OpenCTI in this session.

A capture inventory after the second run showed the expected split: the two 3 Dec files were `[ANALYSED]` (each had a per-file `.analysis-complete` marker), and the eight 1 Dec rotating PCAPs were `[UNVERIFIED]` at the per-file log-folder level because they were originally processed together in `logs/batch-01/`.

## Retention dry-run (14:59 CET)

`retention.sh` was run in read-only mode. All eight 1 Dec PCAPs were older than 24 hours and were marked `[PRESERVE - UNVERIFIED]`. **Cleanup candidates: 0. Files deleted: 0.**

That is the safety check working as designed: the 1 Dec set was analysed as a batch, so the per-file `.analysis-complete` and `correlation.txt` files this preview looks for do not exist. The two 3 Dec captures were still under 24 hours old, so they were outside the scan window.

## Note on `run-soc.sh`

`monitor.sh` calls `run-soc.sh` for the triage → deduplication → external IP list → `correlate.sh` steps. That wrapper exists on the Mac and was used in both verified runs, but it is not committed here yet. I can add a redacted copy in a follow-up if wanted.

## Next steps

1. Write the Suricata threshold/suppression rules for the confirmed NinjaOne RMM traffic, and match the Go HTTP client alerts to a local process (they appeared again in the first 3 Dec run).
2. Decide whether to add `run-soc.sh` to this repo.
3. Keep retention in preview mode until the 1 Dec batch is either backfilled into per-file log folders or the preview is taught about `logs/batch-01/`. Do not enable deletion until that is explicit.
4. Register the confirmed LAN assets in OpenCTI, and feed curated observables *into* it, then re-run correlation.

Back to the [lab README](../../README.md). See also the [2 Dec triage and correlation log](2026-12-02-triage-deduplication-and-opencti-correlation.md).
