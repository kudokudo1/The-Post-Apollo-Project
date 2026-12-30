# Syntagma // universal widget keyboard-navigation contract

**Authority:** Operator decision, October 13, 2026. **Reference:** AppControl.
**Scope:** Quickshell widget/menu *internal navigation*. The separate
[Koinoikos widget-focus contract](koinoikos-focus-mode.md) governs movement
*between* windows and [window focus ownership](window-keyboard-focus-contract.md)
governs which window receives keys. This contract **does not change** the Sway
keymap, compositor, focus broker, or keyboard-ownership coordinator.

## Operator-approved navigation hierarchy

| Layer | Standard | Behavior |
| --- | --- | --- |
| Cross-widget focus | Hold **Super + ~** (physical `Mod4+grave`), then arrow/HJKL | Koinoikos chooses an eligible open Quickshell widget; release either held prefix key to exit |
| Main Mode | `Tab` next; `Shift+Tab` previous | Cycles the current window's actual primary modes, wrapping when cyclic |
| Top Sub Mode | `Shift+Left/Right` | Cycles the present upper secondary selector/filter |
| Bottom Sub Mode | `Ctrl+Left/Right` | Cycles the present lower secondary selector/filter |
| Within the current menu | Unmodified arrows; **H/J/K/L** as alternate directional keys | **H = left, J = down, K = up, L = right.** The existing ActionButton content cursor follows the real control's orange unactivated border/icon/glow, not an independent yellow rectangle. Active selections remain magenta. These keys do not change a Main Mode. |
| Activation | `Enter` / `Return` | Activates the currently keyboard-selected *action/control* when safe |
| Exit / Back | Contextual `Escape` / Back | Returns from local layers or closes according to the owning window's existing semantics |

A widget **must not manufacture** an absent Sub Mode just to handle a
shortcut. A Main Mode, contextual selector, local focus zone, and an action
are not interchangeable. AppControl supplies the default *key grammar*, not
the internal layout or a license to replace valid local navigation.

## Interaction ownership and safety

- Navigation is **window-local**. Never use an application-wide shortcut
  without explicit focus/owner guards. Disabled or unmounted windows must
  not swallow another surface's keys.
- Keys must reach a useful non-destructive control on the first usable
  keyboard-owned opening of each interactive window. Navigation must not
  terminate processes, commit Git mutations, reboot, or confirm destructive
  actions. Selecting an action and activating it are different operations.
- Preserve actual text-entry focus, active dials, confirmation overlays,
  nested editors, operation locks and long-running work. These contexts may
  override or temporarily suspend mode keys.
- Arrows follow the current layout; preview/highlight must remain distinct
  from Enter activation. The mouse and keyboard normally share one selector;
  keyboard movement makes it primary while a stationary mouse may retain a
  separate orange hover border/icon/glow without yellow fill. Actual mouse
  movement over a selectable control reunifies the selectors there. Pointer
  entry alone must not steal keyboard primary, and no cursor movement triggers
  an action.
- Orange means hovered or keyboard-previewed, not activated; magenta border,
  icon and sampled glow mean the owning control has actually activated or
  selected its state, whether by click, approved Enter or an explicitly
  hover-activating control. Its functional owner determines whether that state
  persists, pulses, or clears. Do not latch every one-shot command as selected.
- Cyclic mode groups wrap; bounded selector ranges stay bounded. Dedicated
  contextual Back, history, Floor/Room/Bed and playback controls retain their
  meanings unless the operator approves a specific remapping.
- Focus indication is **not** proof of actual event delivery. Runtime
  verification requires keyboard delivery, live mode changes, input focus
  restoration and Koinoikos handoff/release to work together.

## Source rollout / compatibility ledger

This is an incremental source implementation, **not** a completed universal
on-device verification. The existing [source map](sub-mode-keyboard-contract.md)
records the old AppControl, Git and Hospital keys and their focus caveats.

