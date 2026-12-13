# TASKS R3l.2 // Native shared snapshot rehearsal

Patient: The-Post-Apollo-Project. Room: TASKS. External DOC-compatible. Stacked on R3l.1 #3706 exact head 8a08134652bac24e7ee0a82b9ed4a302564745c9; prerequisite 2/2 CI and eight unit tests plus inventory passed, not yet merged.

## IMPLEMENTATION
CI-only Quickshell shell mounts actual PROJECTS, TODAY, PLANNER and Hub mini components and the existing persistent folder editor. The only writer is the R3k disposable host. After each confirmed editor revision, a separate read-only probe uses R3l.1 projection and correlates its digest and revision before publishing one shared snapshot. Consumers have no store handle, and Planner scheduling is disabled. Native assertions exercise rename and completion across all mounted components; the Python launcher independently reads the final database and checks no legacy JSON file was created in its private data directory.

## VERIFY
Native CI pending. This is a serial, synthetic, read-only consumer propagation test, not live production routing or simultaneous multi-consumer editing.

## WATCH OUT FOR
R3l.1 is unmerged. Retarget this draft to main only after prerequisite lands and recheck the exact diff and CI. No automatic merge, live migration or activation. Shared mutation admission, asynchronous multi-client behavior, hierarchy rollups and production ownership remain open.

## NEXT
Verify native CI and prerequisite merge. Then rehearse common mutation admission through a single authority, including all legacy mutation methods and stale requests.

## DECISIONS
Reuse R3k transport, R3l.1 projection, existing native consumer components and existing process lifecycle join. Keep all production files unchanged.
