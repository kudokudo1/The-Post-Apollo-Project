# Soul optional ISS sky guide

ISS Tracker is opt-in independently in active Canvas sky settings and Workspace Background settings. Only actual Fixed or Live AstroTerm charts admit the marker. It is a distinct sky-guide instrument silhouette; it never enters artwork layers. The optional existing explicit guide-bake export captures the admitted view receipt, not a fresh query. At guide density 100% the guide remains the established uniform gray field.

The tracker uses ISS (ZARYA), catalog number 25544, from the single-object CelesTrak public GP CSV endpoint. It does not request TLE after the service adopted CSV, nor fetch any other satellite. No observer coordinates, document identifiers, or requested UTC are sent to the provider. The local helper receives the exact accepted AstroTerm observer and sampled UTC via stdin, and uses an optional local Python SGP4 package (Fedora `python3-sgp4`, MIT licensed, not installed automatically). Without it, the marker remains unavailable and no network request is made.

One shared private local cache contains only the public GP elements, retrieval timestamps, and source error state. A process lease serializes all board and workspace queries. The source is requested at most once in any two-hour period and only while an enabled, visible astronomical guide has a valid frame; non-200 HTTP and network errors stop automatic retrieval. The explicit Retry GP button can request retry after the same two-hour minimum; recent matching cached data can still supply a local predicted position. The exact epoch must be within 48 hours of the requested time. Historical Fixed sky without a matching cached epoch is explicitly unavailable. The local estimate is geometrical, not a promise the ISS is optically visible; below-horizon markers are absent, and weather, illumination, observer elevation, UT1 corrections and polar motion are not modeled. Live tracks the accepted AstroTerm receipt cadence (one minute), not a separate network timer.

Projection: AstroTerm v1.0.6 fixed 96×48 chart with aspect ratio 2; north-centered stereographic, East to left and West to right, normalized cell centers. SGP4 output is TEME; local GMST rotation to pseudo-Earth-fixed and WGS84 sea-level topocentric azimuth/elevation determine the marker.

Verification fixture: the actual public record fetched 2026-12-30, epoch 05:10:32.122848 UTC, is included as a dated, offline test-only witness. Native test uses synthetic observers and verifies actual AstroTerm chart receipt, explicit Settings toggles, station pixels at expected normalized coordinates, below-horizon refusal and random-sky deactivation with unchanged seed cache. No production orbital endpoint requests in CI.

References:
- [CelesTrak GP format](https://celestrak.org/NORAD/documentation/gp-data-formats.php)
- [CelesTrak service usage](https://celestrak.org/usage-policy.php)
- [Python SGP4 API and MIT license](https://github.com/brandon-rhodes/python-sgp4)
- [Vallado et al. TEME reference and SGP4](https://celestrak.org/publications/AIAA/2006-6753/AIAA-2006-6753-Rev2.pdf)
- [AstroTerm v1.0.6 projection sources](https://github.com/da-luce/astroterm/tree/v1.0.6/src)
