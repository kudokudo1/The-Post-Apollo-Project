# CI // six inherited failures exposed by RED registration

No RED or production subsystem change. Independent CI-only repair at exact main `bb94023ec8f24daa2629890ef7ec9b8b39b94b5b`. RED #5473 head `c642be79427f` had 51/57 passing workflows. Earlier T1 #5460 head `95fe34c372f` already had the same six failures with the same exact job signatures; the shared qmldir path merely retriggers them.

| Workflow | Prior failure job | RED failure job | Confirmed boundary |
|---|---:|---:|---|
| Section frame | 162460457362 | 162567518613 | Stale fixed 78px/red merge shell assertion; actual open-only PullMergeActions uses content-sized orange SectionFrame. |
| Favorites U1 pure-regression | 162460456505 | 162567518201 | Test slices historySnapshot through historyDocument, accidentally including newer native-thumbnail admission guard. Actual projection and serialization remain live-object-free; native Favorites job passed both times. |
| Media format source/native | 162460456818 / 162460456336 | 162567517508 / 162567518096 | Stale optical MPD-only art/motor contract and old MiniDisc art/painted take number; native optical cartridge import needs Qt5Compat.GraphicalEffects. |
| Action button native | 162460456791 | 162567518897 | Geometry-only bare Qt fixture's module-only Quickshell stub lacks LazyLoader newly used by cold contextual frame parts. |
| Media cassette native | 162460456910 | 162567519069 | Existing Qt5Compat.GraphicalEffects import missing from Fedora package list (six QML compile failures). |
| CRT hardware native | 162460456751 | 162567521468 | Isolated fixture misses MediaDeckCelestialStar.js explicitly imported by MediaTransportGlyph.qml. |

Exact clean main vs tested RED candidate reproduced Section, Notification/Favorites, optical source and ActionButton native failures locally. The remaining native configuration failures have identical raw hosted import errors, unchanged workflow/install and source import in both revisions.

## Repair scope and witness

- Section test retains open-only visibility and verifies actual content-sized frame and palette, not the removed fixed geometry.
- Notification test bounds historySnapshot, historyDocument and JSON serialization separately, still refuses live objects, explicitly checks serializable thumbnail-only admission. No weakening of the native registry guard or persisted metadata checks. Favorites workflow now triggers on this legacy regression path.
- Media source test preserves actual multi-owner optical art/seat identity/motor precedence, rotor exception for static Voice-O-Graph, counter-rotation, receipt-owned printed number, and reference marks on current DataPlay assets. **All 5 source tests PASS.**
- Native media Fedora jobs add the existing project's qt6-qt5compat dependency. Actual unmodified optical/cassette QML test suites run with Qt 6.10.1 and GraphicalEffects: **35/35 optical, 35/35 cassette PASS.** Cassette source unchanged.
- CRT isolated fixture copies the exact existing imported JS; changes trigger the workflow. No local Quickshell binary; hosted CRT witness remains needed.
- ActionButton bare-Qt fixture adds a cold-only LazyLoader parser interface, explicitly checks no deferred instance is activated before/after the original geometry/native pointer assertions. **ActionButton, CloseButton and CrossCloseButton software backend tests PASS.** It does not stand in for production Quickshell lifecycle. Existing Xvfb shader-pixel check is unchanged; local Xvfb unavailable, hosted needed.
- Section and Notification policy tests PASS locally. Headless media controller: 29/30 passed, private AF_UNIX socket roundtrip blocked by cloud sandbox permission, unchanged production test; hosted required.
- No production component, media asset, service owner, permissions, live user data, or merge changed. All CI jobs intentionally remain enabled.
