# Hooking report publishing into the monitor

8 Dec 2026, afternoon, from 14:17 CET (Europe/Amsterdam). Follow-up to the [report preview note](2026-12-08-publish-report-preview.md).

I turned on real publishing, wired it into `monitor.sh`, and got a first report through, with one interrupted analysis on the way.

No IPs (IPv4 or IPv6), MACs, hostnames, usernames or tokens from this session are in these notes or in the repo.

## Duplicate check

I ran `publish-report.sh` with `--publish` on this morning's `capture-20261208-100330`. It printed the same summary as the preview (33 raw, 14 retained, 6 grouped, 2 external IPs, 0 observable matches) and then:

```text
[SKIP] Report already exists
```

So re-running on the same capture doesn't create a second report.

## Wiring it into monitor.sh

I backed up `monitor.sh` to `monitor.sh.pre-publish`, then patched it with a small Python script. Right after `[OK] Full pipeline verified` it now runs:

```bash
"$BASE/scripts/publish-report.sh" "$OUTPUT" --publish
```

followed by `echo "[OK] OpenCTI reporting completed"`. The patch printed `[OK] Automated publishing integrated` and `bash -n` was fine.

## First run, and an interrupted analysis

Started `monitor.sh` at 14:17:15 CET. It took the SOC lock, both storage checks passed (1.2G captures, 472 GiB free), and the protected capture started on `en8`.

For `capture-20261208-142810`, the Suricata analysis at 14:33:10 got cut off by a Ctrl+C. It only read 129 packets. I renamed that log folder with an `-interrupted` suffix and re-ran `analyse.sh` by hand at 14:34:46. That time it read the full capture: 12,160 packets, about 5 MB.

`analyse.sh` only does the Suricata step, so I then ran the pipeline and the publish step on that folder myself. It worked, and the report went into OpenCTI. I didn't keep that output for these notes.

## Next

1. If publishing fails (OpenCTI down, token missing), `monitor.sh` either stops or still prints `[OK] OpenCTI reporting completed`. Add `|| echo "[WARN] OpenCTI publishing failed"` or similar.
2. Load the OpenCTI token inside the scripts, so scheduled runs don't depend on my terminal session.
3. Decide the TLP level. Every automated report is still marked TLP:RED.
4. Check whether the `-interrupted` folder has a `.analysis-complete` file. If so, the summary count and retention will treat it as a real run.
5. Remove the duplicated storage check.
6. Get an uninterrupted `monitor.sh` run that publishes on its own, end to end.

Back to the [lab README](../../README.md).
