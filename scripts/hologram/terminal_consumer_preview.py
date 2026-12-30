#!/usr/bin/env python3
"""Read-only palette translation for existing Pretty Kitty, Zellij and btop.

Outputs in-memory reviewed fragments only, no live config path, writer,
command, include enrollment, reload or consumer activation.
"""
import argparse
import json

import consumer_preview_contract as common
import profile_store_candidate as owner

TARGETS=("pretty-kitty","zellij","btop")
KITTY_SOURCES=[
    {"repository":"kudokudo1/Post-Apollo-Pretty-Kitty","revision":"2b7da0140b2b68889619b01d06f8740967abbde5",
     "path":"kitty.conf","blobSha":"d890d2a8735dafc5ab70b69cd9f53bbc0224aaf2","sha256":"04eef854d8801f9455dbd13d08307d808830618994e6fd30e14f27bf0bc4ac1a"},
    {"repository":"kudokudo1/Post-Apollo-Pretty-Kitty","revision":"2b7da0140b2b68889619b01d06f8740967abbde5",
     "path":"theme.conf","blobSha":"4f892d028b747114d93786dd48fa4c64a9a9bddb","sha256":"7a181d34af9169459ec905d825b6b1de81edf1309315bb464545674d65077c38"},
]
ZELLIJ_SOURCES=[
    {"repository":"kudokudo1/Post-Apollo-Zellij","revision":"90a38854a744fa66a944f25b48fff5f1ed54ac22",
     "path":"config.kdl","blobSha":"d8e046f22cc2924ddc4c84a684e6d5ac8027fe0f","sha256":"fb04dd4ac09e8a1a7b65655306c8542821bddfa668afd6b186c25a4b918cb636"},
    {"repository":"kudokudo1/Post-Apollo-Zellij","revision":"90a38854a744fa66a944f25b48fff5f1ed54ac22",
     "path":"post-apollo/plugin/src/main.rs","blobSha":"d76bd90cf23820c82cc1981acad86ff190195515","sha256":"f6acabf0f04b52c6eebec74f7d9b22ea998b1ed97b991c7aed36de77c783502f"},
]
BTOP_SOURCES=[
    {"repository":"aristocratos/btop","revision":"d43a485ef69eca4da321dcec4f4806a38460ef78",
     "path":"themes/dusklight.theme","blobSha":"01e5ae6725fa7a6e9ce4814ac906d67e3f0d31c6","sha256":"713670fc54d8f39418e35955932c6ae51942b18e97515c1a7adf27aed20c562c"},
]
# Conventional terminal ANSI families, not arbitrary role reassignment.
ANSI=("black","red","green","yellow","blue","magenta","cyan","white")
KITTY={"background":"black","foreground":"white","cursor":"cyan","cursor_text_color":"black",
       "selection_background":"magenta","selection_foreground":"black",
       "active_border_color":"cyan",**{f"color{i}":role for i,role in enumerate(ANSI)}}
# Zellij 0.45 legacy theme is an interface palette, not an ANSI override.
ZELLIJ={"fg":"white","bg":"black","black":"dark","red":"red","green":"green",
        "yellow":"yellow","blue":"blue","magenta":"magenta","cyan":"cyan","white":"white","orange":"orange"}
# CPU/MEM/NET/PID role mapping matches components/Colors.qml resourceColor;
# temperature/CPU ramps use clear low/attention/warning colors.
BTOP={"main_fg":"white","title":"cyan","hi_fg":"yellow","selected_bg":"magenta","selected_fg":"black",
      "inactive_fg":"purple","graph_text":"white","meter_bg":"dark","proc_misc":"purple",
      "cpu_box":"orange","mem_box":"magenta","net_box":"cyan","proc_box":"purple","div_line":"cyan",
      "temp_start":"cyan","temp_mid":"yellow","temp_end":"red",
      "cpu_start":"orange","cpu_mid":"yellow","cpu_end":"red",
      "free_start":"green","cached_start":"blue","available_start":"white","used_start":"magenta",
      "download_start":"cyan","upload_start":"blue"}
# Existing dusklight inherited background and single-color graph choices
# are explicit empty slots, not guessed RGB or generated complex effects.
BTOP_EMPTY=("main_bg","free_mid","free_end","cached_mid","cached_end","available_mid",
            "available_end","used_mid","used_end","download_mid","download_end","upload_mid","upload_end")

COMMON_OMISSIONS=["widget-canvas-geometry-and-form","material-relief-textures-glow-and-motion",
                  "widget-font-family-size-and-typography","audio-effects-and-input-state","consumer-live-apply-and-reload"]


def mappings(palette,roles,prefix=""):
    return [{"property":prefix+key,"role":role,"value":palette[role]} for key,role in roles.items()]


