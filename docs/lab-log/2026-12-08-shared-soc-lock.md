# A shared lock for the SOC scripts

8 Dec 2026, around 11:25 CET (Europe/Amsterdam). Follow-up to the [protected-capture note](2026-12-08-protected-capture-and-emergency-stop-test.md).

I patched `monitor.sh` and `retention.sh` on the Mac so they share a lock. That way two SOC operations can't run at the same time. I tested the blocking and the release by hand; a few checks are still open.

No IPs (IPv4 or IPv6), MACs, hostnames, usernames or tokens from this session are in these notes or in the repo.

## The lock

I used a small Python script to patch both scripts. The lock is a directory:

```bash
LOCK="$BASE/runtime/soc.lock"
```

The patch printed `[OK] monitor.sh locking enabled` and `[OK] retention.sh locking enabled`. `bash -n` on both printed `[OK] Both scripts valid`.

It's `mkdir`-based. `mkdir` is atomic, so two runs can't both get the lock.

## Testing the block

I created the lock by hand with `mkdir ~/home-soc/runtime/soc.lock`, then ran `retention.sh --preview`. It stopped with:

```text
[BLOCKED] Another SOC operation holds the lock
```

Then I removed the lock with `rmdir` and ran the preview again. This time it printed `[OK] SOC operation lock acquired`, and the retention preview at 11:25:50 CET came back with:

- 10 `[PRESERVE]` (captures from 1 Dec and 3 Dec)
- 1 `[CLEANUP CANDIDATE]`: `capture-20261203-150200`
- Cleanup candidates: 1
- Files deleted: 0

## Next

1. Check that the lock is removed after a run finishes, for example with `ls ~/home-soc/runtime/`. If it isn't, add `trap 'rmdir "$LOCK"' EXIT`.
2. A run that gets hard-killed would leave a stale lock with no owner. Writing the PID into the lock directory would let the scripts spot and clear stale locks.
3. Only `monitor.sh` and `retention.sh` are patched so far. `capture.sh` and `run-soc.sh` don't use the lock yet.
4. The retention preview listed no 7 or 8 Dec captures, including this morning's capture and the 461-packet test capture. I haven't checked why yet.
5. The repo copies of `monitor.sh` and `retention.sh` aren't updated with the lock.

Back to the [lab README](../../README.md). See also the [3 Dec monitoring loop and retention log](2026-12-03-automated-monitoring-loop-and-retention.md).
