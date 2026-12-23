# HOLOGRAM // H7 interface feedback pilot

Scope: reviewable shell-side source proof, no live deployment. H7 from issue #3279 and the existing experience roadmap.

## Contract
- `SemanticSoundService` (singleton): `request("hover" | "press")`, and `preview(event)` for a deliberate preview control only. Returns a request ID or an empty refusal; this is not a successful operation or audible-output receipt. Default profile is disabled. Preview does not enable persistent feedback.
- Profile v1: strict data-only enable, feedback mute, gain, and the separate `interface-feedback` category mute/gain. Effective playback capped at 0.35; zero gain is muted. No system volume/mute/routing changes. The profile is in memory only; Hologram's durable writer and inheritance are not yet assigned.
- Exactly one admitted event in flight, no queue/retry, cooldown 130ms for press and 250ms for hover, bounded backend start/finish watchdogs. Missing/unresponsive multimedia cannot block a caller's operation. No sound on startup or ordinary disabled input.
- `receipt(id,event,state)`: BACKEND_STARTED is a Qt playing-state observation, BACKEND_ENDED requires that observation first, CANCELLED/BACKEND_UNAVAILABLE/BACKEND_TIMEOUT are distinct. None proves the user heard a sound. Success/warning/failure/toggle/open/close are intentionally unsupported in this pilot; operation results must arrive from their real owners before semantic success is introduced.
- Two short original generated mono PCM snippets: `interface-press.wav` (72ms) and `interface-hover.wav` (40ms). Deterministic generator `scripts/sounds/generate_semantic_feedback.py`; no copied or externally acquired recording. Covered as original repository non-brand artwork under its license. No arbitrary file path, external command, downloadable sound pack, or user asset enters this pilot.

## Existing owners / non-goals
Clock's Sound Library catalogs explicit alarm tone imports and AlarmAudio owns scheduled alarm playback; it is not this feedback bank. Cherry voice is separately permission-scoped speech; CPU++/Apollo Mixer own the actual output and individual audio-stream controls. H7 feedback is a separate presentation category and does not change any of those owners, select an output, or bypass existing audio controls. A future instrument can supply its own approved sound reference independent of the theme; physical SD/storage and custom sound ownership are deferred, not simulated by this source proof.

The isolated fixture calls explicit preview, normal admitted request, mute/cancel, and observes the real Qt backend against a disconnected/null audio environment. It is not a production widget or a certification of audible playback. Mount a real Hologram control only when its presentation owner and routing/profile contract are settled. Do not globally attach events to ActionButton or create owners per widget in this patch.
