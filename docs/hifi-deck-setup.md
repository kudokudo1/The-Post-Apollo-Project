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
