# MACHINE // V2 read-only review in STORED (November 18, 2026)

PATIENT // The-Post-Apollo-Project  
ROOM // TimeW MACHINE · Desktop & Brave Recovery  
STAFF ROLE // External Hospital-compatible DOC; no live Hospital registration verified  
ASSIGNMENT // Connect merged PR #2053's deny-only V2 geometry planner to TimeW's existing STORED UI  
PRODUCTION // HOLD pending independent review, operator merge and native acceptance

## IMPLEMENTATION

Add the explicit **REVIEW V2 // READ ONLY** control in **Clock → MACHINE → STORED**, below **VERIFY SAVED GEOMETRY**. A click starts one fixed-argv Python `MachineRestoreReviewV2.py review UUID` process, with no automatic polling and no prerequisite to existing RESTORE DESKTOP. The existing **RESTORE DESKTOP** continues using its original V1-backed `MachineRestoreCheckpoint.py` and is not silently replaced.

A separate V2 status reports how many geometry observations appear to agree **without verified persistent window identity**, and how many require review. Show one saved application/output/workspace and backend classification at a time with previous/next controls. The UI labels every result as observation only, not restore permission, not tab recovery. App IDs use plain text, not markup; unavailable/legacy-only responses never disclose private paths.

The UI accepts a review only if the submitted checkpoint UUID matches the currently selected checkpoint and the response remains structurally bounded and deny-only: `read_only=true`, `restore_allowed=false`, `browser_tabs_restorable=false`, `exact_geometry_restore_verified=false`, `live_window_identity_verified=false`, `checkpoint_keys_are_live_identity=false`, `safe_actions=[]`, plus bounded counts and recognized classifications. It resets the observation on checkpoint selection/listing and on leaving MACHINE or closing TimeW. In-progress reviews block concurrent internal Save/Restore/move requests; finished reviews never authorize any action.

Only TimeW's UI and associated source contract tests are modified. There are no changes to C3e, C5, Brave, Sway, saved SQLite schema, encryption, journal or window-movement authority.

## HOW TO USE

After independently reviewed merge, separately approved local sync and Quickshell reload: **Clock → MACHINE → STORED → select checkpoint → REVIEW V2 // READ ONLY**. Read the summary and browse individual window classifications. This reads saved metadata and current Sway geometry without moving or opening anything. **RESTORE DESKTOP** is a different pre-existing V1 action and remains incomplete for exact V2 positions and Brave sessions.

## VERIFY

CI source contracts: `python3 -B -I tests/timew/test_machine_restore_review_ui.py`, existing synthetic V2 planner/SQLite Sway test, previous one-click restore, TimeW foundation, notes, move apply/confirm/review, persistent MARK, and resolver UI tests. Expected Quickshell `Process {` count changes from 15 to 16 for the explicit read-only action. Tests do not establish a rendered native Fedora/SwayPX experience.

## WATCH OUT FOR

- Matching rectangles are **untrusted geometry agreement**, not a stable window identity or restoration.
- A result becomes stale as the desktop changes; it must be requested again on demand. The UI never produces move authorization.
- Multiple Brave windows remain ambiguous, and browser tabs are not imported or reopened.
- Existing one-click RESTORE still uses the prior V1 application-level matching, its built-in security checks and limitations.
- Protected Brave archive and C3e/C5 authority remain separate and denied for production.

## CHECKLIST

- [x] Merged PR #2053 and Nurse 2 reviewed head verified
- [x] New explicit UI control and narrow process
- [x] Deny-only response validation and stale-selection invalidation
- [x] One-window-at-a-time status in STORED
- [x] Updated TimeW source contracts and dedicated CI workflow
- [ ] Exact PR-head CI and independent NRS-2 review
- [ ] Operator merge decision and separately authorized local visual acceptance
- [ ] Trusted multi-window identity and authorized V2 placement
- [ ] Protected Brave import/deduplication/session restore with trusted consent

## NEXT / DECISIONS

