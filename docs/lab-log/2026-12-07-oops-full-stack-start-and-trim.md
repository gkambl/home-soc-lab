# Oops, I did something wrong again: full stack start and a trim

7 Dec 2026, around 16:14–16:18 CET (Europe/Amsterdam).

I brought the 24-container XTM/OpenCTI stack back up with `docker compose`. It didn't all come up cleanly. I trimmed the same five optional services as on 1 Dec, and the core stack recovered. Swap was at zero this time.

No IPs (IPv4 or IPv6), MACs, hostnames, usernames or tokens from this session are in these notes or in the repo.

## The full stack didn't come up

`docker compose` started the 24-container project. Elasticsearch took about 267 s to go healthy. `xtm-rabbitmq-1` showed Error at about 177 s, and `xtm-xtm-one-1` showed Error at about 115 s. Compose ended with:

```text
dependency failed to start: container xtm-xtm-one-1 is unhealthy
```

OpenCTI core, workers 1–3, and the import/export connectors were running. I'm not going to guess why `xtm-one` went unhealthy.

## Trim and recovery

Same trim as on [1 Dec](2026-12-01-rotating-pcap-suricata-batch-and-docker-tuning.md):

```bash
docker compose stop xtm-one xtm-one-worker xtm-composer connector-mitre connector-threatfox
```

All five stopped in about 12 s. The trade-off is real: with the MITRE and ThreatFox connectors stopped, no new intel is being pulled in until they're back.

RabbitMQ logs around 15:14 UTC (16:14 CET) showed the `opencti` AMQP connections authenticating fine. `docker inspect` reported RabbitMQ `healthy`. OpenCTI on localhost:8080 returned `HTTP 200` in about 0.056 s.

`docker stats` then showed 19 containers running. Elasticsearch was at 5.308 GiB of 13.65 GiB (38.9%). OpenCTI was about 460 MiB. Everything else was small.

Swap was 0 used, versus 6,117 MB of 7,168 MB on 2 Dec. `memory_pressure` reported 85% system-wide free.

## Health check, 16:18 CET

Ran [`scripts/health.sh`](../../scripts/health.sh) at 16:18:43 CET:

- default interface is `en8` today because I keep switching between ethernet and home Wi-Fi. `en0` is the Wi-Fi (that's what it was on 2–3 Dec). `capture.sh` follows `route get default`, so it picks up whichever is active, but I should check what it prints before a capture
- OpenCTI `HTTP 200` in 4.58 ms
- Elasticsearch green (17 active shards, 0 unassigned)
- storage: 956M captures, 0B evidence, 14M logs, 0B processed, 40K scripts; 472 GiB free
- Mac swap: 0 used
- no active capture

## Takeaway

Starting the full 24-container stack on this Mac is too much at once. Next time I'll bring up a trimmed core set and add XTM One and the feed connectors back one at a time.

Back to the [lab README](../../README.md). See also the [1 Dec Docker tuning](2026-12-01-rotating-pcap-suricata-batch-and-docker-tuning.md).
