#!/usr/bin/python3
"""Palette-only consumer projection for exact Neon Retro GTK source targets.

No settings, paths, theme activation, source rewriting, or arbitrary CSS.
The output is a small review-only palette provider to place above the
unchanged source in an isolated toolkit preview, not a replacement theme.
"""
import argparse
import json
import re
import sys

SOURCE_REPOSITORY="kudokudo1/Post-Apollo-Neon-Retro"
SOURCE_REVISION="6b26c2e9dec8dcccda4f739de7a39cd39a2ea7aa"
SOURCE_BLOBS={
    "gtk-3.20/gtk.css":"19b01e6ad993cb6065ba829373df3932c6c6bcd9",
    "gtk-3.20/gtk-dark.css":"198bb8536749b64b647de034ca7f837d05e8467c",
    "gtk-3.20/dist/gtk.css":"f112db589ec1bf33d6781977e430a0f24c1549cb",
    "gtk-3.20/dist/gtk-dark.css":"fad118468c99cd4a7d03f34e21daf4880a6ff4e8",
    "gtk-3.20/gtk.gresource":"39301a4f38337817173b291dfb933060850e5ae4",
    "gtk-4.0/gtk.css":"362ac2ecc957d875bf331d1234859d26792e5391",
    "THIRD_PARTY_NOTICE.md":"ce7b48977dadd7a92e594182746d5797a22388c1"
}
ROLES={"red","orange","yellow","green","omnitrix","cyan","blue","magenta","purple","white","black","dark"}
TARGETS=("gtk3-light","gtk3-dark","gtk4")
MAPPINGS_3_COMMON={
    "theme_selected_bg_color":"cyan", "theme_selected_fg_color":"magenta",
    "theme_tooltip_bg_color":"cyan", "theme_tooltip_fg_color":"dark",
    "dark_fg_color":"orange","header_button_bg_color":"orange","header_button_fg_color":"yellow",
    "link_color":"blue","success_color":"green","warning_color":"yellow","error_color":"red",
    "info_bg_color":"cyan","warning_bg_color":"yellow","error_bg_color":"red"
}
MAPPINGS={
    "gtk3-light":{
        "theme_bg_color":"cyan","theme_fg_color":"dark","theme_base_color":"orange",
        "text_view_bg":"orange","theme_text_color":"white","button_bg_color":"cyan",
        "button_fg_color":"magenta",**MAPPINGS_3_COMMON
    },
    "gtk3-dark":{
        "theme_bg_color":"dark","theme_fg_color":"cyan","theme_base_color":"white",
        "text_view_bg":"white","theme_text_color":"orange","button_bg_color":"magenta",
        "button_fg_color":"cyan",**MAPPINGS_3_COMMON
    },
    "gtk4":{
        "rice_bg":"black","rice_cyan":"cyan","rice_orange":"orange","rice_magenta":"magenta",
        "rice_white":"white","rice_red":"red","rice_green":"green"
    }
}
# Explicit common GTK3 surfaces with native CSS node names. Source theme
# selectors/assets/shaped borders and all non-covered states remain intact.
GTK3_RULES="""window.background, .background {
    background-color: @theme_bg_color;
    color: @theme_fg_color;
}
label { color: @theme_fg_color; }
button { background-color: @button_bg_color; color: @button_fg_color; }
button label { color: @button_fg_color; }
entry, textview text { background-color: @theme_base_color; color: @theme_text_color; }
selection { background-color: @theme_selected_bg_color; color: @theme_selected_fg_color; }
tooltip { background-color: @theme_tooltip_bg_color; color: @theme_tooltip_fg_color; }
"""
# Actual source GTK4 selectors/paint fields only. Preserve original border
# thickness and radius from the lower-priority source provider, not redefine.
GTK4_RULES="""window, .background { background-color: @rice_bg; color: @rice_cyan; }
label { color: @rice_cyan; }
button { background-color: @rice_bg; color: @rice_cyan; border-color: @rice_cyan; }
button:hover { color: @rice_orange; border-color: @rice_orange; }
button:active, button:checked { color: @rice_orange; border-color: @rice_orange; }
selection { background-color: @rice_orange; color: @rice_bg; }
"""
OMISSIONS_COMMON=[
    "Not a standalone theme or activation command; keep the pinned source provider and assets.",
    "Only named palette colors and explicitly listed common node paint are covered; source hard-coded and derived shades, settings, layout, geometry, icon/font files and effects remain original.",
    "No desktop theme settings, Flatpak policy, GTK reload/restart or live application authority.",
    "No rose mapping: portable semantic palette v1 has twelve roles.",
]
OMISSIONS_3=[
    "GTK3 target is shipped 3.20+ resource CSS; older gtk-3.0 entrypoint lacks a tracked complete resource/dist and is not emitted.",
    "Compiled resource/checkbox/radio assets and all remaining inherited Oomox/Numix CSS retain their original licensing and appearance.",
]
OMISSIONS_4=[
    "GTK4 only supports the current seven source rice tokens and existing common node paints; rice_white/red/green are declared source tokens but the source rules do not yet consume them."
]

def project(palette,target):
    if target not in TARGETS:
        raise ValueError("Unsupported GTK target")
    if type(palette) is not dict or set(palette)!=ROLES or any(
            type(value) is not str or not re.fullmatch(r"#[0-9A-F]{6}",value) for value in palette.values()):
        raise ValueError("Expected exact opaque portable semantic palette v1")
    mappings=[{"property":key,"role":role,"value":palette[role]} for key,role in MAPPINGS[target].items()]
    css="/* Neon Retro palette preview only; load after unchanged pinned source. */\n"
    css+="".join(f"@define-color {row['property']} {row['value']};\n" for row in mappings)
    css+="\n"+(GTK4_RULES if target=="gtk4" else GTK3_RULES)
    return mappings,css

def sources(target):
    if target=="gtk4":
        paths=["gtk-4.0/gtk.css","THIRD_PARTY_NOTICE.md"]
    else:
        name="gtk-dark.css" if target=="gtk3-dark" else "gtk.css"
        paths=["gtk-3.20/"+name,"gtk-3.20/dist/"+name,"gtk-3.20/gtk.gresource","THIRD_PARTY_NOTICE.md"]
    return [{"repository":SOURCE_REPOSITORY,"revision":SOURCE_REVISION,"path":path,"blobSha":SOURCE_BLOBS[path]} for path in paths]

def preview(document,ref,target):
    from consumer_preview_contract import palette_for,artifact,envelope
    captured=palette_for(document,ref)
    # GTK adapter explicitly projects the same portable twelve semantic roles
    # as the browser; rose is recorded as omitted, never silently remapped.
    palette={role:captured[role] for role in ROLES}
    mappings,css=project(palette,target)
    return envelope(ref,target,mappings,[artifact("neon-retro-"+target+"-preview.css","text/css",css)],
                    sources(target),OMISSIONS_COMMON+(OMISSIONS_4 if target=="gtk4" else OMISSIONS_3))

def main():
    from consumer_preview_contract import open_loadout
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--store",required=True);parser.add_argument("--ref",required=True)
    parser.add_argument("--target",required=True,choices=TARGETS)
    args=parser.parse_args()
    try:
        ref=json.loads(args.ref)
        document=open_loadout(args.store,ref)
        print(json.dumps(preview(document,ref,args.target),ensure_ascii=False,separators=(",",":")))
        return 0
    except (OSError,ValueError) as exc:
        print(json.dumps({"ok":False,"reason":str(exc)}));return 2

if __name__=="__main__":raise SystemExit(main())
