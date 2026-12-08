# Setting up the OpenCTI dashboard

8 Dec 2026 (Europe/Amsterdam). Follow-up to the [interrupt-test note](2026-12-08-monitor-interrupt-test.md), whose next step was configuring the OpenCTI dashboard.

After finishing the terminal-side monitoring work today, I moved over to OpenCTI and set up the dashboard. The structure is in place and there's a first monitoring report, but everything went in by hand so far.

No IPs (IPv4 or IPv6), MACs, hostnames, usernames or tokens from this session are in these notes or in the repo.

## What I set up

- Fixed the asset distribution chart so it only shows monitored network assets.
- Updated the monitored assets table to show four registered IP observables.
- Added a Threat Intelligence Sightings counter.
- Added a Malicious Indicators widget.
- Added a Security Investigations widget.
- Created three labels: `home-soc-threat`, `home-soc-investigation`, `home-soc-monitoring`.
- Manually created the first network monitoring report, using actual Suricata results.
- Set up a Monitoring Reports widget to show the Home SOC reports.

## Where it stands

The dashboard structure is in place and the first monitoring report is created. Automated dashboard ingestion isn't working yet; so far it's all manual.

## Next

1. Check the monitoring report widget and the sightings filters.
2. Automate report ingestion through the OpenCTI API.
3. Implement STIX indicator matching.

Back to the [lab README](../../README.md). See also the [interrupt-test note](2026-12-08-monitor-interrupt-test.md).
