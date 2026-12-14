# TASKS R3m.3a // Native global history review
Baseline a77dfe04baff1a59a55add1eba9cd0dd5e97fd56. #3905 exact head 11/11 PASS, raw native marker verified, still unmerged at preflight. This independent PR does not edit its host/bridge.

## IMPLEMENTATION
Extend existing read-only global history preview with record-level changes (IDs, added/removed/changed, field names, before/after labels). The unmounted native review control displays counts and changes, binds confirmation to reviewed revision/digest/target digest, cancels on changed baseline and refuses repeated confirmation. No filesystem operations in control.

## VERIFY
Three Python regression groups plus actual Quickshell control rehearsal; test driver verifies one emitted intent, unchanged DB before application, and executes that exact request through existing shared admission with independent readback. CI pending.

## WATCH OUT FOR
The native test uses an injected preview and a test driver, not a live shared process connection; actual Notes editor, global history transport, dynamic folder selection and uncertain-write reconciliation still outstanding. Counts and field names show scope, not full value-level diffs. No production data, activation or workstation changes.

## NEXT
After #3905 reaches main, connect the new review control to the existing shared process and actual Notes editor transfer handler.
