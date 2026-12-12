# AI Connections III.5g // Local saved-note scope review

**State:** local operator review candidate; no grant, external release or verified recipient. Builds on merged III.5f #3700. Operator delegated bounded Notes/Connections integration custody; independent host, Identity, consent and recipient requirements remain.

The existing permission preview now reads an owner-produced metadata projection of the loaded saved Notes document only while explicitly expanded and visible. NotesPolicy.aiSelection returns only id/title/revision rows and the notebook source hash, not note bodies, previews, tags, attachments, paths or whole notebook data. No explicit reload or acquisition is called by the preview. First access to the existing singleton may invoke its normal initialization/load lifecycle; this is not an external read endpoint. Saving, loading, error, unsupported, empty or busy state produces no selectable rows. The local list is not proof of current disk bytes; III.5f must independently check the reviewed source under the writer lock before any acquisition.

Selecting another note clears field choices. Closing, hiding, clearing, changing selection or a changed owner projection invalidates review. Existing field and proposed duration choices are reused. A real local review is separate from the retained historical synthetic test policy; audience remains UNVERIFIED and Grant stays unavailable. The full source hash is local and binds eventual acquisition conservatively; unrelated saved changes invalidate it as well. No code issues a grant, sends a request or releases content.

## Operator verification after merge

CPU++ → SETTINGS → CONNECTIONS → AI // CONNECTIONS → PERMISSION PREVIEW. With a saved note present, select its title/id/revision, choose fields and duration, REVIEW SCOPE. Confirm exact note and fields, unverified audience and unavailable Grant. Switch notes, change fields, close/reopen and confirm review resets. With another Notes view, save a change and confirm prior review clears and revision updates when the owner snapshot updates. No live external test or permission activation. If Notes is empty/unavailable, save a benign test note using Notes first.

## Evidence and limitations

Node tests exercise actual Notes policy metadata and saved review, retain synthetic vector tests, and assert UI wiring/reset and closed Grant. Native QML rendering/interactions still require operator verification; no actual recipient enrollment, disk freshness at review, or external release proved. Next: owner-bound consent and protected release lifecycle, with revalidation at acquisition/egress.
