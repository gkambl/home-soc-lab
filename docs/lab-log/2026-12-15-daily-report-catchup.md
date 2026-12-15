# Daily reports and a catchup script

15 Dec 2026, around 11:40 CET (Europe/Amsterdam). Follow-up to the [first clean monitor run](2026-12-14-first-clean-monitor-run.md).

Until now every capture got its own OpenCTI report. I'm moving to one report per day, plus a script that catches up on past days.

No IPs (IPv4 or IPv6), MACs, hostnames, usernames, report ids or tokens from this session are in these notes or in the repo.

## How it works

- `publish-daily.sh DAY MODE` builds the report for one day. It counts verified cycles, packets, raw and retained alerts, grouped findings, unique external IPs and observable matches, and lists top detections. Folders without a completed pipeline are excluded and counted as "unverified".
- `daily-catchup.sh` finds every day that has `.pipeline-complete` folders, skips today, and runs `publish-daily.sh` for each past day.
- Preview is the default. In `--publish` mode the token is loaded from the local env file if it isn't already set, and the script stops if it's still missing. This fixes the "scheduled runs won't have the token" item.
- It has a `TERM` trap that exits 143.

## First preview

| Day | Verified cycles | Packets | Raw alerts | Retained | Grouped | External IPs | Matches | Unverified excluded |
|---|---|---|---|---|---|---|---|---|
| 3 Dec | 1 | 51,735 | 15 | 6 | 5 | 4 | 0 | 2 |
| 8 Dec | 2 | 280,210 | 13 | 3 | 3 | 2 | 0 | 2 |
| 14 Dec | 1 | 58,081 | 21 | 1 | 1 | 1 | 0 | 0 |

Top detections were the usual: Go HTTP client user agents, my own NinjaOne RMM agent, and on 3 Dec three `SURICATA STREAM Packet with invalid timestamp`. Each day ended with `[OK] Nothing published`.

## Things that don't add up yet

- 3 Dec: the [3 Dec note](2026-12-03-automated-monitoring-loop-and-retention.md) has three verified runs (16,857, 10,816 and 51,735 packets), but only the 51,735 one counts here. My guess is the first two are missing `.pipeline-complete`. I haven't checked.
- 8 Dec: 13 raw alerts seems low, since the [10:03 run alone had 33](2026-12-08-stream-alerts-and-ipv6-quirks.md). I need to see which folders were counted.
- 1 and 2 Dec don't show up at all, presumably because those runs came before the completion files existed.
- The token it loads is the admin token. A separate OpenCTI user that can only write reports would be safer for scheduled runs.

## Next

1. Have `publish-daily.sh` list which folders it counted and which it excluded, then sort out 3 and 8 Dec.
2. A report-only OpenCTI user and token.
3. Publish the past days once the numbers make sense.
4. Still open from before: sudoers rule for tcpdump, the duplicated storage check, the TLP level, and a deliberately cut-short analysis.

Back to the [lab README](../../README.md).
