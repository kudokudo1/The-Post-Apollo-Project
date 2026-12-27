# Finance Research M10e // pinned explicit case reader

M10d's descriptor prototype now backs the existing **LOAD CASES** request in
Finance → Research → Candidates → Review. No new user control, store, file
format, permanent save, migration, recovery or protected writer is enabled.
The production M2 writer and recovery/health probe are unchanged.

The unchanged list frame uses the canonical Research root, then traverses
each component using the Linux no-follow directory-descriptor read anchor.
A genuinely absent component/file still yields the existing empty initial
snapshot with revision zero and creates nothing. Symlinks, hardlinks,
unsafe permissions, malformed/oversize records and unavailable Linux
descriptor traversal fail the read, not an empty-success response.
The anchor closes after one bounded validated snapshot. Error framing and
existing view clearing remain unchanged. There is no path-based fallback.

A pinned inode may survive a renamed ancestor, matching M10d's read-only
policy: a read already in progress sees the originally pinned location,
not a decoy. A new read traverses again and refuses the symlink. This does
not qualify any relocated-directory policy for future writes. The same-UID,
procfs availability and deployment-review limits in M10d still apply.

Synthetic verification only:

- `node tests/finance/test_research_investigation_read_bridge.mjs` checks
  the actual list executable, default reader race, fresh symlink refusal,
  hardlinks/private modes, missing records, corruption, CLI write refusal
  and open-stdin framing.
- `node tests/finance/test_research_m10d_directory_anchor.mjs` retains
  the original strict missing-path prototype and descriptor tests.
- `bash tests/finance/run_research_read_m10e_private.sh` exercises the
  actual mounted FinanceW Research case host and LOAD CASES handler with
  the real child bridge (valid/absent/unsafe synthetic XDG stores), the
  writer disabled and clear-on-close. It requires local Quickshell/Qt,
  Node and bubblewrap; network and host home are absent in its namespace.

No live configuration or data was accessed in these tests. Permanent
Research Save stays on HARD HOLD pending independent writer safety,
recovery, host qualification and explicit authorization.
