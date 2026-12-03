# Automated monitoring loop and retention preview

3 Dec 2026, roughly 10:04–15:10 CET (Europe/Amsterdam). MacBook Pro, Wi-Fi `en0`.

I wanted one script that runs the whole loop I'd been doing by hand on 1–2 Dec: capture, Suricata, triage, dedup, OpenCTI check. Also a storage cap so captures can't fill the disk, and a retention preview that stays read-only until I trust it.

No IPs (IPv4 or IPv6), MACs, hostnames, usernames or tokens from this session are in these notes or in the repo. Packet captures and Suricata output stay on the host and are git-ignored.

## Docker was down after a session restore

The OpenCTI stack was down because the Docker daemon wasn't running. `docker compose up -d` couldn't connect to `docker.sock`.

I started Docker Desktop and brought the compose project back up. All 24 containers came up cleanly (`Healthy` / `Running`). The rest of the day's capture and correlation work ran against that recovered stack.

## Scripts

They live under `scripts/` in this repo and, on the host, under `$HOME/home-soc/scripts`. They use `$HOME`, not a hardcoded username. None of them take a token as an argument.

### `scripts/storage-check.sh`

Caps `$HOME/home-soc/captures` at 20 GiB and requires at least 100 GiB free on the volume that holds the lab workspace. Prints `du -sh` and `df -h`, then exits 1 if either limit is breached.

During the earlier 3 Dec runs, captures were about 905–920 MB, with about 470 GiB free on a 932 GiB volume. Both checks passed. After the afternoon capture, storage was 957M, still well under the cap.

### `scripts/capture.sh`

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

The interface comes from the default route (`route get default`) at run time, not a hard-coded name. On this host it was Wi-Fi `en0`. `-W 1` stops the capture after a single 5-minute file, so a run can't keep rotating forever.

### `scripts/analyse.sh`

Won't start if `pgrep -x tcpdump` shows a capture still running. After another storage check it takes the latest `capture-*.pcap` and runs Suricata 8.0.8 in Docker in `--runmode single`, capped to `--cpus=2`, with the PCAP and the ET Open rules mounted read-only.

Output goes to `$HOME/home-soc/logs/<capture-name>/`. If `.analysis-complete` is already there it exits 0 and doesn't re-run. If the output directory exists without that marker, it exits 1 so an incomplete run can't be overwritten silently. The marker is written only after `eve.json` is present and non-empty (`test -s`).

### `scripts/monitor.sh`

One full cycle:

```text
storage-check.sh → capture.sh → analyse.sh → run-soc.sh
```

If `OPENCTI_TOKEN` is unset, it is loaded from `$HOME/opencti/docker/.env` (`OPENCTI_ADMIN_TOKEN`). The token is not printed. Before analysis, the script records the latest PCAP and then checks that `capture.sh` wrote a new file. Before correlation, it checks that `.analysis-complete` exists.

`run-soc.sh` is the local wrapper that chains `triage.sh`, `deduplicate.sh`, extraction of public IPs, and `correlate.sh`. It ran successfully on the Mac in all three verified cycles. It is not in this repo yet.

### `scripts/retention.sh`

Read-only dry-run. It scans `capture-*.pcap` files older than 24 hours (`-mmin +1440`) and never deletes anything (`Files deleted: 0`).

A capture is flagged `[CLEANUP CANDIDATE]` only when all of these hold: `$HOME/home-soc/logs/<name>/.analysis-complete` and `.pipeline-complete` both exist, `correlation.txt` exists and has no lines matching `^\[ERROR\]`, and there is no `.preserve` marker and no copy under `evidence/` (`$HOME/home-soc/evidence/<name>.pcap` or `evidence/<name>`). Otherwise it is kept as `[PRESERVE - UNVERIFIED]` or `[PRESERVE - CORRELATION ERROR]`.

The `.pipeline-complete`, `.preserve` and `evidence/` checks were added in the afternoon, after the 14:59 preview, and re-checked at 15:01 CET.

## Morning runs

### Manual chain, about 12:02–12:26 CET

Ran `capture.sh` and `analyse.sh` in sequence, then the local `run-soc.sh` pipeline.

Capture: 16,857 packets, 0 kernel drops, 8,569,331 bytes (~8.57 MB), interface `en0`. Suricata 8.0.8 (`--runmode single`, `--cpus=2`) raised 12 alerts. Triage kept 3; the other 9 were STUN Binding request/response noise (3 of each STUN signature). The three that remained: 1 NinjaOne RMM TLS SNI, 1 `ET USER_AGENTS Go HTTP Client User-Agent`, 1 `ET INFO Go-http-client User-Agent Observed Outbound`. Dedup left 3 grouped findings and 2 unique public addresses (kept on the host, not recorded here). OpenCTI correlation: 0 of 2 matches, no errors. Finished 12:26 CET.