Keep as DRAFT, UNMERGED and PRODUCTION HOLD pending exact-head CI and independent Nurse 2 review. Only then request operator merge disposition. Actual V2 placement and multi-window Brave restoration are future security boundaries, not automatically authorized by the UI. No local workstation writes, global host registration, automatic restore, production service, or C3e/C5 ownership transfer.

## FOLLOW-UP // Match Window carrier (proposed; not enabled)

**Missing source:** The review above reads ordinary Sway IPC twice via `MachineCaptureSaveV2.stable_geometry()`. Its per-capture UUIDs, app IDs and rectangles are observational; the UUIDs do not identify a current surface. `MachineV2SelectedSurfaceReview.review_selected_fixture()` accepts injected test observations, not a live source. The logical geometry pilot (#4170) can compare an explicitly supplied live container with a saved window, but its readback does not attest the active seat, compositor epoch or surface lifetime. Do not expose an ordinary container number as a verified Match Window picker result.

**Source owner:** SwayPX supplies an authenticated, on-demand snapshot/selection from the current active seat; Connections C3e/C4b admits the installed producer for this audience. See [protected source admission](connections-c3e-timew-scope-a-protected-source-admission-rfc.md) and [TimeW consumer contract](timew-machine-v2-scope-a-native-consumer-contract-proposal.md). These names describe payload semantics, not accepted wire fields or a new endpoint:

| Boundary | Required data and behavior |
| --- | --- |
| Open picker | TimeW sends selected checkpoint UUID and saved V2 window key, then a fresh time-bounded request scoped to their output and workspace. Snapshot is read only and only fetched on demand. |
| Return rows | Authenticated reply binds request, active seat/session, compositor epoch, issue/expiry times and a bounded list: opaque row reference bound to surface lifetime/generation, exact current container ID, app ID, output, workspace, floating/nonfullscreen state and integer logical rectangle. No titles, PIDs, tab data or command strings needed; duplicate IDs/lifetimes refuse the response. |
| Select a row | Require an explicit click, then fresh authenticated confirmation of that exact lifetime/generation and rectangle for the still-selected saved key. Changed seat/session, compositor, expired/closed/recycled surface, equality drift, output/workspace change or selection change clears the preview and requires a new observation; never silently select another. Multiple same-app rows remain distinct. |
| Present preview | Show saved/current `x, y, width × height` in Sway logical integer units plus output/workspace; preserve negative origins. Clearly mark **READ ONLY // APPLY UNAVAILABLE**. A verified no-change pair is still only a preview. No writer, journal, dispatcher, or C5 spend is reachable. |

Native acceptance: with two same-app floating windows, selecting the second previews its rectangle (not the first's); wrong workspace, fullscreen and tiled rows are ineligible; compositor restart/recycled row, same-ID geometry drift and late reply after changing the checkpoint clear the comparison. Verify that selecting/dismissing has zero write or command calls. C5 one-use consent and guarded placement/readback remain a later, separate protected path. Until a deployed admitted read source exists, leave the existing V2 review available and do not show Match Window as working.

### Disposable mounted picker witness

`tests/timew/fixtures/MachineDuplicatePickerNative.qml` mounts the test-only `MachineDuplicatePickerPrivate.qml` at a compact width. Stage the former as `shell.qml` only in a disposable checkout, set a scratch HOME and XDG_RUNTIME_DIR, and launch Quickshell with `QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software`. Success is `TIMEW_DUPLICATE_PICKER_NATIVE_PASS`; the fixture never reads Sway, launches a command, or opens a checkpoint store. The exact private run mounted the panel and clicked the second of two same-app rows with QtTest, retained negative coordinates, compared distinct saved and current dimensions, and refused stale geometry, changed saved checkpoint/window key, compositor changes, replaced lifetime, expiration, dismissal, or an injected restore claim. Here the values are explicitly fictional corroborating observations and are **not** marked as admitted live identity. Replacing the fixture with a deployed, authenticated producer remains separate; there is no production Match Window button or apply path in this patch.
