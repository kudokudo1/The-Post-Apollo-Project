# Post-Apollo visual-language recipes (first additive pass)

This is the Post-Apollo **technical effects and implementation recipe contract** for the first visual-effect components, including operator-approved numerical recipes and context-specific exceptions. [Syntagma's icon and symbol grammar](https://github.com/kudokudo1/Meta-Apollo-Logos-How-I-Think/blob/main/OPERATE/POST-APOLLO-ICON-GRAMMAR.md) governs shared semantic meaning; this project owns its QML effects, measured behavior, and local technical recipes. The two documents are complementary, not competing rule authorities.

The dated follow-through sections record historical corrections and verification boundaries. Do not treat superseded techniques as current requirements or source-only checks as visual/runtime acceptance.

It is not a directive to replace all QML shadows or normalize every widget.

| Component | Responsibility | Canonical starting point |
| --- | --- | --- |
| `HaloGlow` | Unopinionated rectangular shadow renderer | Caller defines role and stacking |
| `ModeButtonCloseHalo` | Ordinary mode-button rear perimeter | AppControl: spread 3, active opacity .50, z -1 |
| `ModeButtonWideHalo` | Mode-button **front** wash | AppControl: spread 10, active opacity .09, z +1 |
| `ActionButtonHalo` | Ordinary action-button rear perimeter | Shared ActionButton's state colors/opacities |
| `ChassisGlow` | Window/menu chassis exterior | **Git**: spread 6/.21 and 12/.05 |
| `TextHashGlow` | Sampled text/icon halo, teardown-safe | radius 10, samples 9, opacity .84 |
| `QuietText` | Low-priority supporting/diagnostic text | white at opacity .42, no default glow |
| `SecondaryText` | Supporting readable text | white at opacity .68, no default glow |
| `VisualLanguage` | Shared approved numerical defaults | All above |

## Non-negotiable distinctions

- **Magenta foreground text or icon always glows magenta.** Halo, border,
  chassis, and fill colors are independent; an orange perimeter stays orange.
- **ModeButtonWideHalo belongs in front** of the mode-button face; close halo
  belongs behind. Keep them as *two direct children* of the button. Placing
  both inside one nested Item changes their stacking relationship.
- **Git's chassis numbers are the default.** This does not mandate Git's
  action hover behavior, which must ultimately follow AppControl.
- **AppControl is the model for mode icon/name hierarchy.** The icon carries
  strong state color and glow; the supporting name can stay dim white.
- The **CPU++ 90 ms scale response** is an acceptable optional behavior.
- **Text importance and control availability are separate axes.** QuietText
  is not a synonym for disabled. Existing ActionButton layered availability
  controls remain authoritative until intentionally consolidated.
- Red can represent error, criticality, danger, destructive action, extreme
  telemetry, complex/risky graph topology, and established brand identities.
  Do not reclassify existing red graphs as errors merely because they are red.
- The dark, busy desktop is a valid intended environment. Do not force
  opaque rectangles behind every quiet label; record light-background
  dependencies rather than treating every failure as a design defect.
- `SafeDropShadow` protects sampled-source lifetimes. Use it for new
  source-attached text/icon effects. Do not replace it with unguarded
  `layer.effect: DropShadow` during cleanup.

## Two-light material model // operator direction (2026-12-25)

The primary light is strong, broad and face-on, as if the monitor itself
illuminates the instrument. A weaker directional secondary light shines from
off-screen above and to the right. The secondary light provides material
depth, grazing reflections and directional cast shadows; it must not replace
the frontal exposure or make ordinary labels illegible.

For recesses, the near wall takes a crisp dark inward edge while the opposite
outside lip catches a narrower light highlight. Fade the two catches into
the untouched chassis rather than drawing a complete bright circular stroke.
For rotating hardware, scene lighting remains in room coordinates while
authored labels and the moving material rotate. Do not repaint or recolor
the original media artwork to fake the light.

The PX9 disc and two finger recesses are the initial bounded application.
Other instruments remain unchanged pending their own material and geometry
review, and verified signal/interaction state remains independent of lighting.

## Red action face // operator decision (2026-11-26)

For ordinary filled red-accent `ActionButton` controls, the default face
is independent of the Close × recipe:

| State | Fill | Foreground | Border / glow |
| --- | --- | --- | --- |
| Idle | Black | White | Red |
| Hover / keyboard focus | Yellow | White | Red |
| Press | Existing pressed recipe | Existing pressed recipe | Existing pressed recipe |
| Selected / held open | Black | Red | Red, stronger selected glow |

The selected state is supplied by the owner of the actual open surface;
a one-shot action does not latch selected. The open state uses the existing
selected glow intensity (content 1.0, soft .70, wide .32) versus idle
(.35, .48, .22). Close × keeps its separate red glyph and original
interaction colors. Normal-face selectors and explicitly specialized
recipes keep their own contracts. This changes presentation defaults,
not action authority, click signals, or execution.

## Burn // deliberate feedback and exact owner receipt

Ordinary Burn uses a first deliberate left click to arm the exact eligible
target and a separate second left click to commit. A single right click uses
the same exact preflight and commits immediately only where the owner admits
it; legacy or separately protected targets do not acquire shortcut authority.
Arming is not a deletion receipt. The existing multi-color flame and rear rim
rise visibly over 720 ms; reduced-motion uses the stationary state.

After the commit, the existing Ash and load-face visual clocks run at half
speed. The actual owner runs immediately and only its verified result may
show success. A confirmed success retains its non-actionable visual for
about 3.7 seconds, even if the source row has already disappeared; a detached
receipt visual contains only geometry and may not activate another row.
The underlying owner record, revision, outcome and actual progress are never
delayed, invented or replaced by the presentation. Reduced-motion shortens
the stationary completion cue. Close or cancellation never fabricates a burn.

## Checkbox // checked star

The shared checkbox indicator is a sharp concave four-point star. Unchecked
uses a hollow white face; checked fills the entire star with
`Colors.magenta` (#C74EC7). A deliberately supplied category ink may override
that default. The star face has no black contrast outline or backing,
including on hovered/selected actions. Label ink, hit targets, available/disabled logic and model-owned
checked state remain independent. `ApolloCheckBox`, `StarCheckModeButton` and
the Soul menu command row share `StarCheckIndicator`. This is not the
Anti-Aliasing/Soft Edge checkmark, solar picker, Favorite star or five-point
scrollbar artwork.

## Shared button content illumination // operator decision 2026-11-26

Modules define the upper reference energy and remain untouched. Their
custom layered effects (music, network, workspaces, volume, weather,
Apollo Hub and others) must not be flattened into generic button halos.
Forest's authored multi-color artwork is likewise preserved.

| Family | Idle | Hover | Pressed | Selected/open |
| --- | ---: | ---: | ---: | ---: |
| Modules (reference, unchanged) | .75 | .95 | 1.00 | 1.00 |
| Main mode primary | .45 | .75 | .95 | 1.00 |
| ActionButton | .35 | .65 | .85 | 1.00 |

The shared action and mode primary opacity values live in VisualLanguage.
Keyboard preview follows hover. The pressed-to-resting/open luminosity
change IS the flash: no timer, blackout, new color or extra release state.
The owner's actual selected/open state controls sustained illumination.
Existing press colors, pointer signals, confirmation and execution rules
remain unchanged. Close X retains its explicit original recipe.

Preserve the intentional undersampled/hash-like texture. ActionButton
retains radius 7 / samples 7; ModeButton retains its original geometry
including caption 5 / 7. Standalone TextHashGlow retains 10 / 9 / .84.
No module geometry or opacity changes. Supporting mode captions retain
their original .06/.10 glow and quiet foreground treatment pending visual
review. Perimeter and chassis recipes remain independent. Explicit
specialized bindings still take precedence; missing or custom effects
require an audit, not blanket replacement. These are starting values
for operator visual tuning, not pixel-certified results.

## Default sampled-glow alignment // ActionButton rollout (2026-10-22)

**Owner:** Post-Apollo shared controls. **Status:** first implementation stage;
ModeButton and DockButton defaults require separate source and live verification.

- Standard `ActionButton` label glow follows the actual anchored label's local
  coordinates by default (`trackLabelGlowLocally: true`). Size and source
  are bound to the same item; text changes, resize, and selection must not
  create a detached second glyph silhouette.
- The automatic local path is **only** for the built-in label directly owned
  by the content host. Custom `contentGlowSource` items retain the previous
  cross-parent `mapToItem` fallback. Explicit `false` is a temporary
  compatibility exception, not the expected setting for new buttons.
- Keep a sampled effect **outside the item it samples** (no ancestor/self
  sampling), preserve source window teardown disconnection in
  `SafeDropShadow`, and leave foreground, halo layering, radius, samples,
  opacity, hover/pressed states, geometry, and action routing unchanged.
- `ModeButton`'s Grid layout and independent halo plane, `DockButton`'s
  multi-part artwork, and the documented Wi-Fi source-local
  `layer.effect` repair are **not implicitly migrated** by this stage.
  Specialized composites require their own geometry and lifetime audit.
- Test label changes, hover/selected states, resizing, hidden/unavailable
  states, reparenting and teardown; use static contracts as architecture
  checks, not proof of actual Wayland/Qt/NVIDIA pixels. Live visual acceptance
  remains an explicit boundary.

**Provenance:** operator-reported duplicate glyphs corrected on AppControl
KILL, CPU++, GitHub Projects ARCHIVE, Apollo Hub, and Finance New Draft;
shared `ActionButton` reactive label tracking was already piloted
successfully on individual buttons. This rollout removes the need to remember
the per-button opt-in for ordinary labels.

## Green-family semantic recipes (operator decision 003)

**Green is a two-token family, not three separate hex colors.**

- **Omnitrix** is `Colors.omnitrix` (`#00F782`), the brighter primary green.
- **Sub-Omnitrix** is `Colors.green` (`#9ECE6A`), the original palette
  green and quieter alternate. It helps prevent too many competing strong
  green elements in a dense area.
- Pairings and layered glows are **rendering treatments**, not newly
  invented palette tokens. The relationship is analogous to yellow/orange
  and dark/black: related colors with distinct responsibilities.

The operator established these **three semantic recipes**:

| Identity / role | Base / foreground identity | Glow identity | Intended use |
| --- | --- | --- | --- |
| **Audio / systems** | Omnitrix (`Colors.omnitrix`) | Omnitrix (`Colors.omnitrix`) | Microphones, audio, mute/volume, sound, hardware, system and screen/window controls where the role fits |
| **AI / automation** | Sub-Omnitrix (`Colors.green`) | Sub-Omnitrix (`Colors.green`) | AI and automated operations; relevant Git automation controls |
| **Yes / confirmation** | Sub-Omnitrix (`Colors.green`) | Omnitrix (`Colors.omnitrix`) | Explicit affirmative and confirmation controls: related to the other greens, but more energized and visually distinct |

**Composition and interaction are separate axes.** These pairings describe
the control's green-family identity, not mandatory colors for every border,
fill, pressed face, selection ring, or adjacent decoration.

- A specialized green control can **retain its chosen green-family
  foreground/border/glow through hover or selection** while using a
  **yellow selection fill**. A selected control does not automatically
  need an orange glow; orange/magenta generic state transitions are defaults,
  not compulsory replacements for specialized identity.
- Contrasting magenta borders/glows and other purposeful multicolor
  effects remain permitted. Pressed states may have their own treatment.
  Respect intentional front/rear halo stacking, transparent positioning
  geometry, and multiple layered glows.
- Sub-Omnitrix may be used with a weak self-colored glow or without a strong
  Omnitrix halo where visual density requires restraint.
- `TextHashGlow`'s existing **green foreground -> Omnitrix glow** pairing
  remains a useful *default* (especially for confirmation). To express an
  AI/automation **green -> green** text glow, the consumer must explicitly
  request `preferredGlowColor: Colors.green`; do not globally change the
  default or erase the component's separate magenta-foreground invariant.

**Rollout / scope boundaries:**

- This section establishes **target semantic vocabulary**, not a bulk
  recoloring order or a claim that current widgets already conform.
- Preserve existing audio/systems/screen controls while documenting and
  reviewing exceptions; the operator chose Omnitrix/Omnitrix in part to
  avoid unnecessarily rebuilding that established family.
- **Git is not synonymous with AI.** Existing green Git accents also express
  staging, constructive actions, healthy state, and ordinary color variety.
  Classify the actual action before assigning a recipe; do not interpret
  every green Git occurrence as AI or every green confirmation as automation.
- Existing mixed-green AppControl mute appearances, green specialty sliders,
  and intentional magenta contrast should not be auto-recolored just because
  they differ from the default recipe. Keep source evidence and seek operator
  acceptance before changing those treatments.
- **Third-party / outside-theme greens**, including the existing Oasis
  Neovim palette, remain untouched until the operator explicitly chooses
  to unify them.
- No new QML component or palette hex is mandated by these rules. Runtime
  verification and owner coordination are required for future migrations.

## Consumer contract

Use `ModeButtonCloseHalo` and `ModeButtonWideHalo` directly inside each
mode-button Rectangle. They inherit that Rectangle's size automatically via
`anchors.fill: parent`. Supply `selected`, `hovered`, `pressed`, and
`keyboardSelected` from the existing widget; do not let a glow own input
or navigation logic.

Use `TextHashGlow` next to the exact text/icon item and supply
`safeSource` plus `foregroundColor: source.color`. It automatically
resolves white to cyan, yellow to orange, green to Omnitrix, and
magenta **always** to magenta. Other pairings may be configured unless
the foreground is magenta.

Use `ChassisGlow` behind an actual frame geometry. It does not supply
window policy, panel opacity, keyboard focus, borders, or content layout.
Existing `WindowPanelFrame` can later adopt these tokens through a
dedicated, tested migration. Its current per-widget overrides are untouched.

Use `QuietText` and `SecondaryText` only when those semantic roles
are appropriate. Do not convert a product/app identity or consequential
action description to QuietText simply because it was gray before.

## Sub Mode keyboard ownership (source-verified 2026-10-12 EDT)

**Sub Mode navigation is not the same as Main Mode navigation.** The visual
button/halo components must preserve each host menu's existing key handling.
The full AppControl / Git shortcut map, selector-family coverage,
focus-routing caveats and Git Local differences are recorded in
[Sub Mode keyboard-navigation contract](../../docs/sub-mode-keyboard-contract.md).

- **AppControl:** `Shift + Left/Right` moves the top Sub Mode/filter;
  `Ctrl + Left/Right` moves the bottom launch/filter Sub Mode. Thermal
  separately supports contextual `Ctrl + Tab` for Thermal/Fans.
- **Git/GitHub:** `Shift + Left/Right` (also Up/Down) chooses the Git Local
  or GitHub Remote **main page**. Within **GitHub**, `Alt + Left/Right`
  (also Up/Down) cycles the bottom-mode pages. **Git Local** uses
  `Alt + Left` for Back when history exists; its nested Sub Mode selectors
  do not have an equivalent global cycle key in the audited source.
- These are **existing source bindings**, not a proposed universal shortcut
  scheme or a claim of on-device testing. Do not rewrite them to match the
  reusable Main Mode `ModeButton` component.

## Controlled rollout

1. Add these components, templates, and static contracts without changing
   any existing widget or shared component implementation.
2. After reviewing runtime examples, pilot selected **mode-button** halo
   instances and compare renderings/screenshots before broader rollout.
3. Reconcile Git's **ordinary action** behaviors separately from its
   loading/progress and keyboard-selection features.
4. Later audit other compatible effect/quiet-text variants, retain
   specialized recipes, and delete redundant ones only after parity checks.

Do not automatically homogenize graph rendering, branded icons, special
state treatments, notification backing surfaces, or error salience.

## CPU++ main-mode pilot (review before wider adoption)

The pilot changes **only** the four (data-driven) CPU++ main mode buttons in
`widgets/CpuPlusW.qml`:

- The two local mode halos become `ModeButtonCloseHalo` and
  `ModeButtonWideHalo`, following AppControl's close-behind/wide-front rule.
- The Gohu icon uses `TextHashGlow` with AppControl's idle/hover/selected
  radius, samples and intensity. The specialized thermal icon keeps its
  distinct four-glyph construction but now glows magenta when selected.
- The small mode name uses `QuietText` and AppControl's subdued white
  priority (0.34 idle, 0.48 active, 0.42 pressed). Its faint white glow is
  configured independently.
- CPU++'s original **90ms scaling**, hover/selection/press fill and border,
  blinking faces, click callbacks and mode switching are unchanged.
- **All other CPU++ controls, shared instrument bodies and chassis remain
  untouched.** The chassis still uses its prior stronger glow until its own
  separately approved rollout.

Expected visible difference: a more prominent selected icon, much quieter
mode name, subtle front-facing wash, and no idle mode-box perimeter glow.
Screenshots are required before treating this pilot as visually approved.

## Dock / module grammar — approved 2026-10-11

Dock-only recipe; **not** the main-mode, action-button, or window-chassis recipe.
Git is the overall construction/stacking reference, AppLauncher the ordinary
interaction-color reference, and Wi-Fi the preferred outer **numerical**
reference. Normal dock idle color is cyan (`Colors.cyan`, `#55CFCA`), NOT
palette blue. Default glow identity: cyan idle, orange hover, magenta
pressed/open. Open overrides pressed/hover; yellow open fill remains.
**Operator reaffirmation, 2026-10-11:** This open-magenta priority is
**intentional for specialized modules too**, including Git, Hospital, and
Sessions. The shared `DockButton.openGlowColor` wins over their distinctive
idle/hover/pressed identities while the control is open; do not classify that
as a regression or remove it during color normalization.

| State | Rear halo (spread 3, z -1) | Front wash (spread 10, z +1) | Content opacity |
| --- | ---: | ---: | ---: |
| Idle | 0.40 | 0.07 | 0.75 |
| Hover | 0.50 | 0.09 | 0.95 |
| Pressed | 0.60 | 0.12 | 1.00 |
| Open | 0.86 | 0.22 | 1.00 |

**Content sample geometry:** radius 14 / 15 samples in all states as a
*provisional*, deliberately undersampled/hash-like starting point.
`DockButton.contentGlowRadius` and `DockButton.contentGlowSamples` are
read-only resolved state values for every sampled dock cluster. Modules
with independent effects should bind these rather than duplicate constants. The
operator must see the real Qt renderer before choosing final sample values;
do not smooth the effect automatically. Content glows build in opacity with
interaction. The legacy Wi-Fi inverted icon opacity (1/.8/.6) was **not**
the model. Nurse 3A's PR #185 now aligns Wi-Fi's icon, SSID, signal percentage
and speed to DockButton's shared content intensity (0.75/0.95/1.00) while
preserving their distinct effects, layout and signal-sensitive colors.
This change remains **source-level / awaiting live Qt visual review**, not
an operator-certified rendering.

**Source/cluster ownership:** attach one independent glow to each meaningful
artwork/label/readout cluster, not a single effect over unrelated module
contents. Wi-Fi independently glows icon, SSID, signal percentage, and speed;
Clock and Volume have independent source-attached effects. One coherent
compound mark can remain one cluster. Independent external sampled effects normally use `SafeDropShadow`,
separate from the chassis rear/front effects. Where an existing source-local
`layer.effect` is deliberately retained to prevent duplicate/misaligned
rendering, change only shadow `color` alpha rather than the composited layer
`opacity`.
Isolated sources may reduce glyph effect-stacking issues, but this is not
yet a verified Qt bug workaround.

**State-responsive structural glyphs with contextual glow:** %, :, ornamental
slash/separator, stars, heartbeats and parentheses are normally white, but
**white is not an unconditional override**. They follow the owning module's
foreground state, including turning **magenta foreground and magenta glow
when the dock is open**, just like other glyphs. Bind structural spans to
the dock's effective `foregroundColor` (or an equivalent explicitly
state-aware color expression), not permanently to `Colors.white`.
The surrounding cluster glow follows the module's actual state and semantic
identity; the shared `DockButton` open-magenta override takes priority.
This does **not** invent an open state for modules such as Clock, Calendar,
Bluetooth, Network or Volume that currently have none. Preserve intentional
non-open telemetry/status colors and unusual specialty effects.
Decorative display separators ordinarily prefer `//` instead of `/`;
do not mechanically replace functional single slashes in paths, URLs,
code, math or meaningful separators. Retain single-text shaping and
cluster ownership when coloring mixed glyphs; live Qt visual verification
remains required.

**Special identities preserved:** Git keeps yellow perimeter/orange artwork,
Hospital magenta, Social Omnitrix green, Weather orange; Clock, Volume and
Network retain their telemetry/mode-dependent colors. How the specialty
colors evolve on hover/pressed remains an operator decision, not license to
invent a generic change. Power retains its historically distinct first
Quickshell implementation and numbers; Workspaces and Tray remain composite
families; Calendar is the intentionally rounded dock and planned central
convenience bay. MediaPlayer stays dormant/unmounted. No new open behavior,
menu wiring, or live reload is implied by this source-level normalization.


### Nurse 3A targeted follow-through (2026-10-11; source review)

- Tray retains its multi-item construction and item activation while its front
  wash and sampled icon opacity use the shared dock numbers. Its icon glow now
  uses `SafeDropShadow`, without collapsing its per-item source attachment.
- Workspaces retains the independently colored, dual-layer active workspace
  glow and per-workspace controls. Only compatible exterior/front and text
  glow opacity values align to the shared numeric recipe.
- Volume's numeric readout and white structural `%` are one coherent
  sampled text cluster, retaining the volume-level glow color. Launcher,
  Notifications, Calendar, Bluetooth and Git preserve complete compound marks
  in a **single centered text item** with styled foreground spans for structural
  stars/parentheses; fragmenting those marks into QML Rows caused observable
  alignment regressions after PR #185.
- Wi-Fi's legacy inverse icon opacity was subsequently normalized in
  PR #185 to shared rising content intensity for its four independent
  sampled clusters; their differing established radii and color semantics
  remain untouched for visual review. Power's historical parameters,
  media-dock mounting, and unreviewed control-family widgets remain out of scope.
- These source changes require operator review of actual Qt font shaping,
  adjacent fragment spacing, glyph glow intensity and sampled-source lifetime
  before being considered visually accepted.

### Nurse 3A icon-layout regression correction (2026-10-11; operator screenshot)

- PR #185's separate `Row` glyph fragments visibly displaced the decorative
  icons (especially Calendar, Bluetooth, Git, Notifications, Volume mute).
  Colorization must not change the original single-line centering, font
  fallback or baseline geometry. Prefer one anchored `GohuText`, `NotoText`
  or `Text` with `Text.StyledText` color spans for different foreground
  colors **within one semantic glyph cluster**.
- Muted Volume decorative stars `⊹˖` and ` ࣪ ˖ ` and all face parentheses
  remain white; the face body retains its semantic status color. Mute/unready
  glyph runs, the `%` suffix and the original two-source volume glow split
  are maintained without additional Row positioners.
- Static contracts protect against multi-Row splits, but runtime screenshots
  are still the final acceptance authority for styled-text shaping. No global
  Qt glow radius, open-magenta priority, Wi-Fi effect or control wiring changed.


### Nurse 3A state-dependent ornament correction (2026-10-11; operator directive)

- Previous instructions accidentally froze stars, parentheses and heartbeat
  marks to white even while their parent dock turned magenta on open. That
  interpretation is superseded: the **effective state foreground is the
  owner**. White is only the normal-state appearance, not an exemption from
  `DockButton.open`.
- AppLauncher, NotificationsHub, Git (cat parenthesis), and Hospital
  (heartbeat marks) now explicitly follow the shared foreground state.
  Calendar and Bluetooth bind their complete glyphs to their dock foreground
  for consistency but do not gain imaginary open behavior.
- A coherent mark still uses one glyph source and one cluster glow. This
  correction does not split glyph runs again or change existing sampled
  radius/opacity, Wi-Fi telemetry, mute semantics or color-role exceptions.


### Nurse 3A Wi-Fi sampled-glow rendering repair (2026-10-11; operator screenshots)

**Live evidence overrides the previous source-only claims.** The operator's
20:07 and 20:28 screenshots showed duplicated, displaced SSID/network text
after PRs #189 and #190. Their six free-floating `SafeDropShadow` effect
items sampled and repainted glyphs outside their original layout, resulting
in ghosting/misalignment even though source assertions were green. Those
**detached overlay implementations are superseded** and must not be treated
as the approved Wi-Fi visual construction.

Wi-Fi now restores the **original, position-stable** Qt `layer.effect:
DropShadow` pattern owned by the glyph itself (the original icon container,
SSID Text, signal percentage, and speed). The SSID's two separate structural
parentheses receive the same source-local pattern without introducing any new
RowLayout children or positioning. The original displayed glyphs, network
functions, signal-dependent colors, thresholds, and layout remain untouched.

**Glow energy is applied to the shadow color alpha**, calculated as
`root.networkGlowColor.a * networkDock.contentGlowOpacity`. Do not set the
composited layer effect's `opacity`: that can dim its source glyph as well.
The layer renders one source at its own original coordinates, avoiding the
duplicate displaced rendering of external effect copies. Canonical
`DockButton.contentGlowRadius` and `contentGlowSamples` are retained for
all six state-responsive glow treatments (14/15 by default). The separate
legacy Ethernet cyan pulse texture remains unchanged.

Source-local `layer.effect` owns its lifecycle as part of the source item;
the existing `SafeDropShadow` continues to be required when using **external
sampled effect items**, which are no longer used for Wi-Fi. This is a bounded
runtime-driven exception to the initial recommendation to use external
`SafeDropShadow` for all independent samples; it is not permission to migrate
the rest of the UI or flatten intentional multicolored layers.

Qt confirms that `DropShadow.color` controls the shadow's RGBA color and
supports semi-transparent colors. This correction is supported by that
renderer contract and restores the pre-regression layout structure. **The
operator must still compare the repaired version live** before visual
acceptance. CI tests must reject both detached `mapToItem` overlays and
interactive effect-level `opacity`, not merely count effects.


### Nurse 3A // Power confirmation-pair hover parity (2026-10-11)

- The **Power dock trigger** deliberately retains its historical glow opacity,
  spread, radius, samples, and absence of a closed-state front wash. This is
  not permission to apply generic DockButton numbers to the power menu.
- The separate **Reboot** and **Shutdown** confirmation buttons use the same
  visual structure. Their rear button-hover halo should use the same opacity
  (`0.55`) rather than Reboot's leftover `0.30`. Their distinct danger
  colors, independent confirmation actions, process commands, and keyboard
  controls remain untouched. This is a source-verified cosmetic correction;
  operator live review remains the visual acceptance gate.


### Nurse 3A // Tray activation parity (2026-10-11)

System-tray icon activation must call the provider item's `activate()` without
a locally invented open/selected state. The obsolete `clickTest` toggle was
referenced even though its property was disabled, potentially blocking actual
activation and producing a misleading magenta persistence. Removed only that
orphaned test-state dependency. The independently sampled tray icon glow,
hover/pressed colors and numeric values, tray item geometry, pointer button
distinction and provider actions remain unchanged. A real provider-backed
open state can be designed only after confirming the provider exposes it.
Workspaces' independent active/inactive two-layer artwork remains separate.


### Nurse 3A // Power confirmation keyboard isolation (2026-10-12 EDT)

Power's Reboot/Shutdown confirmation overlays previously left the normal
menu's keyboard handler active: `menuOpen` remained true, so arrow keys and
Enter could act on hidden Lock/Logout selections even though a confirmation
overlay was displayed. Escape set `menuOpen` false while a confirmation
flag stayed true, potentially leaving exclusive keyboard focus with no active
Escape handling. This is a source-verified UI/input isolation defect.

**When either confirmation overlay is visible:** handle keyboard input
*before* the main menu. Escape cancels both confirmation flags and restores
the normal menu; other keys are consumed, so Enter never silently confirms
power-off/reboot or triggers a hidden menu command. Visible mouse Cancel
and CONFIRM! buttons and all power subprocess commands stay unchanged.
Retain the existing Power-specific glow recipe and structural geometry.

This is a behavior safeguard with static test coverage. Live Quickshell
keyboard and mouse verification remains pending; do **not** claim operator
runtime acceptance on the basis of source-level CI.


### U9g // No accidental button wash after menu hide/reopen (2026-11-10)

**Status:** Operator-reported regression, implementation under review; live
desktop acceptance of this repair is pending. The existing operator-approved
visual states still apply: Favorites++ main/menu filters have black *inactive*
faces, yellow *selected/open* faces with magenta ink and border. Middle saved
item rows are black at rest, yellow/orange while genuinely hovered and
yellow/magenta while selected. Do **not** interpret "no accidental wash" as
"disable the intentional open or hover fill."

**Reproduction:** Open CPU++ → Favorites++, close it, then open again. Some
inactive buttons appeared to acquire the colored full-face "special button"
wash. The operator identified the earlier Clock → Angels repair as a precedent.
The image is evidence of the symptom, not proof of a particular Qt compositor
cause.

**Source precedent, confirmed by history:**
- `widgets/AngelActionButton.qml`, commits `b9ba97f` and `b2264a0`:
  paint the final Rectangle surface from a **deterministic semantic state**
  using an explicitly opaque color, not whichever hover/press/keyboard branch
  happens to be active when a menu reappears. Angels deliberately keep a
  *stable category wash* where specified and opt into yellow only for OPEN.
- Angel commit `12e129b`: `RectangularShadow` paints a colored filled
  rectangle, not merely a thin outline. Its interior can become visible as a
  wash under Qt list compositing; the Angel fix disabled `softGlowEnabled`
  and `wideGlowEnabled` while preserving source-local content glow.

**U9g Favorites++ implementation:**
- In `widgets/cpuplus/CpuPlusFavoritesHubPane.qml`, the top category icon
  and bottom menu-filter `ActionButton` instances now explicitly bind
  `color: filterOpen ? Colors.yellow : Colors.black` (both colors opaque).
  Semantic selection (`filterOpen`), not temporary hover/press or a remembered
  keyboard state, determines the **final surface paint** across hide/show.
- These filter instances disable the shared component's *broad filled*
  `softGlow` and `wideGlow`, retaining glyph `contentGlow` and adding only
  a **transparent, border-only magenta outline** for the selected state.
  The existing operator-approved inactive module-colored icons and borders
  and active magenta accents remain intact.
- Middle saved-entry rows retain their authored black idle, yellow/orange
  hover, yellow/magenta selected states. The full-area `RectangularShadow`
  was replaced with a transparent outline. Their two guarded glyph glows
  still operate on hover/selection. Selection continues to outrank hover.
- No storage, navigation, owner capability or menu opening behavior changed.

**Reusable technical rule for other menu/button regressions:**

1. Find the **actual final painted face** (`color`, and any alpha/layer
   effects), separately from `idleFillColor` / `hoverFillColor` defaults.
   Give it one deterministic, opaque binding to its intended semantic state.
   Preserve the documented visual-state exception for that widget.
2. Inspect all **broad-area `RectangularShadow`/wide halo layers**. They are
   filled tinted effects and can look like an accidental background after
   compositing, reparenting, scrolling or hide/show. Disable them on affected
   controls when the design requires an unwashed face. Use glyph-local glows
   and/or transparent outline strokes instead; don't globally disable valid
   broad halos on unrelated controls.
3. Distinguish a **genuine current hover** from an open/selected state:
   selection must persist through hover, while an unselected control must
   return to its authored idle fill when neither active condition holds.
4. Test **hide → show/reopen** in native QML, not merely initial construction
   or source-string inspection. Assert both an idle control's actual `color`
   and a selected control's actual `color` after the cycle, plus the absence
   of broad glows. Keep owner actions and saved state untouched.

**Verification boundary:** `tests/cpuplus/fixtures/CpuPlusFavoritesNative.qml`
performs a selector hide/show and checks actual idle/open filter RGB; the
`test_cpuplus_favorites_center.cjs` contracts reject broad shadows and
unwanted fill-state fallthrough. Exact-head CI and live operator review must
be recorded separately. Do not claim all GPUs/Wayland compositors are proven
from this fixture alone.

**Semantic rule owner:** [Syntagma OPERATE // Post-Apollo icon grammar](https://github.com/kudokudo1/Meta-Apollo-Logos-Syntagma/blob/main/OPERATE/POST-APOLLO-ICON-GRAMMAR.md).
Numerical QML implementation stays here, not copied into that grammar.


### Normal-face ActionButton profile (D3c) — historical, superseded below

D3c introduced a transparent outline-only perimeter to prevent a filled
RectangularShadow from washing the face on remount. It also forced every
normalFace fill to black. The latter behavior is superseded by the
operator-approved correction below.

### Wash-safe perimeter is independent of interaction state (2026-11-26)

Ordinary ActionButton defaults to black idle, yellow primary hover,
magenta press, and yellow selected/open with magenta ink/border. The
selected state belongs to the actual owner, not a click latch. Keyboard
preview follows hover; secondary pointer preview retains its existing
non-primary behavior. Release returns directly to the current semantic
state. Content illumination remains 35/65/85/100 with original radius
and samples. The wash-safe outline is a separate rendering policy:
`washSafePerimeter` defaults true for ordinary controls, including
legacy `normalFace: true` consumers, and suppresses broad filled shadow
layers. A transparent outline samples only its stroke, stays behind
the face, follows the existing perimeter color/strength and unloads
when hidden or unavailable. No forced-black interaction fill.

Operator correction (2026-12-31): ordinary red actions also default to
wash-safe perimeter; red semantic identity never opts into a broad filled
shadow. Deliberate wide/composite recipes retain their explicit opt-in and
state paints. The canonical X has its own explicit red HASH/Prism rim.
The shared ordinary opaque face is painted above rear illumination, following
DockButton's established face protection; molded/translucent and explicit
special-face designs keep their own renderer. Specialized callers can
explicitly opt out of the outline policy or override individual state colors.
Existing explicit no-glow bindings remain respected. Do not use the
wash policy to disable intentional hover/open fill, or add a timer.
Existing locally authored fill overrides (e.g. Favorites++) require
separate owner review. Modules and ModeButton composition are unchanged.
Verify both actual Rectangle color and effect visibility through
hover, press, release, selection, keyboard preview and hide/show/remount.
Offscreen state tests do not establish GPU pixel appearance.
