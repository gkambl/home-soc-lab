# Previewing a monitoring report for OpenCTI

8 Dec 2026, around 14:00 CET (Europe/Amsterdam). Follow-up to the [dashboard note](2026-12-08-opencti-dashboard-setup.md), whose next steps included automating report ingestion through the OpenCTI API.

I wrote a first version of a script that builds a monitoring report for OpenCTI and ran it in preview mode. Nothing was published. I also made a weak call on the TLP marking, more on that below.

No IPs (IPv4 or IPv6), MACs, hostnames, usernames or tokens from this session are in these notes or in the repo.

## Looking at what OpenCTI accepts

I queried the local OpenCTI GraphQL API for `markingDefinitions`, using the token from the environment. It returned the MITRE/CAPEC copyright markings, TLP:CLEAR, GREEN, AMBER, AMBER+STRICT and RED, and PAP:CLEAR, GREEN, AMBER and RED.

Then I looked at the `ReportAddInput` type. `name` and `published` are required. The other fields I used are `description`, `confidence`, `objectLabel`, `objectMarking` and `update`. Fields like `objects`, `stix_id` and `createdBy` are available too, but I haven't used them yet.

## `publish-report.sh`

I wrote `~/home-soc/scripts/publish-report.sh`, a bash wrapper around Python, which builds a `reportAdd` mutation:

- `name`: "Home SOC Monitoring - <capture name>"
- `description`: the summary
- `confidence`: 50
- one label, a `home-soc` label, by hardcoded id
- one marking, by hardcoded id: TLP:RED
- `update`: False

It defaults to `--preview`.

## Preview run

Preview on `capture-20261208-100330`:

```text
Raw alerts 33
Retained alerts 14
Grouped findings 6
External IPs 2
Observable matches 0
Automated findings require analyst review. No automatic malicious classification.
[OK] Preview complete. Nothing published.
```

External IPs is 2, down from 3 in this morning's run. So the local-IPv6-prefix exclusion patch from the [protected-capture note](2026-12-08-protected-capture-and-emergency-stop-test.md) works.

## My TLP mistake

I set the marking to TLP:RED with no real basis for it. I just didn't know what to put there.

TLP 2.0 levels, roughly:

- CLEAR: no restriction, can be public
- GREEN: share within the community, not publicly
- AMBER: limited to the recipient's organisation and its clients, on a need-to-know basis
- AMBER+STRICT: the recipient's organisation only
- RED: named recipients only, for example the people in the meeting

RED is probably stricter than a home-lab report needs, but I haven't decided the right level yet.

## Next

1. Decide the TLP level properly.
2. Avoid duplicate reports on re-runs. `update` is False and there's no fixed `stix_id`, so look up by name or derive `stix_id` from the capture name.
3. Look up the label and marking ids by name at run time instead of hardcoding them.
4. Fill `objects` to link observables and sightings, which ties into STIX indicator matching.
5. Nothing published yet.
6. Add `publish-report.sh` to the repo once the full script is available.

Back to the [lab README](../../README.md). See also the [dashboard note](2026-12-08-opencti-dashboard-setup.md).
