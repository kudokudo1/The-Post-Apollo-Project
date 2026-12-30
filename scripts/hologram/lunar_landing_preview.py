"""Read-only projection from an exact Hologram Loadout to Lunar Landing.

The output artifact is the browser's already-defined strict portable v1
palette, not the browser-local v8 theme/profile or an apply request. The
shared consumer envelope retains the exact immutable Loadout reference.
"""
import json

import consumer_preview_contract as contract

TARGET = "lunar-landing"
ROLES = ("red", "orange", "yellow", "green", "omnitrix", "cyan", "blue",
         "magenta", "purple", "white", "black", "dark")
BASE_SOURCES = [
    {"repository": "kudokudo1/Post-Apollo-Lunar-Landing",
     "revision": "f76b67f23e645ddac7afd96d2ef92ad71c189d0c",
     "path": "appearance/engine/palette.py",
     "blobSha": "d610616eee21f7edb9a41ff4012a28b20745bf52"},
    {"repository": "kudokudo1/Post-Apollo-Lunar-Landing",
     "revision": "f76b67f23e645ddac7afd96d2ef92ad71c189d0c",
     "path": "src/theme/pa-theme-palette.c",
     "blobSha": "a43b94ca6101ff4173f19d327e4c26cd1c0fd8fb"},
    {"repository": "kudokudo1/Post-Apollo-Lunar-Landing",
     "revision": "8694ef5198cab519a1c59ee73efb29f61fada625",
     "path": "src/theme/pa-theme-manager.c",
     "blobSha": "42c192b6676ae69eaad428f4a1bcbb3e790c5083"},
]
OMISSIONS = [
    "rose: browser portable v1 has exactly twelve supported roles",
    "desktop widget frames, modules, materials, fonts, assets, effects and geometry",
    "browser-local slot names, role and component mappings, geometry, and unlinked extra colors are not transported",
    "native browser preview requires the separately reviewed browser owner (Lunar Landing #1); not proof of installation or availability",
    "no browser profile readback, account/security settings, web-page content or application activation",
]


def preview(document, ref, targetFamily=TARGET):
    contract.owner.require(targetFamily == TARGET, "INVALID_CONSUMER_TARGET")
    palette = contract.palette_for(document, ref)
    payload = {"version": 1, "id": ref["id"], "revision": ref["revision"],
               "palette": {role: palette[role] for role in ROLES}}
    # Compact JSON fits the browser Theme Studio paste control. Do not append
    # sourceRef, hashes or authoring-only fields to the strict v1 payload.
    text = json.dumps(payload, separators=(",", ":"), ensure_ascii=True)
    mappings = [{"property": "palette." + role, "role": role,
                 "value": palette[role]} for role in ROLES]
    return contract.envelope(
        ref, TARGET, mappings,
        [contract.artifact("lunar-landing-palette.json", "application/json", text)],
        BASE_SOURCES, OMISSIONS)
