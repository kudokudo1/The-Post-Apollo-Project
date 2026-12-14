# TASKS R3p.2 // Shared service command and projection layer
Baseline 5f54e307e13e3f229c42384ce441b151b455f2fe; #3920 merged 26/26 workflows.

## IMPLEMENTATION
Promote existing shared admission, named project commands, Notes import and global history operations into the same service package as R3p.1. Existing fixture imports alias the original implementation. Extract legacy projection into a service module; use existing JS policies through service-located runners with paths relative to those scripts. The projection accepts an explicit civil date, and mutation adapters accept an explicit millisecond clock while retaining deterministic fixture defaults. No production path authorization.

## VERIFY
New tests exercise shared module identity, explicit time, civil date and actual Notes import and global undo from outside checkout cwd. Existing native and migration tests use the same implementation. CI pending.

## WATCH OUT FOR
The fixture filename/marker restrictions still apply. Node resolution still uses PATH and is not a production trust mechanism. No real host is installed or mounted. No signed release, trust-root selection, new data access, production QML or activation. The explicit clock is not evidence of a trusted clock.

## NEXT
Dedicated production process/ownership adapter and disabled interface connection; independent operator review of path, executable trust and handoff before installation. Do not mount a fixture executable.
