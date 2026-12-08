# One capture through the pipeline: stream alerts and two IPv6 quirks

8 Dec 2026, around 10:08 CET (Europe/Amsterdam).

I ran this morning's capture through Suricata and the pipeline. It went through cleanly, but the alerts were all stream-engine noise, and poking at the output turned up two IPv6 quirks I'd like to fix.

No IPs (IPv4 or IPv6), MACs, hostnames, usernames or tokens from this session are in these notes or in the repo.

## The run

Suricata 8.0.8 in Docker analysed `capture-20261208-100330.pcap` at 10:08:31 CET. The usual capability warnings showed up again (`sys_nice`, `net_admin`, and running as root because of the missing capabilities). It read 1 file, 35,075 packets, 31,256,334 bytes (~31 MB).

The pipeline started at 10:08:49 CET and finished at 10:08:53 CET with `[OK] Full pipeline verified`, then `MONITORING CYCLE COMPLETE`.

- total alerts: 33
- triage alerts: 14
- dedup: 14 → 6 grouped findings
- unique public IPs: 3
- OpenCTI: no match for any of the 3

The 14 triage alerts were all Suricata stream-engine events, all severity 3:

```text
   4 SURICATA STREAM ESTABLISHED packet out of window
   3 SURICATA STREAM Packet with invalid ack
   3 SURICATA STREAM ESTABLISHED invalid ack
   2 SURICATA STREAM Packet with invalid timestamp
   1 SURICATA STREAM FIN out of window
   1 SURICATA STREAM FIN invalid ack
```

## What the findings were

I ran `jq` over `deduplicated.json` to see the source, destination and signature for each grouped finding. All 6 were one conversation between my Mac's own global IPv6 address and two external IPv6 addresses, both ways. The two external addresses share the same /32 provider prefix.

## Noise, not signatures

There were no real signature hits in this run, just the stream events above. Those usually come from a capture starting partway through a connection, or from dropped or out-of-order packets, rather than from an attack. I'm not calling it confirmed for this capture, just the likely explanation.

## Two IPv6 quirks

1. My Mac's own IPv6 address got counted as a "public IP" and sent to OpenCTI. The extraction step should skip the addresses on my own interface.
2. `deduplicated.json` prints IPv6 fully expanded, while the threat-intel step prints the compressed form. So the same address can show up in two different formats. I'd like both to use the compressed form so it can't be counted twice.

## Small terminal slip

I tried to run `ifconfig en8 | grep -E 'inet |inet6 '` to check the interface addresses, but it failed with:

```text
zsh: no matches found: [OK]
```

Some leftover pasted output (`[OK]`) had ended up on the same line. Nothing wrong with the command itself, just a sloppy paste.

## Next

1. Make the public-IP extraction skip my Mac's own interface addresses.
2. Normalise IPv6 to the compressed form in both `deduplicated.json` and the threat-intel step.

Quirk 1 has a local patch, quirk 2 is still open.

Follow-up: quirk 1 has a local patch on the Mac, see the [protected-capture and emergency-stop test note](2026-12-08-protected-capture-and-emergency-stop-test.md). Quirk 2 is still open.

Back to the [lab README](../../README.md). See also the [3 Dec monitoring loop log](2026-12-03-automated-monitoring-loop-and-retention.md).
