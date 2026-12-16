# GitW // G10 desktop memory qualification

Ordinary GitW launches enable progressive page construction and eligible retirement. Run the observer with `--mode production` (the default) for this configuration. Explicitly set all twelve overrides to `0` for a legacy comparison. The observer reports effective settings for this revision.

For a comparison between launch settings, save work first. Establish a matched source revision and same repository/page, machine and other widget workload. Baseline and candidate should start with equivalent fresh shell sessions; do not compare an already warmed baseline to a newly restarted candidate. Existing safe restart procedure and explicit operator approval are required for any launch environment change. Do not use the failed native-window unmap flags.

From the Quickshell repository, identify the running shell using `pgrep -a -x quickshell`. Choose the exact live PID, not a disposable test instance. Run the following with that numeric PID in place of PID:

```sh
python3 scripts/gitw_memory_qualification.py --pid PID --mode legacy --page repository --cycles 3
```

Repeat under the separately approved retirement-candidate launch policy, with the actual new PID and `--mode retirement-candidate`. The observer checks the fixed retirement and progressive launch flags in the selected process environment, without emitting unrelated environment values. It refuses mismatches. Flags establish launch configuration, not actual page behavior. The page selector supports repository, operations, history, changes, branches and blame. For Blame, open a fixed file and revision using the same navigation in both trials. The script reuses the existing CPU++ memory observer, verifies same-user Quickshell birth identity and stops if replaced. It samples three closed baseline readings, one settled-open reading, and post-close readings at 1/5/30 seconds relative to the operator's Enter confirmation. It does not capture first-frame latency, enforce the requested page, measure GPU memory, or attribute aggregate process memory to GitW. No signals, Git calls, writes or restarts. JSON to stdout; terminal instructions to stderr. Capture output using `tee` to an operator-selected evidence file if desired.

Compare PSS, private resident, RSS and PSS+SwapPss. Positive open increment is required for a recovery fraction. Values outside 0–100% are retained rather than clipped. Drift from first baseline across cycles reveals accumulation; unrelated activity and allocator retention can confound interpretation. A passing object-retirement test is not proof of process memory recovery. Keep evidence and record observed UI responsiveness, crashes, and preserved drafts. Stop on any instability; do not repeatedly reproduce a crash. Production acceptance remains separate.

## Optional opening-window evidence

Append `--sample-opening` to the same command in both trials. After the closed baseline, press Enter to arm the measurement, immediately open the requested page, then press Enter when usable. The observer samples approximately once per second until confirmation, for at most 60 seconds. Sampling cost is additive and the interval includes observer execution time. A timeout stops the trial without changing the shell. Confirm settled data separately.

`operatorReadySeconds` includes human reaction and navigation time; it is not first-frame or construction latency. `sampledPeakKiB` is the maximum observed in the opening window, not a continuous peak or upper bound. Keep identical navigation and sampling options across trials. No actual interface destruction timestamp is collected. Separate UI instrumentation and production teardown qualification remain necessary.

## Combined progressive and retirement trial

Use the same matched source revision for both runs. Baseline: all six retirement and six progressive flags disabled. Combined candidate: all twelve enabled (Blame has retirement only; GitHub has progressive loading only). Use the existing approved safe restart procedure with explicit operator approval, not an in-process reload. The restart script forcibly stops Quickshell; save drafts and other widget work first. No restart is authorized by this document.

After selecting the candidate process, run the same observer with `--mode combined-candidate --sample-opening`. For the legacy run also use `--sample-opening`. Start with Repository on the same large repository, three cycles. Observe usability, navigation, preserved browsing state and close responsiveness. The observer checks launch flags and birth identity but cannot prove Qt behavior. GitHub visited pages retain drafts and are not covered by retirement measurements. Roll back to the legacy launch policy on instability using the approved restart procedure. Record desktop behavior before accepting performance gains.

## Regular Git button and reusable widget lifecycle

- A cold dock open records intent, shows a closable frame and starts window construction asynchronously. A close while construction is pending clears intent.
- GitW defers automatic repository discovery, Control data and map demand through the opening frames. The map uses its existing on-disk history reader and bounded fallback.
- Verify cold open, close during loading, reopen and navigation with CPU++ visible. Check the rest of the desktop continues responding. Observe both a cache hit and a first visit. Use the lifecycle trace to locate content demand. The trace is not an input-latency measurement.
- Remaining work includes asynchronous contextual navigation, measuring Pull completion independently of post-command refresh, verifying first-screen map cost on cache misses, and releasing retained pages, service data and graph objects after close.