| Surface | Rule implementation / boundary |
| --- | --- |
| AppControl | Existing reference handlers; its Tab behavior is context-sensitive when the result/mode rail owns focus |
| Hospital | Existing seven Main Mode Tab/Shift+Tab implementation; Floor/Room/Bed remain contextual, not artificial Sub Modes |
| Git/GitHub | Add Tab/Shift+Tab for Local/Remote main pages; Ctrl+Left/Right for the visible lower six-mode rail; Shift+Left/Right now cycles the true top Sub Mode in Git Changes, History, and Repository. Existing spatial arrows and Git Alt+Left Back remain. Shift+Up/Down are guarded **legacy primary-page aliases** pending operator acceptance |
| CPU++ | Add Tab four Main Modes; Shift+arrows for TEMP/FAN and SYSTEM submodes; Up/Down for monitor rows; no invented lower submode |
| Weather Station | **Tab/Shift+Tab** alone cycles HOME/WEATHER/COSMOS/EARTH/MEDIA/MAGICK/TOOLS Main Mode rail. **Plain arrows/HJKL select real controls in the currently open workspace**, with a visible yellow outline; they do **not** change the main rail. Enter can activate explicitly approved navigation-only buttons, including the HOME LIVE/AUTO/QUICK/SNAPSHOT rail, not arbitrary provider actions. **Ctrl+Left/Right** still cycles actual lower workspace tabs. INDEX preserves its original separate contextual Up/Down tree. |
| TASKS | Five real Main Modes (TASKS/TODAY/PROJECTS/PLANNER/SYNC): only Tab/Shift+Tab changes the Main Mode. **Plain arrows/HJKL navigate the content** inside the selected mode. A focused task editor retains native typing, Tab, arrows and Enter. The content cursor cannot commit task writes. No invented Sub Mode. |
| Company Network | Four real Main Modes (COVERAGE/NETWORK/WORKFORCE/EXPANSION): Tab/Shift+Tab changes mode. **Arrows/HJKL navigate the content of that mode**, not the mode rail. When a native map or embedded editor owns focus, these keys do not intercept its input; no vector launch or map-data mutation from mere selection. |
| Finance | **Tab/Shift+Tab** cycles Main Modes. **Shift+Left/Right** changes the real upper Budget Sub Mode, and **Ctrl+Left/Right** cycles the four lower Budget sections through guarded selectBudgetSection. **Plain arrows/HJKL move a visible focus outline among actual controls in the active work area**, never the main rail. Enter activates only explicitly safe navigation actions, never an arbitrary financial write. All shortcuts yield to real text/editor focus. |
| Power | Existing Up/Down, Enter, Escape and confirmation isolation; no artificial Main/Sub Mode |
| Social/Messaging | Tab/Shift+Tab cycles Sessions/Discord/Telegram via their normal opener. Keyboard-initiated Discord opening now requests selector focus restoration on show completion; mouse clicking or entering the separate Discord window retains native application focus. Social is a normal FloatingWindow and remains outside the QS layer-shell Koinoikos registry pending separate native-window policy and live verification |
| Notifications | **Koinoikos source-enrolled widget.** All seven visible filter buttons are Main Modes: ALL → APPS → SYSTEM → SOCIAL → APOLLO → WARNING → MANAGER (wrap). Tab advances one button and Shift+Tab reverses, continuing from a mouse-clicked filter. There is no separate top/bottom Sub Mode; Shift+arrows are not bound to these filters. Up/Down highlights history or Manager rows; Enter activates only explicitly selected History app cards, never Manager/DND actions. Shared ownership, search and confirmation guards remain. A one-shot, active-window-guarded post-open focus request and a local Tab/Backtab key handler now address the previously unfocused layer-shell surface; compositor verification remains pending |
| Creation Station | Tab/Shift+Tab cycles Palette/Canvas/Machine/Magick/Library; Ctrl+Left/Right cycles its genuinely visible bottom mode rail; Shift+Left/Right cycles the upper Texture method, FX type or Archive kind when mounted. Plain arrows/HJKL use the shared content navigator, with ActionButton previews and opt-in Palette/Font/FX catalog ModeButtons; Enter uses only admitted safe actions, not generic Save/Destructive commands. Focused text/dials and the existing Soul/Prism/Tesseract context retain their keys. Loaded read-only target views do not manufacture missing mode rails. Qt native fixture verifies actual key delivery, modal guard and compact scroll; live compositor ownership and cross-widget focus remain outside this slice. |
| Media Deck | Dormant/unmounted, currently explicitly `WlrKeyboardFocus.None`; transport actions are not generic navigation; must not pretend source shortcuts create real keyboard focus |

