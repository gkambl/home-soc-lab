# Checking that Suricata read the whole capture

14 Dec 2026, midday (pipeline run at 12:11 CET, Europe/Amsterdam). Follow-up to [hooking report publishing into the monitor](2026-12-08-automated-opencti-publishing.md).

On 8 Dec an analysis was cut off by a Ctrl+C after only 129 packets, and I noted that the partial `-interrupted` folder might count as a real run. Today I added a check that compares packet counts, so a partial analysis can't be marked complete.

No IPs (IPv4 or IPv6), MACs, hostnames, usernames, report ids or tokens from this session are in these notes or in the repo.

## Re-running the 8 Dec capture

I ran the pipeline and `publish-report.sh --publish` again on `capture-20261208-142810`:

- 2 alerts, both Go HTTP client user agents (`ET USER_AGENTS Go HTTP Client User-Agent` and `ET INFO Go-http-client User-Agent Observed Outbound`)
- 2 grouped findings, 1 public IP, no OpenCTI match
- publish created a report labelled `home-soc-monitoring`, still TLP:RED

It didn't print `[SKIP] Report already exists`, even though I thought the manual run on 8 Dec had already published this capture. Either that run never created a report or the duplicate check missed it. I need to look in OpenCTI.

## verify-analysis.py

The Suricata stats in `eve.json` include a decoder packet count. For the full rerun it was 12,160 packets (7,105 IPv4, 5,029 IPv6, 0 invalid).

`verify-analysis.py` takes the PCAP and the `eve.json` and compares the packet count in the capture with the last `decoder.pkts` value. If they don't match, or the expected count is 0, it exits 1.

```text
full rerun:    Expected 12160, Analysed 12160  -> [OK] Full packet coverage verified
-interrupted:  Expected 12160, Analysed 129    -> [ERROR] Packet verification failed
```

So it catches exactly the 8 Dec case.

## Wiring it into analyse.sh

I backed up `analyse.sh` to `analyse.sh.pre-safeguard`. The check now runs between `test -s "$OUTPUT/eve.json"` and `touch "$OUTPUT/.analysis-complete"`:

```bash
if ! python3 "$BASE/scripts/verify-analysis.py" "$PCAP" "$OUTPUT/eve.json"; then
    echo "[ERROR] Incomplete analysis detected"
    echo "[PRESERVE] Capture and logs retained"
    exit 1
fi
```

So a short analysis keeps its files but never gets the completion marker.

Getting the patch in took three tries. In the first two, the Python patcher didn't find the block it was looking for and then crashed with `NameError: name 'sys' is not defined` (I'd forgotten `import sys`). The third try matched only the `touch` line, checked it appeared exactly once, and worked. `bash -n` was fine.

I also ran `rm -f` on `.analysis-complete` in the `-interrupted` folder, in case it had one.

Small slip: pasting the `>....` continuation lines back into zsh gave a couple of `parse error near '}'`. They did no harm.

## Next

1. Test the safeguard inside `analyse.sh` on a fresh capture, once with a run that passes and once with one I cut short on purpose.
2. Find out why the duplicate check didn't skip this capture.
3. The earlier open items still apply: failure handling for publishing, loading the token inside the scripts, the TLP level, and the duplicated storage check.

Back to the [lab README](../../README.md).
