# Hi-Fi discovery

Discovery opens a source directory inside the same recessed Hi-Fi display. The existing Source key cycles the Discovery providers without changing the underlying Library/Radio source; Search and Back reuse the physical controls. It never acquires a player, changes the selected source, or adds a track to a playback queue. It is not a streaming player, cache or offline mirror.

- **No registration configured:** OPEN JAMENDO opens the official site in the default browser. Search reports that an app client ID is needed; no network call is made.
- **Personal, noncommercial catalog:** configure the registered Post Apollo app's own Jamendo client ID as `POST_APOLLO_JAMENDO_CLIENT_ID` in Quickshell's environment. Do not share that ID, add keys to this repository, or use a sample/another app's ID. Review [registration and API terms](https://devportal.jamendo.com/api_terms_of_use) first.
- **Attribution:** every result identifies artist and Jamendo, and TRACK PAGE opens the exact official page for its license and other options. Provider strings are rendered as plain text. Search results and transfer queue are not persisted.
- **Optional direct save:** DOWNLOAD is offered only when the provider explicitly permits it and returns the documented exact MP3 delivery URL for the track. The worker checks again immediately before transfer, never follows redirects, never overwrites user files, and saves complete MP3s under Downloads only. It runs in the background; there is no prefetch, bulk synchronization, autoplay, or automatic Library index/update. If an artist disallows download or if the provider uses a new delivery path, use TRACK PAGE. A file can be opened normally after download.
- **Scope:** no Jamendo OAuth/accounts, no paid service, no library takeover, no commercial or broadcast rights implied. Search text is sent to Jamendo only when SEARCH is activated. No account creation or credentials are built into the app.

Provider contract: [Jamendo Tracks API](https://developer.jamendo.com/v3.0/tracks).

**SoundCloud** is an official browser handoff. Search opens the SoundCloud track search page with the entered query URL-encoded. The widget sends no API requests to SoundCloud and provides no in-deck playback or download for it. On the official site, use [Download file when an uploader offers it](https://help.soundcloud.com/hc/en-us/articles/115003448787-Downloading-tracks). [Direct API registration requires SoundCloud Artist Pro](https://developers.soundcloud.com/docs/api/register-app).

The catalog also offers official-site handoffs for Bandcamp, Internet Archive Live Music Archive, Free Music Archive, Musopen, 8bitpeoples and the Library of Congress Citizen DJ. These are directory entries, not embedded web pages or in-deck results. Search reads authorized Jamendo data when configured; SoundCloud Search hands the query to the browser.