The NinjaOne SNI hit is the same expected management traffic from [2 Dec](2026-12-02-triage-deduplication-and-opencti-correlation.md). The two Go HTTP client alerts are the same unmatched family from that batch. Still open.

### Automated `monitor.sh` cycle, about 12:27–12:32 CET (~5 minutes 25 seconds)

One invocation of `monitor.sh` ran the full cycle unattended.

Capture: 10,816 packets, 0 kernel drops, 5,383,995 bytes (~5.38 MB), interface `en0`. Suricata 8.0.8 raised 11 alerts. Triage kept 2; the other 9 were the same three STUN signatures, 3 each. The two that remained: 1 NinjaOne RMM TLS SNI, 1 `SURICATA STREAM Packet with invalid timestamp`. Dedup left 2 grouped findings and 2 unique public addresses (kept on the host, not recorded here). OpenCTI correlation: 0 of 2 matches, no errors. Finished 12:32 CET.

A zero still means the same thing as on 2 Dec: these addresses are not currently observables in the local OpenCTI instance. That is not evidence they are safe, and nothing was ingested into OpenCTI today.

After this run, the two 3 Dec files were `[ANALYSED]` (each had a per-file `.analysis-complete` marker). The eight 1 Dec rotating PCAPs were `[UNVERIFIED]` at the per-file log-folder level because they were originally processed together in `logs/batch-01/`.

## Retention preview, 14:59 CET

Ran `retention.sh` in read-only mode (this was still the earlier version, which only required `.analysis-complete` and a clean `correlation.txt`). All eight 1 Dec PCAPs were older than 24 hours and came back `[PRESERVE - UNVERIFIED]`. Cleanup candidates: 0. Files deleted: 0.

Expected, given how the 1 Dec set was analysed. The per-file `.analysis-complete` and `correlation.txt` files this preview looks for don't exist. The two 3 Dec captures were still under 24 hours old, so they were outside the scan window.

## Tighter retention checks, then a third cycle

I added three more conditions before a file can be a cleanup candidate: `.pipeline-complete` must exist, and the script must skip anything with a `.preserve` marker or a copy in `evidence/`. `bash -n` was clean. Then I re-ran the preview.

### Retention preview again, 15:01 CET

Same result as 14:59. All eight 1 Dec PCAPs still `[PRESERVE - UNVERIFIED]`. Cleanup candidates: 0. Files deleted: 0.

### Third `monitor.sh` cycle, 15:01–15:07 CET (`capture-20261203-150200`)

Started 15:01:56 CET, finished 15:07:29 CET.

`tcpdump` on `en0` captured 51,735 packets (51,984 received by the filter, 0 kernel drops). Suricata 8.0.8 read 1 file, 51,735 packets, 36,987,332 bytes (~35.3 MiB). 15 alerts, 6 left after triage:

- 3 `SURICATA STREAM Packet with invalid timestamp`
- 1 `ET USER_AGENTS Go HTTP Client User-Agent`
- 1 NinjaOne RMM TLS SNI
- 1 `ET INFO Go-http-client User-Agent Observed Outbound`

Dedup: 6 triage alerts → 5 grouped findings, 4 unique public IPs (kept on the host, not recorded here). OpenCTI: 0 of 4 matches, no errors. The cycle finished with `[OK] Full pipeline verified`, and `find` showed `.pipeline-complete` under `logs/capture-20261203-150200/`.

NinjaOne again, as expected. The Go HTTP client alerts showed up again too; still not matched to a local process.

## Health check, 15:10 CET

Ran the local `health.sh` (not in this repo yet) at 15:10:29 CET.

- interface `en0`
- OpenCTI `HTTP 200` in 4.98 ms
- Elasticsearch `green` (17 active shards, 0 unassigned)
- storage: 957M captures, 14M logs, 40K scripts, 472 GiB free (evidence and processed were both empty)
- Mac swap: 2.10 GB used of 3.07 GB total (encrypted). That's down from 18.3 GB used on 1 Dec.
- no active capture

## Note on wrappers that aren't in the repo yet

`monitor.sh` calls `run-soc.sh` for triage → deduplication → external IP list → `correlate.sh`. That wrapper exists on the Mac and was used in all three verified runs, but it isn't committed here yet. `health.sh` is in the same boat. I can add redacted copies in a follow-up if wanted.

## Still to do

1. Write the Suricata threshold/suppression rules for the confirmed NinjaOne RMM traffic, and match the Go HTTP client alerts to a local process (they appeared again in the first and third 3 Dec runs).
2. Decide whether to add `run-soc.sh` and `health.sh` to this repo.
3. Keep retention in preview mode until the 1 Dec batch is either backfilled into per-file log folders or the preview is taught about `logs/batch-01/`. Don't enable deletion until that's explicit.
4. Register the confirmed LAN assets in OpenCTI, and feed curated observables into it, then re-run correlation.

Back to the [lab README](../../README.md). See also the [2 Dec triage and correlation log](2026-12-02-triage-deduplication-and-opencti-correlation.md).
