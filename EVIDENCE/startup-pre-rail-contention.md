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

## 2027-01-01: current full-root native qualification and selector warning

The exact full root `c785c9b1b1351c95bf47ccd8894dcde1f1ab9074` qualified in a
private Fedora bubblewrap profile with native Sway (headless pixman), Qt
6.11.2 Qt Quick RHI/OpenGL software rendering, isolated PID/network/mount
namespaces (only loopback), fake XDG, private D-Bus, read-only archived
source, no host home, host compositor, login, device or production service.
Each qualified trial observed both actual mapped rail frames and the actual
GTK overlay's 100% terminal frame with receipt handoff. The relative
lifecycle clock does not include all wrapper/bootstrap time.

| Diagnostic trial | Event loop | Rails rendered | Gap | Non-bindable warnings |
| --- | ---: | ---: | ---: | ---: |
| Exact current root | 11.184s | 15.941s | 4.757s | 32 |
| Exact current root, passive Git click fixture | 11.442s | 16.025s | 4.583s | 32 |
| Same root, only SelectorSlider boolean repair | 13.544s | 18.753s | 5.209s | 0 |

The single candidate timing was slower, not a demonstrated startup speedup.
The original warnings all identify the same horizontal-thumb non-bindable
`QQuickRectangle::gradient` read at SelectorSlider.qml:1681. The existing
gradient condition is derived once and shared by the actual gradient and
facet visibility; no changes to gradient artwork, geometry, input or
allocation. Native Qt software before/after reproduced a stale visible facet
when the gradient was removed; candidate software and RHI tests passed
flat/faceted, slim/full and custom/default artwork transitions without value
change. This is a real correctness and warning repair, not evidence to
defer the collector or promise a lower full-shell startup time.

A separate actual QML-profiler diagnostic, in the same private native
environment, observed actual rails and captured the compiled root through
first rail readiness (58,199,721-byte trace; removed with the namespace).
Inclusive events overlap; their durations are not additive wall time.
Largest measured families included MediaDeckW bindings (17,380 ms aggregate;
707 ms longest single binding), shell compilation (16,959 ms inclusive),
MediaDeckW compilation (7,750 ms inclusive), ActionButton creation
(10,407 ms inclusive), TimeW creation (3,660 ms inclusive), and GitW
compilation (975 ms single inclusive event). This supports further
line-level MediaDeck visual/owner analysis, not blanket cold-retirement of
MediaDeck: the actual resident owner currently serves Hub, media routes,
detached carriers, storage observations and Tomograph even when closed.

First Git native click: private pointer compilation preflight required an
explicit Fedora linker alias in the isolated profile. The actual dock
handler was then observed but neither actual controls-frame nor exact local
fixture data readiness was observed within the existing 50s deadline.
Do not report a click latency or compare a candidate until the real actual
Git host/readiness boundary is independently qualified.
