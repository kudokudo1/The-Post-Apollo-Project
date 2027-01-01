# Time Machine // ordinary local floating restore

The explicit **MACHINE → STORED → RESTORE DESKTOP** command now uses the existing local checkpoint pair to restore uniquely identifiable, non-fullscreen floating windows. Existing workspace and monitor placement are unchanged for ordinary tiled windows.

This is an ordinary local preference operation, not protected V2/C3e/C5 execution. The latter's separate trusted custody/admission, exact fractional values, independent human approval, browser identity and duplicate-window restrictions remain untouched. The saved rectangle is not an authorization token or proof of historical process identity; the explicit normal Restore action authorizes a narrowly scoped *current unique* application in the inherited same-user Sway session, and the ordinary in-process single-use move gate binds the exact current container and target rectangle.

- Read the original persisted V1/V2 pair, validate both, reread the exact pair before spending.
- Check current same-user Sway socket identity, current unique application/container, target workspace/output and monitor logical scale/transform. Relative position to the same connector translates if the connector moves; size stays exact; refuse when the rectangle no longer fits. Do not scale or silently count clamping as success.
- A saved floating app that is relaunched from its installed desktop entry may initially tile: only that one newly launched unique app can explicitly become floating. Existing tiled windows are not converted. Fullscreen, duplicate app instances, unknown geometry, unsafe output/workspace and mismatch remain limited.
- One operation reservation in the existing move-operations SQLite journal covers fixed floating enable (cold app only), numbered workspace move where allowed, resize and absolute position commands. Before each command observe the exact same unique target/session and other windows; send only one fixed command per step. Readback only; no command retry. Uncertain outcomes stop the rest of the Restore and retain the owner-only pending journal for manual review.
- Final receipt verifies the actual Sway outer logical container rect including window decorations, output, workspace and floating state. It does not claim app content, browser tabs, arbitrary Sway state, proportional tiling geometry, or exact geometry for a duplicate application.

The existing read-only pending review distinguishes an interrupted rectangle operation from a workspace move, includes the before and target rectangle, and never claims a workspace match establishes geometry.

Native hosted qualification runs the ordinary CLI in a fresh private two-output Sway session, creates a real paired checkpoint, disturbs an existing window, closes/reopens another using an installed synthetic desktop entry, moves one output, verifies exact native logical rectangle and unrelated anchor, and refuses duplicate identities. Screenshots are generated only from the disposable compositor.
