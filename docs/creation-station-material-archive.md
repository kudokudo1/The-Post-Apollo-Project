# Creation Station / authored Materials

The shared persistent Material catalog (Magick / Textures and Library /
Archive / Materials) uses the existing Hologram owner, not a second writer.
Factory recipes remain immutable. When the owner is available, row selection
is distinct from explicit Load, and edits are retained until Save or Discard.
A new editable Material has a visible draft row; Discard returns to the actual
previous loaded Material. The SD Save button with the same saved name creates
a new immutable revision; Save As clears the name for a new independent ID.
Name collisions within this collection or with factory recipes refuse.

Add combines the selected factory or saved Material's actual texture layers,
bounded by the existing four-layer recipe limit, with fresh layer IDs and
factory or immutable saved reference provenance. Source data is not mutated.
The current Material's selected layer and bounded local inspection state
(relief/light, water geometry and motion, caustic motion settings and phase)
are retained, but reopen never starts animation playback. Pause motion before
Save. Image imports remain session-only preview receipts; an imported preview
blocks Save rather than silently dropping it. Nothing here changes the active
appearance or applies a Material to an instrument.

Hologram state format 7 extends the existing exact format 6 catalogs with
at least one explicitly registered typed asset domain. Existing formats 1–6
are unchanged on read, and non-asset saves do not downgrade format 7. Generic
`publish-asset`, `save-asset` and `open-asset` dispatch through registered
contracts, bounded 16 KiB immutable packages, existing owner lock/CAS,
reference integrity and display-name rules. New registrations must provide
their own strict normalization; unknown domains are refused. Material
`authoring-material` uses exact existing texture v2 recipes (including Copper)
and a non-activating local inspection snapshot.
