# Notes RED // optional menu packaging regression

Hosted #5461 (head `e8ba6e1a5a62`) completed the RED, T1, Notes and shared prompt focus checks. Three Cherry native jobs failed before executing their test body: settings presentation (162465649951), joint editor/audio (162465652223), preference recipient (162465650145). Their raw Quickshell logs all identify the same exact parse chain: `PromptComposerField unavailable -> PromptTextEditor unavailable -> TextInteractionMenu is not a type`. Their isolated component inventory intentionally packages only the legacy prompt, not the new optional menu; RED introduced an eager QML reference even with compact/menu mode inactive. This is an attributable regression, not a previously failing Cherry owner or external service.

Both original drafts merged (RED #5461 into T1, T1 #5460 into main `68521c7c795a`) while the investigation began, so the repair is a distinct main-based draft. No Cherry component, workflow fixture, permission, routing or runtime owner changed.

A newly committed lean native Qt witness copies the required original prompt files into a temporary package without TextInteractionMenu. It compares the same test across exact source commits:

- `321dd7ff957` pre-RED: PASS, native multiline load, Enter, Escape and preserved draft.
- `95fe34c372` T1-only: PASS, same test.
- `e8ba6e1a5a` RED: FAIL on exact hosted parser cause.
- `68521c7c795a` merged main: FAIL on exact same cause.
- Proposed repair: PASS, optional menu is dynamically loaded by URL only when compact menu is explicitly opted in and enabled. Full native RED and T1 suites PASS, including contextual local menu. 31 Forest launcher source contracts PASS.

Cloud Qt 6.10.1 software backend; no user host or Quickshell deployment. Hosted Cherry and regression checks must run on the repair commit before claiming their resolution.
