# Projector — widget-local configuration contract (development design)

This is the operator-approved architecture, not an enabled remote controller or a
replacement for Hologram's global appearance. The first delivery is a pure
proposal/session contract and tests; no widget is enrolled as configurable,
no ports or controls are mounted, no settings are written.

## Ownership and surfaces

- **Projector / Remote:** fast point/select (including an Atlas row), edit
  compatible controls, multi-select, inspect per-target result. It owns only
  transient selection, configuration session and presentation. Pointing at
  a widget is not permission to change it.
- **Prism / Atlas:** use the existing shell `SpatialWidgetRegistry` and exact
  registration instance, not a second widget list. `SpatialWidgetRegistration`
  beside each owner provides discovery. Requested/observed geometry and
  native receipts remain spatial evidence, never control authority. Guide and
  static Locations remain navigation. Hidden or ambiguous targets cannot be
  guessed from title, coordinates or namespace; expose unavailable.
- **Light:** the Projector's existing Light mode is the candidate presentation
  for local configuration. This document establishes its boundary, not an
  implemented Light editor. It can display only the exact capability contract
  returned by an enrolled owner. Projector's Hologram mode remains global
  appearance; Creation Station authors appearance using Hologram's existing
  immutable palette/look archive. Global theme activation is a different
  transaction; widget-local configuration must not activate or overwrite it.
- **Widget owner:** authoritative settings, schema, constraints, availability,
  preview effect, persistent write, receipt, and rollback. Reuse the widget's
  existing settings mutation boundary. No new generic preferences database,
  direct QML property writer, shell command, or SwayPX execution authority.
- **Cord:** an optional physical session presentation, sharing canonical cord
  endpoints, rendering, drag and seating/custody grammar; never an audio,
  network or execution route just because it is a cord. A confirmed compatible
  config-port connection selects a session and allows temporary preview.
  Remote selection can open that same session without a cord. No new privileged
  compositor binding. Port kind explicitly distinguishes configuration from
  media/data/audio. Unplug ends preview; it does not Apply.

## Capability and representational compatibility

Each future mounted owner declares an exact versioned capability descriptor:
widget ID, registration/lifetime, owner identity, owner revision, capability ID
and revision, semantic ID/version, value type/unit/domain, supported
representation adapter identities, read/preview/apply/rollback admission and
current availability. An owner validates every accepted value and returns an
owner-specific readback and revision. The descriptor is not a grant; real
owner admission, user authority and readiness remain mandatory.

A slider and step buttons can present one continuous/quantized level **only**
if their respective owner adapters explicitly declare identical value semantics
and supported domain. A generic percentage, label, visual resemblance or
matching QML property is not sufficient. No implicit scaling, rounding,
units conversion, invented interpolation, or common action coercion. An
adapter may offer a declared canonical level domain with discrete permitted
values; the batch UI intersects exact descriptors and adapters. Initial
contract accepts only identical canonical domains (conservative refusal);
future declared domain intersections need independent tests. Weather's
special controls keep their specific owner, units and behavior; a Weather
setting does not become a universal slider. Read-only or unavailable
capabilities are not writable; empty intersection is shown, not guessed.
Sensitive/sign-in/security, device actuation and spatial movement remain
separate protected owner scopes and are not admitted by this slice.

## Session, Apply and persistence

1. Remote selection or seated configuration cord establishes an exact session
   with owner/lifetime/revision receipts per selected target. Multi-select is
   bounded by compatible declared controls; show mixed readback, never select
   a value on behalf of the user. Explicit edits stage a temporary value.
2. Preview is reversible, owner-specific and separate from durable values. If
   the owner cannot guarantee this distinction it can decline preview;
   no fake success or direct property mutation. A target can refuse stale or
   unsupported preview, and the UI labels that target.
3. Apply is **explicit**, while the exact session and all relevant targets
   remain connected/admitted. It freezes the target set, adapter, expected
   revision, value and unique request identity. Each owner rechecks lifetime,
   source revision, schema and authority under its own write boundary before
   committing. The UI may show "pending"; only the actual owner receipt proves
   accepted persistent setting. A batch is not a distributed atomic transaction:
   show each accepted/refused/stale/unknown outcome. Never retry an unknown
   result automatically or fall back; reconcile via the owner with exact
   correlation. An in-flight accepted durable change is not rolled back by
   unplugging; an unapplied preview is discarded. Stale target/session
   requires explicit re-selection and current readback.
4. Disconnect/unplug removes only the ephemeral preview and target binding.
   Previously applied settings persist. Owner invalidation/remount, schema
   change, ambiguous selection, loss of authority or close retires old preview
   and invalidates the session. Replacement owner cannot inherit the prior
   session. Pending results can still be reconciled by exact request identity,
   without reviving a disconnected preview. No auto-apply on connect, drag,
   card load, selection, close or unplug.
5. Explicit rollback is an owner-authorized new request with exact pre-Apply
   value, receipt/current revision; it is not an implicit undo of later edits.
   Preserve already accepted members of a partially failed batch unless the
   user explicitly requests rollback and each owner admits it.

## Configuration cards

A reusable card is a versioned **intent/preset**, not a widget settings store,
credential, permission or live binding. It contains its own stable identity,
revision, human title, provenance and creator/source kind; exact semantic
contract(s), canonical values, relevant representation adapter compatibility
and scope (widget-specific or explicitly compatible family), exclusions.
A live mount or prior request must not be stored as reusable authority. A
widget-specific card binds to the stable eligible widget ID/type, never a
historical lifetime; a compatible-family card requires fresh exact admission
for each target. Card load stages values only when current capabilities match.
Unknown schema/incompatible targets are listed and refused rather than
silently dropped. Saving a card does not Apply, and applying a card still
requires explicit current-session Apply and each target's persistent owner.
Card deletion does not revert widget settings. Hologram's existing immutable
profile/archive infrastructure is the preferred candidate for typed card
persistence after its owner explicitly admits a separate configuration-card
domain. This contract adds no disk format or store; don't shoehorn cards into
global themes or the current appearance archive.

## Qualification order

- Pure policy first: exact target identity/revisions, conservative compatible
  intersection, immutable request construction, disconnect retirement and
  receipt correlation. No real controls/preview/write.
- Enroll one actual ordinary, non-protected settings owner: prove valid
  preview, explicit Apply, disconnect discard, accepted settings persist
  across fresh process; direct owner UI edits stale the request. Native
  pointer/keyboard tests and isolated owner filesystem (never user desktop).
- Prove heterogeneous declared level adapters and mixed batch readback,
  refused/stale/unknown per-target outcomes and explicit rollback. Then add
  remote point selection and configuration cord using the same session,
  no independent write path. Verify remount/port reuse and unplug mid-Apply.
- Admit cards through existing archive owner, verify exact durable revisions,
  fresh reconnection and explicit Apply separately. Expand widget contracts
  individually; global appearance and Tesseract/Stage Director/SwayPX
  authority remain unchanged.

The pure `services/projector/WidgetConfigurationPolicy.js` contract is a
conservative candidate only. Its descriptor inputs are synthetic until owners
are enrolled and its results are intent, not execution receipts.
