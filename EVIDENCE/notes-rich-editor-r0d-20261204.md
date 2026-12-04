# NOTES // R0d attachment feasibility evidence

2026-12-04. External Hospital-compatible DOC; isolated test scope; live registration unverified.

PR #3333 head `5ff4fded60dc1faa93173243fc5f7765929e9650`, [run 47430518705](https://github.com/kudokudo1/The-Post-Apollo-Project/actions/runs/47430518705), job 145382271088: raw logs show 23 passes, zero failures; both workflows passed. Six R0d groups verify rendered PNG and restricted SVG pixels, fresh document reopen, content-addressed deduplication and missing/tampered assets, unapproved references, malformed/oversized/active content rejection. Qt 6.10.1 offscreen; generated fixtures in disposable temporary directory only.

SVG admission is a tiny rectangle-only allowlist, not a complete sanitizer. No arbitrary SVG, JPEG, clipboard integration, adversarial filesystem concurrency, production durability, asset garbage collection, live Quickshell compatibility or security certification. Hashing is content integrity, not authorization. No production asset store selected.

R0e next experiment: Markdown authoritative source with bounded UTF-16 formatting spans tied to its exact hash; reject stale/invalid spans; preserve exact Markdown export and test reopening. This does not solve edit rebasing, parser-version stability, rich layout or collaborative editing. No final format selection or live changes authorized.
