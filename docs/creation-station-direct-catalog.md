# Creation Station / catalog interaction

Click a source or saved authoring row to load it into the current local editor
immediately when the current draft is clean. This covers Palette, Forms,
Materials, saved Typography, saved Animation and editable Library Color/Look
entries. It does not activate a theme, apply a texture, start an animation,
or load a protected/runtime Loadout. The latter retains its separate explicit
Inspect/Edit workflow.

A dirty draft (or pending owner, protected bound editor, gesture, motion, or
unsaved title) is never silently discarded. Selecting a different catalog row
can identify the desired target while the draft remains intact; the editor
shows the refusal and retains its explicit Discard or Discard & Load
workflow. Existing Load is an optional fallback, not a required second click.

For composable catalogs, Add/Combine still uses the existing bounded owner.
With a clean draft, press Add/Combine to choose the next source without
replacing the current material/palette/form; click the intended source row
to combine it. Cancel leaves the draft unchanged. If a dirty draft already
has a different target selected, its explicit Add/Combine can use that
target. Save, Save As, and immutable owner receipts remain unchanged.
