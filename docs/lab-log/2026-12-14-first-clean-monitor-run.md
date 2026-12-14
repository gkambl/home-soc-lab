# First clean monitor run, end to end

14 Dec 2026, 16:22 to 16:28 CET (Europe/Amsterdam). Follow-up to [checking that Suricata read the whole capture](2026-12-14-packet-coverage-check.md).

I ran `monitor.sh` once more. This time capture, analysis, the packet-coverage check, the pipeline and the OpenCTI report all went through in one go, with no manual steps in between. That covers the last item on the [8 Dec Next list](2026-12-08-automated-opencti-publishing.md#next).

No IPs (IPv4 or IPv6), MACs, hostnames, usernames, report ids or tokens from this session are in these notes or in the repo.

## What happened

- 16:22:54: SOC lock acquired, storage checks passed (1.2G captures, 472 GiB free)
- protected capture on `en8` for 5 minutes, storage check every 10 s: 58,081 packets captured, 0 dropped by kernel
- 16:27:59: Suricata 8.0.8 analysis of `capture-20261214-162259`, which read 58,081 packets (about 46 MB)
- analysis verification: expected 58,081, analysed 58,081, `[OK] Full packet coverage verified`
- 16:28:21: pipeline found 21 alerts, 1 after triage (`ET INFO Observed Ninja/NinjaOne RMM Domain (ninjarmm .com) in TLS SNI`, my own RMM agent). 1 grouped finding, 1 public IP, no OpenCTI match.
- report published to OpenCTI with label `home-soc-monitoring`, TLP:RED, then `[OK] OpenCTI reporting completed`
- 16:28:24: cycle complete

This was the first real run of the new safeguard in `analyse.sh`, and it passed.

The Suricata warnings about `sys_nice` and `net_admin` capabilities show up every run. They don't matter when reading a PCAP.

## Not quite unattended yet

- It stopped at a `Password:` prompt for sudo before tcpdump started. On a schedule with nobody at the keyboard, it would just hang there.
- The storage check still prints twice before the capture and twice after.
- Publishing worked from my terminal session. A scheduled run won't have the token unless the scripts load it themselves.
- Every report is still marked TLP:RED.

## Next

1. A narrow sudoers rule for tcpdump only, so the capture doesn't need a password.
2. Load the OpenCTI token inside the scripts.
3. Remove the duplicated storage check.
4. Cut an analysis short on purpose to see the safeguard fail and keep the files.
5. Failure handling for publishing, and decide the TLP level.
6. Check why `--publish` didn't skip the 8 Dec capture.

Back to the [lab README](../../README.md).
