# Hologram composed widget-look Archive // authoring only

The existing Hologram local revision owner now admits a separate
`authoring-look` domain, not an active appearance. First explicit composed
Save upgrades catalog state to format 4. Formats 1–3 remain readable; named
color/authoring metadata and active/previous appearance receipts are preserved.

Library → Archive → Widget Looks: load the immutable Original shared widget
look from Workshop, edit supported controls, then use a human name and Save
As. Exact same loaded name revises its immutable history; another name creates
a separate identity. The owner validates the original root + coverage,
captures base Canvas **preview** dimensions/corners (not window placement),
canonical palette roles, exact font request/style and preview-only font glow,
actual bounded texture v2 snapshot (including disabled retained recipe), and
the original read-only steady halo/hash. Positive/negative/extra shapes,
Format overrides, custom/source swatches and unsupported event effects are
refused or explicitly outside this schema; never silently discard them.

A composed revision references an exact Hologram colors revision. Unchanged
canonical colors reuse the immutable Original seed; identical colors from an
exact loaded look reuse that immutable revision; a changed palette is
published as a reserved look palette package. These internal palette records
are not duplicate ordinary user swatches or active appearance candidates.
One owner lock and one state compare-and-swap admit both immutable blobs
together. An interruption before state replacement admits neither; explicit
retry may reuse only exact already-written payload bytes. Human names are unique within their collection (the same title in Colors and
Widget Looks is valid). Name uniqueness and source/current-state checks are the existing owner's, not client-created
filesystem names. Prior revision bytes stay intact.

Read-only catalog returns actual validated look + palette receipts separately
from ordinary color presets. Load uses the existing palette draft and actual
Canvas/Font/Texture owners, restores the exact supported state, and exposes
font availability fallback truthfully. Save acknowledgement only replaces the
submitted draft if it did not change while writing. Original reset does not
alter archived revisions or active appearance. No global Apply, installation,
mutation of the operator's data in tests, or theme activation is authorized.
