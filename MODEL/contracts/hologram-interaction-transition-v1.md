# Hologram interaction transition // ActionButton local witness

Interaction is a separate authoring dimension from a time-track animation. A
state table specifies the destination glow color and opacity; a directed edge
table specifies duration and easing. The normal Machine/Universal state model
still decides hover, press, selection, availability and action dispatch. This
pilot animates only the opt-in ActionButton sampled artwork glow.

- Scope `action-button`, exact stable target ID; schema v1 validates three
  state targets (idle, hover, press), four edges (hover-enter, hover-leave, press,
  release), six-digit RGB, opacity 0–1, integer duration 0–5000 ms, and four
  named easing values. Unknown fields, unsupported scope/effect and malformed
  values are refused.
- `ActionButtonEventFx.applyTransition(recipe)` explicitly admits the local
  target. `clearTransition()` removes the animation independently. Existing
  `clear()` clears both old event assignments and transitions.
- Press takes precedence over hover; release returns to actual hover or idle.
  On a new interaction during motion, retarget from the current rendered color
  and alpha, not the nominal starting state. Zero duration is immediate.
- Eligibility matches the existing non-destructive, non-plastic artwork-glow
  owner boundary. On ineligibility, stop animation and let the normal owner
  render; reentry settles to current state. A transition owns glow while
  admitted; existing semantic sound assignments remain independent.
- `CreationStationInteractionPane` is a self-contained local authoring
  specimen. Its real ActionButton triggers its own adapter and uses existing
  Post Apollo controls. It neither registers global event interception nor
  stores interaction histories. No binding to the user's desktop, host state,
  global defaults, arbitrary target, or separate timeline clock.
- Follow-on work: mount the sixth FX Interaction category, persist named recipe
  data through the existing Archive owner when its schema has explicit
  admission, integrate verified targets through Director's explicit Apply,
  expose Toggle only for an actual toggle owner, and generalize other planes
  (frame/submenu geometry, sound, animation tracks) when their verification
  contracts exist. No out-of-scope save/apply claims.

Native test exercises actual pointer hover/exit and interrupted reversal,
press/release, renderer alpha/color, named control edits and other-button
isolation; existing instantaneous event binding regression remains green.
