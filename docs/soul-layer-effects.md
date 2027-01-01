# Soul // nondestructive layer appearance v4

P6 Layer Style retains the existing Color / Edge and Shadow / Glow tabs.
The additional Layer FX tab exposes editable Layer Color, Tone and Watercolor
Edge settings. Outline has an independent Anti-Aliasing checkbox. All are
draft controls until Apply; cancel leaves the exact original recipe unchanged.
Prior v1–v3 recipes remain valid with exactly their old appearance; users
only receive a v4 recipe when editing these new parameters.

- **Layer Color** maps Rec.709 display-encoded luminance from selected
  dark to selected light RGB ink, keeping the original pixel alpha.
- **Tone** uses the existing logical document-space circle/square/diamond
  screen, spacing, size, angle, absolute origin and chosen pigment. Ordinary
  artwork luminance and source coverage are the input density; white or
  transparent material produces no ink. This is not destructive rasterization.
  Dedicated coverage/halftone layers already own their screen recipe; the
  ordinary Tone flag cannot apply a second screen to those layers.
- **Watercolor Edge** darkens pigment inward from the alpha boundary,
  based on the difference between original alpha and a finite-support
  local blur. Width is 1–32 document pixels; strength is 0–100.
  Interior pigment and exact original coverage remain unchanged, so it does
  not add a dark outer ring or opaque background.
- **Outline Anti-Aliasing** retains the existing coverage ramp by default.
  Disabled AA uses a crisp Euclidean distance threshold, preserving source
  coverage. Original radius and opacity behavior are otherwise unchanged.

Watercolor pigment feeds Tone density, then Layer Color maps the visible ink.
Existing Color Overlay, Fill, Outline and shadow/glow composition follows
the derived pigment. The one existing artwork renderer handles view,
thumbnails, actual composite eyedropper, export and timelapse. Raw
isolated edit sampling ignores all presentation effects. Tile padding
includes finite support for watercolor and outline, while Tone is anchored
in absolute document coordinates. Bounded viewport buffers remain capped;
full document source storage is not duplicated or altered. Effects are
computed only on existing paint invalidation, not a new timer. The derived
pixel painter retains the project's bounded native Canvas run rendering;
large photographic-layer realtime throughput has not been benchmarked.

Versioned whole-recipe undo, copy/paste, cold archive readback and timelapse
retain exact parameters, and validation rejects invalid tuples/second Tone
screens. Native Qt 6.11.2 offscreen software and RHI tests mount actual
document, popup, pointer, shared Canvas renderer, eyedropper sampler,
export and reopened document. Both backends passed. Existing v1–v3
archive, outline and journal regressions plus v4 strict archive/journal
roundtrip passed locally.
