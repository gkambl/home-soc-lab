# Matching against OpenCTI indicators, not just observables

15 Dec 2026, late morning, around 11:45 to 11:50 CET (Europe/Amsterdam). Follow-up to [daily reports and a catchup script](2026-12-15-daily-report-catchup.md).

Since 2 Dec every correlation run has said 0 matches. Today I found out why that number can't be trusted on its own.

No IPs (IPv4 or IPv6), domains, MACs, hostnames, usernames, OpenCTI ids or tokens from this session are in these notes or in the repo. That includes the feed indicators I looked at.

## Correction to the last note

The daily reports for 3, 8 and 14 Dec are already in OpenCTI. Re-running the catchup in publish mode printed `[SKIP] Daily report already exists` for all three. So "publish the past days" in the last note's Next list is already done. The catchup now also runs as part of a startup script, which ends with `STARTUP COMPLETE`.

## The gap

I queried `indicators` in OpenCTI and got back feed entries, both malicious domains and IPs, loaded since 1 Oct. Each one is a STIX pattern like `[ipv4-addr:value = '…']`, with confidence, a revoked flag and a validity window. Several of the IP ones were revoked and had expired in October.

`correlate.sh` only searches `stixCyberObservables`. An IP that exists in OpenCTI only as an indicator pattern never matches. So some of the 0s could be misses rather than real "nothing found".

## match-indicators.py

I backed up `correlate.sh` to `correlate.sh.pre-stix` and wrote `match-indicators.py`. For each IP in an `external-ips.txt` it:

- looks up indicators in OpenCTI
- pulls the IP out of the STIX pattern and compares it exactly, with the IP version checked too
- sorts the result into one of three:
  - `[INDICATOR MATCH]`: not revoked, already valid and not expired
  - `[INACTIVE]` with reasons: revoked or unknown status, not yet valid, missing a start date, or expired
  - `[NO EXACT INDICATOR MATCH]`

It ends with a summary of IPs checked and the active, inactive and unmatched counts.

## Tests

```text
known feed IP (test file):   [INACTIVE] Revoked or unknown status, Expired
14 Dec capture (1 IP):       [NO EXACT INDICATOR MATCH]
```

The revoked indicator is reported but doesn't count as a hit, which is what I want. The real capture still has no match, but now that result also covers indicators.

## Next

1. Wire `match-indicators.py` into `run-soc.sh`, and report active and inactive indicator matches separately in the per-capture and daily reports.
2. Handle CIDR (`ISSUBSET '…/24'`) and multi-value `OR` patterns. Right now only exact single-IP patterns match.
3. Extract domains from DNS and TLS SNI in `eve.json` and match those against domain indicators.
4. Still open: list counted and excluded folders in `publish-daily.sh`, a report-only OpenCTI user, the sudoers rule for tcpdump, the duplicated storage check, the TLP level, and a deliberately cut-short analysis.

Back to the [lab README](../../README.md).