**Outstanding:** Complete native compositor/keyboard-focus acceptance of the new TASKS, Company and Weather lower-tab paths. Camera's capture/cleanup and Media Deck's transport/search require independent input-safety contracts before adopting the generic keys. Clock/Time and Social have active separate owners; avoid modifying their ongoing work. Extend to other eligible interactive windows and
review specialized Git/Hospital collisions. Notifications has source
registration but needs live Koinoikos selection, text-entry and external-click
acceptance. Social's native FloatingWindow and dormant Media Deck require their
own focus-policy decisions. Static checks
must never be reported as compositor runtime acceptance. Other focus worker
owns the Koinoikos broker, Sway binding and shared focus coordinator.

## Acceptance matrix for each interactive window

1. Open the window and immediately press a harmless navigation key.
2. Test Tab/Shift+Tab on actual Main Modes and both directions on available
   top/bottom Sub Modes.
3. Test arrow highlight and safe Enter activation in each local layout.
4. Test pointer-to-keyboard cursor sync, wrap/bounds and disabled controls.
5. Type in an input, edit a dial, enter an overlay: no global shortcut theft.
6. Transfer focus to another open widget with Super+~+direction and repeat.
7. Click an ordinary Sway application, type/paste, and return to the widget.
8. Release either held Koinoikos prefix key; no persistent focus lockout.

### Notifications // keyboard-acquisition checkpoint

If Tab goes to a window **under** the Notification Hub, the error is
compositor keyboard ownership, *not* the seven Main Mode filter order.
Qt `WindowShortcut` and `forceActiveFocus()` inside QML cannot alone
acquire Wayland seat focus for a layer-shell surface.

Notifications now retries an opening focus request **once** after 48 ms,
only while its menu is open, it is still the shared keyboard owner, and
its real Qt window is not yet active. This reuses the existing 120 ms
bounded owner boost, and returns to `OnDemand`; it must never remain
`Exclusive` while merely open. When Qt actually receives key events,
its navigation anchor accepts Tab/Backtab before the focus chain and
cycles the same seven visible options. On-device acceptance must verify
the first and repeated Tab presses, reverse wrap, search input safety,
and immediate native typing/paste recovery after clicking Kitty.
Source CI alone cannot establish these focus transitions.


## Text focus isolation // follow-up

The common actual-focus guard, `components/MenuKeyboardFocusPolicy.js`,
recognizes native TextInput/TextEdit (including IME, selectable read-only
text), authoring controls and explicit local owner boundaries through their
active focus item. It does not read text or intercept keys. The shared
content selector declines movement/activation and clears its preview while
that actual input owner is focused.

Static census: Git and Hospital have 43 ApplicationShortcut declarations:
ordinary navigation and Shift-letter work now require actual active native
window plus editor/dial guards; contextual Escape remains their active-owner
exit. The shell's internal Git/Hospital Ctrl+Tab swap checks the selected
owner's same admission. This is **not** a compositor or Sway config change.
The documented Git Qt-inactive Tab handoff is kept as an actual local
anchor-delivered key route rather than global dispatch. Other inactive-window
shortcuts now fail closed; on-device Koinoikos handoff must be checked.

Apollo Hub, CPU++, TimeW, Notifications and Social augment their old focused
field guards; Hi-Fi output shortcut and recorder Shift state respect actual
input ownership. AppControl's always-focused empty search still acts as
its existing selector; once a query or IME exists, Tab and arrows return to
native editing instead of changing mode. Plain Enter retains the deliberate
search-result action. Finance, Weather, TASKS/Notes and Company already
require their exact navigation anchor for menu-level mode keys; shared
content selector now also independently protects actual input focus.

Native Qt evidence covers TextInput, real single/multiline PromptTextEditor,
TextEdit, selector dial, real Shift/Ctrl selection and native undo, Tab and
Backtab, Alt+Z, and separate active native window isolation of an application
shortcut. Real Notes local query and compact prompt fixtures also pass. This
is not a claim that all nested widgets, Chromium/embedded native editors,
or live Wayland focus acquisition have been exhaustively verified. Camera,
Projector document selection, Media Deck transport/physical controls, Forest
and specialist nested input remain separately owned; no remapping of their
local action handlers has been performed except the specific Hi-Fi guard.
