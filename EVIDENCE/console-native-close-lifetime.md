# Apollo Console native close latency — measured view allocation
Baseline main `33254dc`; the production close path in `CpuPlusW.qml` and dock in `modules/Cpu.qml` remain byte-for-byte unchanged. Actual Fedora 44 Quickshell private Sway headless output, independent PID/network namespace and XDG state, synthetic inert system telemetry. Actual `TestEvent` Qt pointer on CPU dock plus direct existing owner close method, two closes per main mode, native dock `frameSwapped` observed after the release/close request, and actual native owner `visible == false`, dock open/pressed false and black face/idle art. Timings are native fixture wall milliseconds, not compositor presentation timestamps or a guarantee on the live desktop.

The yellow dock face and magenta artwork are correctly bound to the owner's `menuOpen`; there is no delayed glow state. The existing CPU Fluoroscope native stress fixture first measured six close assignments at 282–556 ms with event-loop gap up to 762 ms. Independent A/B holding the native mapping open **only as a diagnostic** reduced the close handler from 182–287 ms to 1 ms in most modes and 30–51 ms in System. It is not a production fix: the actual native window must retire. Both alternate staged transparency and eager hide before unmap passed structural state but worsened several RHI rendered dock frames, so neither was retained.

Actual recursive visual-child census in ordinary Overview: 32,814 items, including 4,774 class-name-identified glow/shadow/blur descendants. The three inactive Mouse settings bays each created 2,368 nodes, including the nested Kitty (1,478) and Middle-click (362) surfaces. The CPU-only full Time settings pane also created a hidden compact Clock surface (1,438). Only the admitted nested view now instantiates; configuration and guarded operation state stays with the same existing singleton. Closing still immediately unmaps the actual window as before. New ordinary Overview census: 25,862 items (6,952 fewer, approximately 21.2%).

| Backend | Baseline closed dock frame median | Lazy candidate median | Baseline range | Candidate range |
|---|---:|---:|---:|---:|
| Software | 215.5 ms | 170.5 ms | 191–288 ms | 134–215 ms |
| RHI (Mesa software OpenGL) | 208.5 ms | 183.5 ms | 188–333 ms | 132–285 ms |

14 closes per complete trial; the first software baseline trial restarted before its complete seven-mode series and those first four samples are excluded from the table. Candidate software final exact source (with visible-filter test correction) repeated all seven modes, rapid reopen, actual existing guarded Kitty→Middle-click→ordinary page commands (three loaders mount/retire), and Time compact visual→sync→all reuse (compact item absent for All). RHI close/census A/B passed on source-equivalent prototype; final full route regression on RHI is scheduled by the targeted workflow. Four original source-contract suites (20 tests) passed. These are sequential local trial results, not a statistically isolated performance guarantee; the native unmap is still synchronous and the remaining 25k+ eager descendants can still delay a real system under load. No resource collector, timing policy, window mapping, source art, focus policy, permissions, or host data is changed. No live restart.

Reproduce the native qualification in a disposable environment only:

```sh
PA_CONSOLE_CLOSE_TEST=CI_DISPOSABLE_ONLY bash tests/components/run_cpu_close_native.sh software
PA_CONSOLE_CLOSE_TEST=CI_DISPOSABLE_ONLY bash tests/components/run_cpu_close_native.sh rhi
```
