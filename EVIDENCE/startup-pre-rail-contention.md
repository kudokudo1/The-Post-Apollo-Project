# Startup: isolate actual pre-rail contention before changing admission

**2027-01-01.** The existing 10 operator startup records had first event-loop
observations 11.649–20.326 seconds after the coordinator's old start marker;
both actual dock rails rendered 30.940–42.040 seconds after that marker.
The substantial delay after the event loop is real; those records do not
identify a collector or a particular widget as the cause.

## KillStore: real native counterexample to an assumed startup fix

Initial history preload invokes the actual full process census every 700 ms
(`snapshotLean` false) until the history target is met. It is not the idle
10-second lean cadence. The benchmark used exact production KillStore blob
`faafbdcbab602907a0d806a9025ad2c2c90626ef`, ProcessTelemetry blob
`7371cf19083dff7ef31bbbe1f9c29be0b8e18b86`, and the actual monotonic
coordinator from #6380 (`7ab3c3912508fd02f9c60c48a892b93b46c3cf50`).

Actual Fedora Quickshell and a separate native headless Sway instance ran two
real LayerShell rails. The bottom rail was deliberately held for 2200 ms to
make a reproducible window for collector contention. Each cold trial had its
own XDG storage, private D-Bus, no system bus, isolated PID/network namespace,
and 256 synthetic sleep children (264 observed process rows); no real user
process arguments, application titles, production compositor socket, browser,
or remote services were accessed. Actual process census and ring publication
remained intact. Alternating order: early/deferred/deferred/early, repeated.

| Median of four trials per condition | Existing pre-rail admission | Deferred after actual rail gate |
|---|---:|---:|
| Both actual rails ready | 2205.0 ms | 2204.5 ms |
| First collector data | 100.0 ms | 2421.5 ms |
| Pre-rail publications | 4 | 0 |
| Cumulative pre-rail synchronous publish work | 49.5 ms | 0 ms |
| Max gap on the fixture's 25-ms event-loop probe | 44 ms | 27 ms |
| Longest synchronous pre-rail publish | 14 ms | 0 ms |

Actual preprocessing/publish stdout completion callbacks took 19–29 ms in
the existing condition and 20–25 ms after deferral. The isolated *time to
both rails* difference is 0.5 ms and not meaningful. Deferral delays first
process-health data by roughly 2.32 seconds in this fixture. It reduces some
pre-rail callback work but does not justify changing production admission or
claiming that it cures the much larger full-shell delay.

Reproduce only in the isolated diagnostic harness after #6380 is available:

```sh
POST_APOLLO_STARTUP_AB_DISPOSABLE=1 bash tests/startup/run_killstore_startup_ab.sh
```

The runner requires namespace support and memory headroom, uses only tmpfs,
starts its own headless compositor and synthetic process universe, and
removes its entire isolated environment at exit. It refuses to fall back to
reading real host process metadata. No live shell restart is part of it.

## Actual shared glow warning storm

Every one of the 10 examined startup records contained exactly 338 instances
of `ActionButton.qml:974` depending on non-bindable `QQuickItem::transform`,
with two transform lines per occurrence (1,014 warning lines). In five
sampled startup records the warnings spanned 1.95–2.40 seconds, preceded by
4.03–6.40 seconds since the first event-loop observation and followed by
13.91–16.98 seconds before both rails rendered. This is a real repeated defect,
not proof that log emission alone occupies those intervals.

A second actual native QS/Sway A/B used 126 shared ActionButton controls with
custom sampled content. Only the shared source geometry expression differed.
Two baseline trials: 128 non-bindable warnings each, first frames 66/64 ms.
Two candidate trials: zero warnings each, first frames 56/55 ms. Actual
translated custom geometry kept aligned during nested movement; actual
rotation and a Translate object still chose the existing mapped fallback.
The shared DockButton's identical expression is replaced by the same helper.
Native software and actual RHI tests passed for both control types; their
normal local origins, transformed fallback, nested movement and resize stay
aligned and neither test emitted any non-bindable property warnings. This
supports fixing the shared warning storm and removes measured work, **not**
a claim of 20 seconds of full-shell acceleration.

## Next full-shell experiment

Collect #6380 phase reports on the next deliberately started shell. To
attribute the remaining delay without interfering with the operator, run a
full exact shell inside a dedicated disposable Fedora VM/container that has
native Quickshell, a private headless Sway output, private XDG/D-Bus, no
production system bus or credentials, and runtime network disabled. First
qualify that real top/bottom rails actually map; a compile error, fallback
output, or absent frame is not valid performance evidence. At least six
alternating cold trials with identical fixture services and fonts should
record launcher-to-first-callback, configuration, output assignment, mapped
surface and frame submission times, plus completion callback sizes/timing.
Then use Qt's QML profiler on the interval where the real measured gap lies
(or isolate one concrete service/mount family at a time). Treat failed,
missing or suppressed phases as unresolved; no arbitrary sleeps or a count
of source declarations represent full production startup. Keep the actual
process collector enabled by default until a representative controlled
full-shell comparison justifies a different admission boundary.
