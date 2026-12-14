# TASKS R3p.4b // Disabled production singleton consumer selection
Baseline 43cad02c0d23d13b48f9f3e0e710897ac1fe72aa. #3928 merged 21/21, job 151575741833 actual R3P4_NATIVE_OWNED_PASS (migrated source, actual Notes/Hub/history/PROJECTS, preserved JSON, new reviewed owner).

## IMPLEMENTATION
TASKS and Apollo Hub now receive one consumer store from the existing ApolloHubTodoStore singleton. Legacy is the only enabled backend. The new startup selection is hard false and provider hard null. No production host is mounted or launched. If a future authorized startup selects SQLite, the legacy FileView has no source path and stage/reload/callback paths refuse; an unavailable selected provider exposes a closed store and closed folder facade rather than falling back to legacy or local editable folder draft. Shared snapshot and folder projection bindings prepare the native consumers. The existing CI bridge declines reload rather than using a second writer. This is a source draft for review, not authority to change live config or data.

## VERIFY
Native smoke uses the same selector with the existing owned bridge, verifies the actual singleton defaults to legacy and verifies selected-but-missing provider refuses without issuing a request. Original fixture and migrated owned controls rerun. Source inventory keeps the ten existing mutators and one JSON write seam, with updated host injection bindings and explicit no-fallback assertions. CI pending.

## WATCH OUT FOR
This is not runtime mode switching. The production constants must remain false/null until independent executable/owner trust, actual frozen source and backup, safe offline transition and rollback code are implemented/reviewed. The existing dedicated candidate still rejects production paths. Its test UI ownership does not prove production identity. Owned interruption UI, planner route attribution, durable production admission, and operator acceptance remain open. No live source access, installation, activation or keys.

## NEXT
Operator decision on local cooperative threat model and independently trusted installed release, then production-only host/source migration implementation. Recommend initial offline migration while old shell is closed, no hot-switch or automatic JSON fallback. Explicit approval for inspecting live source, local installation and data migration remains separate.
