# TASKS R3p.1 // Shared record core promotion
Baseline a47b7ac8bb881b45729021a26e7fd481b21124ee; #3918 merged with 19/19 checks. #3917 merged with 16/16 and both real child-loss markers. Operator continuation after proposed disabled-by-default implementation scope is treated as permission to prepare the repository-only source draft, not merge, trust-root enrollment, data migration or activation. Intervening main change checked against the prior five fixture blobs; unchanged.

## IMPLEMENTATION
Move the existing schema-3 record store, hierarchy transactions, task lifecycle, project lifecycle and durable history implementations out of the test fixture tree to services/projects/task_records. Replace former fixture modules with compatibility imports of the identical module objects. Relative internal imports and the existing M10l validator location are adjusted for the service package. No second transaction implementation, new storage schema or change to the transaction algorithms. The explicit hierarchy-r3c2.db filename and private path checks remain.

## VERIFY
New service import and transaction tests check one module identity (including fault seam), isolated import without fixture path, no import-time data creation, exact existing history and readback, and continued refusal of a production-like filename. Existing backend, native and owner-handoff workflows rerun. CI pending.

## WATCH OUT FOR
This is source preparation, not the production host: the service core still enforces the original explicit test filename and imports the existing M10l experimental validator. Notes import/legacy projection, shared route admission and native host remain fixture adapters, including synthetic clock. A separate production-only path/ownership boundary and reviewed deployment/trust mechanism must be implemented before relaxing any path guard. No production QML or FileView changed. No live data access or workstation changes.

## NEXT
Prepare the production-facing route/projection layer using this single core and actual clock inputs, then the independently authorized process/authority adapter and disabled singleton integration. Do not mount or repurpose a fixture executable. Keep trust-root custodian and same-UID threat model undecided until operator explicitly accepts.

## Compatibility correction
Initial head 74ae77b0839315500649f651992ffe6ec5977820 passed 20/26 workflows. Six failed through the R3c.2 direct-file loader, which retains the original module object returned by module_from_spec. Normal import aliases worked, including every native workflow. Compatibility modules now forward attribute reads to the canonical implementation even when executed without module registration; normal imports retain identity. Added direct-loader regression for all five compatibility modules. No transaction implementation changes. Corrected CI pending.
