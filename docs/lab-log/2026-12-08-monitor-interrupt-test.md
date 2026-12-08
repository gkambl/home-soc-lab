# Interrupting the monitor mid-capture

8 Dec 2026, 12:45 CET (Europe/Amsterdam). Follow-up to the [shared lock note](2026-12-08-shared-soc-lock.md).

I started the automated monitor at 12:45:33 CET and stopped it with Ctrl+C about a minute into the capture.

No IPs (IPv4 or IPv6), MACs, hostnames, usernames or tokens from this session are in these notes or in the repo.

## The run

The storage check passed: captures 1.2G, 472 GiB free, 48% used. It ran twice back to back, once from `monitor.sh` and once from `capture.sh`. Harmless, but one of them can go.

It did the protected capture on `en8`, 5 minutes, with a storage check every 10 seconds. After six `[OK] Storage safe` lines, about a minute in, I hit Ctrl+C:

```text
[STOP] Capture interrupted
1567 packets captured
1568 packets received by filter
0 packets dropped by kernel
[PRESERVE] Capture retained for review
[STOP] Monitoring stopped
```

`pgrep` afterwards showed no active capture.

This is a stop partway through a capture, which the [emergency-stop test](2026-12-08-protected-capture-and-emergency-stop-test.md) didn't cover; that one only stopped at the first check. But it was a user interrupt, not the storage-failure path, so that path still hasn't been tested mid-capture.

## Summary afterwards

- completed Suricata analyses (`.analysis-complete`): 5
- verified monitoring cycles (`.pipeline-complete`): 2
- captures 1.2G (up from 988M at 11:09)
- logs 16M
- intelligence matches (`[MATCH]` lines in `correlation.txt`): 0

## Next

1. Confirm `soc.lock` was released after the interrupt (`ls ~/home-soc/runtime/`).
2. Remove the duplicated storage check.
3. Next up: configuring the OpenCTI dashboard.

Back to the [lab README](../../README.md). See also the [shared lock note](2026-12-08-shared-soc-lock.md).
