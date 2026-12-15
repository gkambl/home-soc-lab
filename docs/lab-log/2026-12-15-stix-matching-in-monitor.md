# Testing positive indicator matches and adding STIX matching to the monitor

15 Dec 2026. Follow-up to [matching against OpenCTI indicators, not just observables](2026-12-15-stix-indicator-matching.md).

Last time the indicator tests only covered the no-match and inactive paths. This time I tested a positive match with made-up data, then added the indicator check to the monitoring cycle.

No IPs (IPv4 or IPv6), MACs, hostnames, usernames, OpenCTI ids or tokens from this session are in these notes or in the repo.

## Synthetic positive test

I wrote `~/home-soc/scripts/test-indicators.py`. It runs `match-indicators.py` without talking to OpenCTI:

- it mocks `urllib.request.urlopen` and returns a fake GraphQL response with one indicator (confidence 80, valid from 2020 to 2099, id `synthetic-test-only`)
- it sets a dummy test token through an environment variable
- the input is a temp file with one IPv4 and one IPv6 address from the reserved documentation ranges (RFC 5737 and RFC 3849)

```text
[INDICATOR MATCH] IPv4 test address | Confidence: 80
[INDICATOR MATCH] IPv6 test address | Confidence: 80

IP addresses checked: 2
Active indicator matches: 2
Inactive indicator matches: 0
IPs without exact matches: 0

[PASS] IPv4 positive matching
[PASS] IPv6 positive matching
[PASS] Synthetic indicator tests completed
```

So positive matches work for both IPv4 and IPv6. This was the first time that was shown.

## Adding it to monitor.sh

I backed up `monitor.sh` to `monitor.sh.pre-stix` with `cp -n`, then used a Python patch to insert a `STIX INDICATOR CORRELATION` block. The patch skips if the block is already there and stops with an error if the anchor `touch "$OUTPUT/.pipeline-complete"` isn't found exactly once.

The block sits after the correlation count check and before `.pipeline-complete`, so a cycle only counts as finished once the indicator check has run. It runs `match-indicators.py` on `$OUTPUT/external-ips.txt` and saves the output to `stix-matches.txt`.

- On failure it prints the output, `[ERROR] STIX matching failed` and `[PRESERVE] Monitoring results retained`, then exits 1.
- On success it prints the output and `[OK] STIX correlation completed`.

`bash -n` passed. I haven't run it in a real monitoring cycle yet.

## Correction to the last note

Next item 1 in the last note said to wire `match-indicators.py` into `run-soc.sh`. It went into `monitor.sh` instead.

## Next

1. Run a real cycle and check the token reaches the STIX step. The test passed a dummy token through an environment variable. I haven't confirmed whether `monitor.sh` loads it from the env file the way `publish-daily.sh` does.
2. If OpenCTI is down, the STIX step fails, the cycle doesn't get `.pipeline-complete`, and it drops out of the daily report. Decide whether that's acceptable.
3. The active and inactive counts aren't in the published report yet. They're only in `stix-matches.txt`.
4. Still open from the last note: CIDR and `OR` patterns, and domain matching.

Back to the [lab README](../../README.md).
