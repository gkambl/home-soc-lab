# IPv6 own-address fix and a protected-capture emergency-stop test

8 Dec 2026, later the same morning, around 11:08 CET (Europe/Amsterdam). Follow-up to the [earlier 8 Dec note](2026-12-08-stream-alerts-and-ipv6-quirks.md).

Earlier today the pipeline counted my Mac's own IPv6 address as a "public IP". I patched that locally, and later tested the stop path of the protected capture. Both are local changes on the Mac for now; the scripts in this repo aren't updated yet.

No IPs (IPv4 or IPv6), MACs, hostnames, usernames or tokens from this session are in these notes or in the repo.

## My own IPv6 address isn't one fixed address

I checked `en8`. It has a link-local IPv6 address and two global ones, one autoconf "secured" and one autoconf "temporary", all /64. The own address from this morning's alerts wasn't among the current ones, because macOS rotates temporary IPv6 addresses. So filtering out exact addresses isn't enough; it has to be the local prefix.

## The local patch

I backed up `run-soc.sh` to `run-soc.sh.backup`, then patched it with a small Python script. The public-IP filter now keeps an address only if it:

```text
ip.is_global
and not multicast
and not in local_ips
and not inside any local network (same IP version)
```

So it excludes my Mac's own /64 prefix, not just the exact addresses. The patch printed `[OK] IPv6 local network exclusion added`, and `bash -n` said the syntax was valid.

## Rerun hit a missing token

I re-ran `run-soc.sh` on this morning's capture and it failed straight away:

```text
line 7: OPENCTI_TOKEN: OpenCTI token is not loaded
```

New shell, so the token wasn't exported. I haven't re-run it with the token yet, so the expected drop from 3 to 2 public IPs is not confirmed.

One caveat: the local networks are read from the interfaces at run time. Re-analysing an old capture after switching between ethernet and Wi-Fi only works if both get the same prefix.

## Protected capture

`capture.sh` now does a protected capture:

- runs `storage-check.sh` first
- starts a 5-minute `tcpdump` on the default interface (`en8` today), with a storage check every 10 seconds
- if a check fails, it sends SIGINT to `tcpdump`, prints `[PRESERVE] Capture retained for review` and exits 1
- if it finishes, it prints `[OK] Protected capture completed`, runs `storage-check.sh` again and prints `CAPTURE COMPLETED`

`storage-check.sh` requires capture storage below 20 GiB and available disk above 100 GiB. At 11:08:48 CET: captures 987M, 472 GiB free (49% used). Passed.

## Emergency-stop test

To test the failure path, I used Python to generate a throwaway `capture-test.sh` from `capture.sh`. It forces the storage-check result to fail once `time.monotonic() >= deadline - 290`, which is the first 10-second check of a 300-second run.

Test run, 11:08 CET. I mistyped the sudo password once ("Sorry, try again"), then:

```text
[TEST] Simulated storage failure
[WARNING] Storage limit reached
461 packets captured
461 packets received by filter
0 packets dropped by kernel
[PRESERVE] Capture retained for review
```

The closing storage check and `CAPTURE COMPLETED` didn't run, because the script exited non-zero. That's what it should do on the failure path.

`pgrep -fl tcpdump` afterwards showed no active capture. `storage-check.sh` at 11:09:26 CET: 988M captures, 472 GiB free. Passed.

## What the test doesn't show

It only proves the stop at the first check, not a stop partway through a capture.

## Next

1. Re-run `run-soc.sh` with the token loaded and see whether the public IPs go from 3 to 2.
2. Delete `capture-test.sh` or move it out of `scripts/`.
3. Delete or skip the 461-packet test capture so it isn't analysed as a real run.
4. Update the repo versions of `capture.sh` and `run-soc.sh` once the local versions are settled.
5. Quirk 2 from this morning (IPv6 format normalisation) is still open.

Back to the [lab README](../../README.md). See also the [earlier 8 Dec note](2026-12-08-stream-alerts-and-ipv6-quirks.md).
