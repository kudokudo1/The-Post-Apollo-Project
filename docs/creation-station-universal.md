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
Trash uses the exact current DockButton visual configuration from modules/Trash.qml: white glyph, Omnitrix glow, green rear chassis, and yellow/magenta Open reference. Its open state remains a reference outside the three authored pointer states. No destructive owner is instantiated. Scrollbar remains separate. No live widget applies.
