# Notes RED // native compact query compatibility

Current base `bb94023ec8f24daa2629890ef7ec9b8b39b94b5b`, including merged #5464 lean-package repair and #5467 Tasks native entry. No overlap with Orange #5472.

## Shared control, not a new search engine

The earlier compact mode intentionally rejects line separators through native validation; applying that mode unchanged to search would silently alter permissible query text. Legacy Notes TextInput actually admits pasted CRLF, LF, U+2028, U+2029 and other native input up to its 160 UTF-16-character cap. Local search and paged requests depend on the literal query. A hidden TextEdit alias could also normalize separators. This slice therefore extracts the real native TextInput admission/selection/cursor suppression/local-menu seam into `PromptCompactInput`:

- Strict name/title admission stays the default; PromptTextEditor loads it only on explicit compact opt-in by URL. Existing default multiline TextEdit, alias and caller bindings remain. Lean legacy packages need not include either the new compact type or optional menu. Common animated cursor remains the same sibling source.
- Notes catalog and relationship queries explicitly opt into the native, unnormalized legacy input policy; owner still reads their exact native TextInput text directly. No extra editor or query copy, no new routing, no authorization changes.
- No changes to microscope icons, typography, bounds, palette, glow, placeholders, query routing, folder behavior, task/storage writers or Yellow layout. Existing catalog menu retained, relationship field remains keyboard copy/paste only. The catalog Escape remains unconsumed; relation Escape still closes the same panel.

## Native witness

Cloud Qt 6.10.1 actual production ApolloHubNotesMini mounted with an injected fake local/async owner. The same tests pass for exact base Notes QML and candidate: original live local and favorites filtering, exact pasted CRLF/LF/Unicode separator and native clipboard, catalog Escape/focus, catalog local menu copy/paste without submission, async query Enter-only with favorites, busy refusal and blank folder route; paged relationship ID/mode/query/page direction, Enter-only and Escape; local relationship filter (literal newline is **not** a space; related/all scopes), 160 cap/no implicit submit. Actual catalog width 603 and height 20 in the fixed fixture, configured Gohu font size 12, native default link font unchanged. Base mount used exact git blob in same temporary module; only its test filename changed, deleted after verification.

Existing RED native strict and multiline, lean original prompt without optional compact/menu package, T1 native selection/menu, actual Notes READ, actual Tasks compact entry/owner, all 31 Forest contracts, Hub/Notes and editor source regressions pass. Dedicated existing CI workflows extended. No user-data action, live installation, remote search or merge. Hosted tests requested.
