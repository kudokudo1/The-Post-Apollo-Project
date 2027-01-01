# Time Machine // ordinary local exact two-tile split

After the existing one-click workspace move/relaunch phase, the same explicit Restore can now restore a whole horizontal or vertical two-sibling tiled split. This is not general arbitrary tiling reconstruction.

The supported workspace must contain exactly two direct tiled leaves (or the same one non-window wrapper around those two leaves), with identical saved and live split orientation/topology, all saved/current membership equal, no third/unrelated tiled member, no ambiguous app identity anywhere, no fullscreen, and the same current output connector, usable workspace rectangle, scale and transform. Both exact local saved rectangles are translated only for a moved monitor. Ordinary local current session/con_id scope remains separate from protected V2/C3e/C5 and browser identity.

When necessary the owner performs one fixed container swap of the exact pair to restore order, then one fixed width or height resize of the first desired tile. Because the complete split consists of those two windows the compositor allocates the complement to the other. Both final actual rectangles, order, workspace/output, other windows and session are re-read; no approximating exact output or repeated command. One single-use ordinary MoveApprovalGate and existing durable move journal operation contains both before and target rectangles. An uncertain native result stops remaining geometry restoration and leaves the pending journal for manual review.

Unsupported nested, three-or-more, tabbed, stacked, changed usable area, unknown/legacy, duplicate or missing membership remain honest partial or workspace-only outcomes. No unrelated tile is resized and no app rules or compositor configuration are changed.

The native hosted fixture creates real horizontal and vertical pairs on separate private Sway outputs, captures exact actual geometry, reverses/resizes one pair and closes/reopens another app normally, asserts both pairs' exact actual rectangles/order and rejects an unrelated third tile without altering it.
