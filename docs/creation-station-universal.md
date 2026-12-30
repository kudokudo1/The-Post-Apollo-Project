# Machine / Universal — live shared-component specimens

Creation Station's Machine / Universal lists six distinct control families.
This is the first local visual workshop; it does not replace any existing
control or perform a real widget action.

| Family | Actual shared source / reference | Editable here | Local interaction |
|---|---|---|---|
| X / Close | CrossCloseButton, ordinary managed header 34 × 32 | Width, component ratio | Count Close requests; never close window |
| Size | ResizeCubeButton, stock 34 × 32 | Width, component ratio | Left/right/wheel step, bounded specimen level; menu request local |
| Help / Soul | WidgetChrome's SoulButton at normal 32 × 32 | Width, square | Actual hover/pin behavior; no external help or tool |
| Mode Button | Compact text-only ModeButton rail, 78 × 28 minimum reference | Width | Toggle local selection |
| Trash | Trash dock shared DockButton, monochrome recycle glyph at 50 × 50 | Width, five paint planes for idle/hover/press | Toggle local Open visual only; never delete, restore or burn |
| Scrollbar | NeonScrollBar normal bar, handle width 7 | Handle width, physical rail accommodates it | Pointer/track scroll of local sample rows |

The selector is one compact shared ModeButton rail. Each preview uses the
actual component, not copied artwork/effect/input logic. The Close specimen uses the current ornamental U+0F12 cross from the actual managed WidgetChrome header, with the same standard action-face and perimeter flags, not the older multiplication-sign CloseButton. The reference
dimensions come from the shared constructors and normal managed/compact
consumer allocations; editing does not change their original defaults.
The preview controls adjust one pixel, with bounded values; Reset Reference
clears the override for the selected family only. Local states are retired
when leaving Universal. Action, Special and Actuators remain separate.

The immutable Original Widget Look v1 archive coverage remains unchanged:
Universal now has **actual current shared controls, editable local preview
only**, but these parameters are **not** admitted to the durable composed
appearance package. No card, global Apply, real window geometry, theme owner,
external help, protected operation or unrelated widget is changed. This is a
deliberate preview stage; adding capture and persistence requires explicit
versioned control-family schema admission with honest coverage. No guessed
Universal recipes are silently saved.

Qualification: actual CreationStationW, private Quickshell/Wayland session,
real pointer selection and component interaction, edit/reset, real local
scroll, rendered before/after pictures and unchanged owner geometry. No
live user desktop data or installation.

## Independent visual states

Close, Size, Help/Soul, Mode Button and Trash now have independent Idle, Hover and
Press color editing. Each family/state/plane holds an explicit draft override;
a current visible Palette swatch is selected with the same shared concave
star artwork. Choosing an ink does not change the Palette itself. The actual
shared component resolves its original color channels while untouched;
an explicit override takes effect only for the actual interactive state.
Move over or hold the specimen to see Hover/Press, then release to see the
normal local action; no fabricated state or owner behavior. Existing
selected/focus behavior is retained as baseline outside the three authored
pointer states, and its appearance is not silently edited.

The independent channels are fill, border, ink and actual glow where supported.
Close uses literal glyph ink and content glow; the Size cube and Soul have
fixed multicolor SVG artwork, so their icon ink is not a fake tint control.
Size's SVG glow is also fixed; its actual rim glow is editable. Soul's real
SVG layer glow and rim are editable. Mode Button's default compact reference
has no border: an explicit authored border enables its own border only
for the authored state, independently of ink and glow, until reset. Its
sampled ink glow and perimeter halo remain distinct. Existing opacity,
availability, click, hold, wheel, pin and selection/pointer authorities
are unchanged. New optional paint maps default to null in the shared
components, so all other callers retain the existing formula.

State draft belongs to the Creation Station authoring session and survives
switching Machine families/modes. Reset States clears only the selected
family; explicit Load Original clears all Universal state overrides and
replays current reference defaults. This is not durable machine schema:
nonempty state overrides explicitly block Widget Looks Save and are not
silently omitted. Explicit loading of an admitted saved look resets these
preview-only fields; it must eventually hydrate actual admitted control
appearance from that selected look rather than imposing this specimen.
Trash uses the exact current DockButton visual configuration from modules/Trash.qml: white glyph, Omnitrix glow, green rear chassis, and yellow/magenta Open reference. Its open state remains a reference outside the three authored pointer states. No destructive owner is instantiated. Scrollbar remains separate from the three button pointer-state editors. No live widget applies.

