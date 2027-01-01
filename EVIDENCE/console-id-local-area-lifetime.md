# Console — area-only ID/local editor construction

Exact frozen tracked-source baseline `38b781e908c21030a6b427bc322498321c5927b9` includes prior #6408 and #6407. Both native A/B runs used the same source snapshot in tmpfs; only two presentation files replaced with candidate blobs. Native Fedora 44 Quickshell private Sway headless, independent PID/network namespace, synthetic telemetry and isolated XDG/home. Actual QML pointer click on dock and existing direct owner-close route, 14 close samples (each of seven modes via both routes), dock `frameSwapped` after request, actual owner no longer visible, dock black and idle icon. Native renderer RHI/Mesa software OpenGL.

| Metric | #6408 baseline | This area-only candidate |
|---|---:|---:|
| Actual Overview visual tree descendants incl. root | 25,863 | 19,247 |
| Closed dock frame median | 182 ms | 112 ms |
| Closed dock frame range (final full run) | 128–252 ms | 84–173 ms |

This is ~25.6% fewer visual items and ~38.5% lower measured median rendered close latency on top of #6408. It is not a real-workstation performance guarantee. The separate native window remains owned by the same Console; its immediate visibility binding and true native unmap are unchanged. No collector or native mapping/focus change.

The three physical ID bays and the three physical Local bays are each separate existing owner instances with constant area. Before this patch each constructed all three area trees and merely hid two. Each now mounts only its assigned area. On a deliberate reassignment, a first-used area stays mounted; close/reopen, mode selection, record selection and local-section changes do not destroy admitted editor state. Original atomic writers, cancellation paths, selection and pending result handlers are unchanged; root-facing refs resolve to the real mounted controls; missing never-mounted refs are null. No change to #6407 Open Owner/Item or ID Save child components.

Final native RHI test passed after scrolling the actual cancel controls into their viewport: native New ID pointer action, actual Qt TextInput edit, close/reopen same field and same draft, native Cancel clears without writing; native name edit survives main mode switch and Cancel returns original stored name. Local search survives close/reopen; original section change clears search and all five synthetic confirmation states. Synthetic identity snapshot remains unmodified. The private headless layer shell did not provide a real keyboard seat, so edits use the clicked actual Qt TextInput's insertion API rather than claiming physical key injection. Actual pointer activation, owner state, and rendered native close were witnessed. 24 original source tests plus palette contract pass. Final software route CI pending; earlier software area-only close A/B also showed lower latency, but frozen RHI is the reported comparable result.

```sh
PA_CONSOLE_AREA_TEST=CI_DISPOSABLE_ONLY bash tests/components/run_cpu_area_lifetime_native.sh rhi
PA_CONSOLE_AREA_TEST=CI_DISPOSABLE_ONLY bash tests/components/run_cpu_area_lifetime_native.sh software
```
