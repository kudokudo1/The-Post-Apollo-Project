# Creation Station / Canvas Forms

Forms are independent reusable Canvas assemblies (not global Widget Looks or
application settings). **Canvas → Forms** and **Library → Archive → Forms**
show the same collection through the existing Hologram owner. Blank Form is
the current Canvas constructor's one base shape, not an invented theme.

- Save with a human name; Save As changes the name, revision of the exact
  current saved Form keeps its name. Immutable history remains intact. A
  fresh catalog lists metadata only; selecting Load asks the existing owner
  for the exact stored Form. No loading by file path or display-name guess.
- Exact bounded v1 records preserve up to six independent shape identities,
  offsets/dimensions and every radius/chamfer/ellipse/polygon/star field,
  including remembered contour parameters; ordered Positive layers with their
  own contours, insets, opacity and resolved colors; up to eight Negative
  holes per shape; exact Format v2/v3/v4 decoration; actual texture v2 recipe
  including disabled/retained texture; selection and next identity counters.
  Unknown fields/invalid types or unsupported texture/format refuse the entire
  Save/Load, never silently strip. Base fill and un-overridden border follow
  the current contextual Canvas/Hologram appearance, not a detached palette.
  This is Form geometry and local decoration, not an appearance activation.
- Load only when current Form is clean; otherwise an explicit **Discard
  Draft & Load** action is required. Async read cannot replace a draft edited
  after the request. New Blank also explicitly identifies a discarded draft.
- Add / Combine preserves the existing assembly, creates fresh shape, Positive
  and Negative identities, preserves exact local geometry/order/selection,
  offsets the incoming form to its right with a 24px gap, and retains its
  immutable source receipt. Over-capacity, offset bounds, unknown schema, or
  exhausted identity counters refuse atomically. Combined shapes can be
  refined and saved as a new Form or explicit revision.
- Hologram's existing owner adds `authoring-form`, state format5 only on an
  explicit Save. Existing 1–4 states remain readable; later color/look saves
  preserve format5. Form blobs have a bounded 48KiB ceiling within the existing
  request bound, other packages remain 16KiB. Same human name in different
  collections is fine. No separate store/writer, migration on read, global
  Apply or live configuration path. Source refs, stale receipts and names
  are checked under the same immutable publication and owner lock/CAS.

Actual native qualification runs private Quickshell with an isolated XDG
root, saves and reloads an assembly in separate processes, compares render
pixels in the same appearance context, combines exact identities and creates
a refined revision. No user desktop or audio/compositor changes.

## Workspace placement

Shape, Positive, Negative and Format share one always-mounted **left Forms catalog** in the Canvas body. It uses the existing SectionFrame and NeonScrollBar, reserves a real scrollbar gutter, and keeps exact selected identity and scroll position while switching the four mode buttons. The preview and editor are the same shared right-side CanvasPane with its existing internal layout. A ten-pixel gap and bounded responsive width separate them; a narrow output can horizontally reach the minimum workspace instead of overlapping controls. The compact catalog provides name/Save, Load (or explicit Discard & Load), Combine and New Blank. Its controls scroll independently at very short allocations. The optional full Forms and Archive views use the same selected catalog identity, owner and exact request path. No persistence/schema changes.


## Format / Vertical dividers

Format → Vertical adds up to six shape-local vertical dividers independently
of the existing horizontal heading/divider and subheaders. Select a line to
edit its X placement, length, Y placement within the remaining available
height, width, motif, repeats, mark/gap, endpoint, glow or resolved color
snapshot (Frame follows the existing frame ink). Removing the last line
restores the existing v2 or v3 record; resetting all Format remains explicit.
Format v4 strictly admits the bounded vertical list and optional existing
subheaders, without changing immutable v2/v3 Form receipts. The Canvas and
2D Apply Form share the line renderer and actual outer/negative alpha mask;
Shape-only does not include decorations. 3D relief remains a material and
geometry preview, not a Format engraving or line projection.