## Actual scrollbar mechanics

Scrollbar now exposes the shared NeonScrollBar's real public settings in
four local pages. Rail and handle are independently authored: rail width,
radius, opacity, border, color and glow; handle bar/star shape, width,
radius, min/max length, opacity, border, color and glow. The built-in star
uses its existing five-point scene-graph renderer; radius is a property of
the bar, not a simulated star corner. Width and handle length are separate:
length is based on the actual local content extent with bounded minimum
and optional maximum (zero = proportional/unbounded). The reserved gutter
expands with the larger chosen rail or handle.

Rules use the actual boxTopInset/boxBottomInset, trackClickMode, clickToJump,
interactive, keyboardEnabled, wheelEnabled and preserveDragOffset properties.
The scrollbar itself still maps the complete supported content range, with
its existing exact endpoints, and keeps the local nested pane contained.
Jump/Page are distinct; clickToJump only gates Jump, not Page. Direct
Flickable content gestures remain separate from authoring the scrollbar.
Feel exposes useSystemScrollSensitivity, wheelStep, reverseWheelDirection,
interactionStyle, pressedHandleScale and pressedHandleColor. Press-specific
color/scale only affect Distinct interaction; the wheel step only takes
effect with system sensitivity disabled. Displayed opacity/scale percent
values map to the real QML fractional properties.

All settings are bounded typed property values, with labels naming the
actual QML keys; no code injection, global component alteration, live
Apply or persistent appearance claim. Session drafts survive mode switches,
and nonempty overrides block composed Widget Look save; Reset Scrollbar
Settings restores only this family. Real pointer, wheel, keyboard, drag,
endpoint and rendered geometry tests exercise the actual shared component.

## Actual button mechanics

Each Universal button (Close, Size, Soul, Mode and Trash) has a collapsible
Mechanics section with Shape / Motion / Input pages. The real Rectangle
width/height/radius are changed locally. Square and circle use equal
axes; Rounded exposes an independent radius and height, clamped to the
actual shortest side. Reference retains each original chassis. These are
paint contours, not a new polygon/chamfer renderer; the pointer allocation
remains rectangular. Existing width controls and original artwork stay intact.

Motion is an actual QML Item.scale / Translate.x,y transition driven by the
component's real hovered and pressed properties, with bounded NumberAnimation
duration. Press displacement and scale return on release. No global plastic
cap behavior is modified. Input exposes the actual interactive flag on all
families; availability, leftHoldEnabled and leftDoubleClickEnabled only on
real ActionButton-derived components that implement them. The live witness
counts actual press/release, click, hold and double-click signals. The
role-specific local intent is preserved in Reference (Toggle for Mode and
Trash); Observe-only receives real input without toggling or issuing the
specimen's local request. There is never a real window, filesystem, process,
or system operation.

Mechanics belong to the same existing session and independent family draft.
Reset Mechanics leaves paint overrides intact, and Reset States leaves
mechanics intact. All modified draft fields continue to block composed
Widget Look Save until formally supported; no persistence or live apply.

## Per-button icon assignment

ICONS opens the same vetted Magick icon catalog and local PNG import,
with the actual selected Universal button retained in the assignment
workspace between Catalog and Import. Browse the original artwork,
glyphs, emoji and animated/composed previews; ASSIGN explicitly replaces
only the selected family's visual artwork. Currently assignable sources
are catalog SVG artwork, catalog glyphs/emoji (original source font with
Qt fallback), and a bounded sanitized PNG receipt from the existing
local icon import. Composed and animated resources remain visible for
inspection but are explicitly preview-only until their runtime/ownership
contract supports assignment. SVG/PNG retain their authored colors;
glyphs use the real button ink. RESTORE ICON restores the exact original
component artwork, independently of paint and mechanics. The existing
real button remains the pointer/keyboard action owner; assigning an icon
does not change its role or grant system operations. The scrollbar is
not a button and has no icon assignment. Session-only assignments survive
mode/close transitions and block durable Look Save until their source
and imported-byte custody are supported.
