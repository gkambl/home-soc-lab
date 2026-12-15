# First cycle with indicator matching

15 Dec 2026, afternoon. Follow-up to [testing positive indicator matches and adding STIX matching to the monitor](2026-12-15-stix-matching-in-monitor.md).

This was the first real monitoring cycle with the new STIX indicator step in `monitor.sh`. The capture started at 15:57 CET, and the STIX matching evaluation ran at 16:03 CET (the log says 15:03:55 UTC).

No IPs (IPv4 or IPv6), MACs, hostnames, usernames, OpenCTI ids or tokens from this session are in these notes or in the repo.

## Result

`stix-matches.txt` for the 15:57 capture:

```text
===== STIX MATCHING SUMMARY =====
IP addresses checked: 2
Active indicator matches: 0
Inactive indicator matches: 0
IPs without exact matches: 2
[OK] Indicator matching completed
```

Both external IPs came back as `[NO EXACT INDICATOR MATCH]`. So no indicator matches this time, active or inactive, but now the check covers indicators as well as observables.

## The token question

The step completed instead of failing, so the token did reach it in a real cycle. That settles the open question from the last note. Where `monitor.sh` gets the token from isn't shown, so I don't know the mechanism yet.

Side note: some earlier output got pasted back into the terminal and zsh tried to run it ("command not found", a "[OK]" glob error, "permission denied" on a disk device line). Harmless, nothing ran.

## Getting ready for the daily report

I backed up `daily-report.sh` to `daily-report.sh.pre-stix` with `cp -n`, getting ready to add indicator counts. Right now `daily-report.sh` only reads `correlation.txt` for the "Unique observable matches" figure and ignores `stix-matches.txt` completely.

## Next

1. Add active and inactive indicator counts to `daily-report.sh`. Cycles from before today don't have `stix-matches.txt`, so count them as "cycles without indicator check" instead of crashing.
2. Decide what happens when OpenCTI is down. The STIX step fails, so that cycle doesn't get `.pipeline-complete` and drops out of the daily report.
3. Still open: CIDR and `OR` patterns, and domain matching.

Back to the [lab README](../../README.md).
