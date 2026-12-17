# Dedicated local Hi-Fi playback

Using **Library** in the Hi-Fi Deck (cycling back to Library or searching it)
can reuse the verified existing local MPD music directory and the uniquely
identified current output. On this automatic path the old local service must
report stopped, not paused or playing. Nothing changes the system default,
starts music, or launches on shell startup. Previously explicit **Use Shared**
is honored; a missing remembered device is not substituted.

In **HI-FI / MUSIC BROWSER**, the right-hand column has **OUT**, **START ONCE**,
and **FOLDER**. These are explicit session overrides and do not make a new
system default. An already running independent player is not moved or
restarted by changing options. The owner keeps playing when its window closes.
Radio, YouTube, and Preset use their previous routes.

Library discovery only reads authenticated same-user local MPD configuration or
the local protocol's advertised root; it does not copy playlists, a database,
or media. Unknown roots require an explicitly chosen folder. The reusable Stop
and Use Shared owner methods are retained for future Settings UI.

## Optional, default-off Deck Radio profile

`--guarded-deck-radio` is a reviewable candidate for the dedicated owner; the
Deck requests it only when explicitly opted into
`POST_APOLLO_HIFI_DECK_GUARDED_RADIO=1`. It requires the same authenticated
owner and immutable output as Library. Radio Browser accepts only station
references from the current dedicated catalogue batch. Preset supports only
the existing built-in Groove Salad reference, passed through the same guarded
public-HTTPS relay. MPD receives only the relay's per-owner loopback capability;
arbitrary direct URLs, autoplay, and Weather-scoped requests are not admitted.
Gain is available for a radio item only after the currently observed MPD queue
item and streaming relay receipt match the owned cassette. Nothing installs
or starts this profile by default; shared Weather and ordinary Deck audio
routes remain unchanged.

The standalone private witness uses a generated silent MP3 and a synthetic
directory response inside a fresh loopback-only user/network namespace, with
hardware devices absent. It runs two MPD owners at once and confirms both
successful dedicated gain operations and competing-player isolation.
