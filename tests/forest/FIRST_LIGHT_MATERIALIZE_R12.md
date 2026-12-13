# R12 // Pinned disposable layout
Runtime DOC2F, Hospital #2161, Nurse #7673972421. R11 run 49120120242
is accepted and spent. Its inventory and binary hashes are now exact
additional pins for the separate materializer. No changes to R11 or
its manual workflow. Same-run verified manifest/blobs and decompressed
spool under an exclusive owner-controlled 0700 directory are prerequisites.
The materializer builds the fixed Ollama runtime and model store layout,
rehashes regular members and blobs while copying, creates validated
relative links last, ignores archive permissions except the fixed main
binary, and refuses existing output. No subprocess, network or inference.
Partial output on failure is spent and must be disposed by the original
owner; never resume or execute it. No defense against hostile same-UID
concurrent mutation; caller must establish exclusive staging custody.
Additional disk is required for materialized files. The actual runtime
layout, dependent library loading, payload UID access, immutable mounts,
preventive resource/namespace constraints and provider lifecycle remain
unqualified; no admission or execution authority follows from paths.
Offline synthetic tests only; no real acquisition. Future native
integration must consume the same-run originals, preserve all source
pins and independent admission/retirement evidence, and obtain scoped
execution disposition before running the provider.
