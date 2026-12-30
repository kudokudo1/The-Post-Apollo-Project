# Magick Animation Studio — local authoring slice

Animation source catalog still includes actual SwayPX Default/CRT/Inherited and Weather module motion specimens. **Animation Studio** is a separate user-authored local specimen; it does not modify either source or attach motion to a desktop event.

- Five normalized tracks: opacity (0–1000), scale (100–2000), relative X/Y (-1000–1000), rotation (-360–360 degrees).
- Each sorted track has locked time endpoints 0/1000 and up to 12 unique keys. The selected destination key's easing controls its incoming segment: linear, quadratic in, cubic out, quadratic in/out, hold. Key positions use normalized permille; the 100–5000ms duration scales the timeline without rewriting its keys.
- The editable recipe is data-only and strictly bounded. Play/Pause/Scrub controls actual local frame geometry and opacity. Editing pauses transport. A key added at the current playhead samples the underlying track; changing one track does not alter another.
- The local preview translates within its own clipped stage, not the compositor. Selection remains a session-local draft across FX mode changes; leaving the studio pauses preview transport. The selected event is merely contextual until an actual runtime owner explicitly admits an assignment.
- Reset Draft is explicit; no archive Save, global Apply, arbitrary executable imports, live compositor movement, or claimed unsupported event adapters. The next durable step is a typed animation domain via Hologram's existing generic asset contract/reader/owner, with named Save As, exact immutable revision and load. Do not create a parallel writer or silently map an authored recipe to SwayPX's fixed Default/CRT implementation.