def luminance(color):
    channels=[int(color[i:i+2],16)/255 for i in (1,3,5)]
    linear=[v/12.92 if v<=.04045 else ((v+.055)/1.055)**2.4 for v in channels]
    return sum(a*b for a,b in zip(linear,(.2126,.7152,.0722)))


def contrast_warnings(palette,pairs):
    out=[]
    for name,fg,bg in pairs:
        a,b=sorted((luminance(palette[fg]),luminance(palette[bg])))
        ratio=(b+.05)/(a+.05)
        if ratio<4.5:out.append(f"contrast-review-required:{name}:{ratio:.2f}:1")
    return out


def preview(document,ref,targetFamily):
    palette=common.palette_for(document,ref)
    if targetFamily=="pretty-kitty":
        rows=mappings(palette,KITTY)
        text="# Post Apollo // Hologram palette preview only\n"+''.join(f"{key} {palette[role]}\n" for key,role in KITTY.items())
        files=[common.artifact("post-apollo-appearance-review.conf","text/plain",text)]
        base=KITTY_SOURCES
        omitted=COMMON_OMISSIONS+[
            "existing-theme-conf-font-map-scrollback-preserved","existing-background-opacity-and-crt-shaders-preserved",
            "ansi-bright-colors-8-through-15-and-extended-16-through-255-unchanged",
            "owned-late-include-enrollment-not-performed","automatic-color-scheme-overrides-not-reviewed",
            "shell-launcher-and-existing-scroll-config-owner-preserved"]
        omitted+=contrast_warnings(palette,[("terminal-text","white","black"),("selection","black","magenta"),
                                           ("cursor-text","black","cyan")])
    elif targetFamily=="zellij":
        rows=mappings(palette,ZELLIJ,"themes.post_apollo_review.")
        text="// Post Apollo // Hologram palette preview only\nthemes {\n    post_apollo_review {\n"
        text+=''.join(f'        {key} "{palette[role]}"\n' for key,role in ZELLIJ.items())
        text+="    }\n}\n"
        files=[common.artifact("post-apollo-review.kdl","text/plain",text)]
        base=ZELLIJ_SOURCES
        omitted=COMMON_OMISSIONS+[
            "legacy-interface-theme-only-not-terminal-ansi-colors",
            "post-apollo-rust-wasm-plugin-hardcoded-truecolor-not-adapted",
            "current-no-active-theme-selection-preserved","keybinds-layouts-plugin-sessions-and-scroll-settings-preserved",
            "dark-light-mode-selection-not-enrolled"]
        omitted+=contrast_warnings(palette,[("native-interface-text","white","black")])
    elif targetFamily=="btop":
        rows=mappings(palette,BTOP,"theme.")
        # Original recipe generated from Post Apollo roles; no third-party
        # theme body or content copied into the resulting artifact.
        text="# Post Apollo // Hologram palette preview only\n"
        text+='theme[main_bg]=""\n'
        text+=''.join(f'theme[{key}]="{palette[role]}"\n' for key,role in BTOP.items())
        text+=''.join(f'theme[{key}]=""\n' for key in BTOP_EMPTY if key!="main_bg")
        files=[common.artifact("post-apollo-review.theme","text/plain",text)]
        base=BTOP_SOURCES
        omitted=COMMON_OMISSIONS+[
            "existing-color-theme-selection-not-changed","existing-theme-background-false-preserved-terminal-background-inherited",
            "existing-truecolor-false-preserved-rgb-display-quantized",
            "single-color-memory-network-empty-ramp-stops-preserved",
            "unlisted-extra-theme-keys-use-btop-owner-defaults",
            "btop-metric-layout-update-rates-and-process-settings-preserved"]
        omitted+=contrast_warnings(palette,[("inherited-terminal-text","white","black"),("selection","black","magenta")])
    else:
        raise owner.Rejected("UNSUPPORTED_CONSUMER_TARGET")
    return common.envelope(ref,targetFamily,rows,files,base,omitted)


def read_preview(store,ref,targetFamily):
    return preview(common.open_loadout(store,ref),ref,targetFamily)


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--store",required=True,help="Explicit existing Hologram archive owner (read-only)")
    parser.add_argument("--ref",required=True,help="Exact admitted Loadout reference JSON")
    parser.add_argument("--target",required=True,choices=TARGETS)
    args=parser.parse_args()
    try:
        result=read_preview(args.store,json.loads(args.ref),args.target)
        print(json.dumps(result,ensure_ascii=False,sort_keys=True,separators=(",",":")))
    except owner.Rejected as error:
        print(json.dumps({"ok":False,"reason":str(error)}))
        return 2
    except (OSError,ValueError,TypeError,KeyError):
        print(json.dumps({"ok":False,"reason":"CONSUMER_PREVIEW_UNAVAILABLE"}))
        return 2
    return 0


if __name__=="__main__":
    raise SystemExit(main())
