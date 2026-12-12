# TASKS R3h // Direct folder interaction continuation
Base main 034b493e1297f16ec9d88566a27abb45e1a08992. R3g #3644 merged, 7/7 workflows, raw native creation/drag/undo and single-writer inventory PASS. Operator confirmed works and authorized continuation.
## Implementation
REMOVE removes selected subtree in one draft history operation. UNDO/REDO retain up to 50 snapshots each, restore relationships/order/status/progress settings; new edit discards redo. IDs never reused after undo. Drag edge scroll activates only during drag, re-evaluates drop destination, stops on release/cancel/hide. Cached delegates retained during drag within 200-node draft bound. No production data or writer changes.
## Verify
Extended policy checks and native pointer tests for subtree removal, multi-step recovery, edge scrolling and cancel. CI pending.
## Watch out for
History is volatile and bounded, not durable Trash++; removal of nonempty folder removes descendants from draft, recoverable through undo while history retained. No permanent-delete action. Folder progress excludes parent tasks. Persistent adapter and final deletion/recovery policy remain pending. No local changes.
## Next
Verify CI, then operator retest actual PROJECTS. Connect verified storage operations through single authority after separate migration approval.
