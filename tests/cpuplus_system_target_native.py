#!/usr/bin/env python3
"""Native geometry and selection smoke for the actual compact SYSTEM rail."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

ROOT=Path(__file__).resolve().parents[1]
if os.environ.get("POST_APOLLO_MEMORY_UI_SMOKE")!="CI_DISPOSABLE_ONLY":
    raise SystemExit("Disposable CI only")
source=(ROOT/"widgets/CpuPlusW.qml").read_text()
assert "systemSubModes: ResourceRecipe.categories()" in source
scene=r'''import QtQuick
import QtQuick.Window
import Quickshell
import "components"
import "components/SystemResourceRecipe.js" as ResourceRecipe
import "widgets/cpuplus"
ShellRoot {
    id: root
    property int requests: 0
    property int phase: 0
    Window {
        width: 260; height: 120; visible: true
        ActionButton { id: legacy; x: 190; y: 0; selected: true; label: "LEGACY" }
        CpuPlusSystemTargetStrip {
            id: rail
            width: 140
            choices: ResourceRecipe.categories()
            onTargetRequested: function(key) { root.requests++; selectedKey=key; }
        }
    }
    function check(ok, msg) {
        if (!ok) { console.error("SYSTEM_TARGET_FAIL // "+msg); Qt.quit(); }
        return ok;
    }
    function face(b) {
        const glow=b && b.children.find(child=>child.objectName==="actionButtonNormalPerimeter");
        const expected=b && (b.pressed?Colors.magenta:b.selected||b.keyboardSelected||b.contentKeyboardPrimary?Colors.yellow:b.hovered&&!b.pointerSecondaryHovered?Colors.yellow:Colors.black);
        return b && b.normalFace && b.color===expected && b.color.a===1 && b.fillColor===expected
            && b.washSafePerimeter && !b.softGlowEnabled && !b.wideGlowEnabled && b.contentGlowEnabled
            && glow && glow.active && glow.z===-1 && glow.item && glow.item.color.a===0;
    }
    function find(key) {
        return rail.children.find(item=>item.objectName==="cpuplusSystemTarget-"+key);
    }
    Timer {
        interval: 400; running: true; repeat: true
        onTriggered: {
            if (root.phase===1) { rail.visible=true; root.phase=2; return; }
            if (root.phase===2) {
                for (const choice of rail.choices) {
                    const b=root.find(choice.key);
                    if (!root.check(root.face(b) && b.selected===(choice.key==="CPU"),"reopen actual face "+choice.key)) return;
                }
                rail.width=220; root.phase=3; return;
            }
            if (root.phase===3) {
                for (const choice of rail.choices) {
                    const b=root.find(choice.key);
                    if (!root.check(root.face(b) && b.selected===(choice.key==="CPU"),"reflow face "+choice.key)) return;
                }
                console.log("SYSTEM_TARGET_NATIVE_PASS"); Qt.quit(); return;
            }
            if (!root.check(!legacy.normalFace && legacy.color===Colors.yellow && legacy.softGlowEnabled
                && legacy.perimeterGlowEnabled && legacy.washSafePerimeter,"legacy filled actions unchanged")) return;
            if (!root.check(rail.choices.map(c=>c.key).join(",")==="ALL,CPU,MEMORY,GPU,STORAGE,NETWORK,SWAP,PSU","canonical ordered resource identities")) return;
            if (!root.check(rail.implicitHeight>=72,"wrapped layout")) return;
            for (const choice of rail.choices) {
                const b=root.find(choice.key);
                if (!root.check(!!b,"missing "+choice.key)) return;
                const allArt=b.contentGlowSource;
                const artwork=choice.key==="ALL"&&allArt&&allArt.objectName==="apolloConsoleArtwork"
                    &&allArt.artworkReady&&allArt.width===30&&allArt.height===30
                    &&String(allArt.source).endsWith("/assets/icons/apollo-console.svg");
                if (!root.check(b.width===36&&b.height===36&&(choice.key==="ALL"?artwork:
                    b.labelItem.visible&&b.labelItem.width>0&&b.labelItem.height>0
                    &&b.labelItem.text===choice.symbol&&b.labelItem.font.pixelSize===24),"visible glyph geometry "+choice.key)) return;
                if (!root.check(b.idleForegroundColor===Colors.resourceColor(choice.key)
                    &&b.idleBorderColor===Colors.resourceColor(choice.key)
                    &&b.hoverFillColor===Colors.yellow&&b.hoverForegroundColor===Colors.orange
                    &&b.hoverBorderColor===Colors.orange&&b.pressedFillColor===Colors.magenta
                    &&b.pressedForegroundColor===Colors.black&&b.selectedFillColor===Colors.yellow
                    &&b.selectedForegroundColor===Colors.magenta&&b.selectedBorderColor===Colors.magenta
                    &&b.selectedContentGlowColor===Colors.magenta&&root.face(b),"canonical state colors "+choice.key)) return;
            }
            const all=root.find("ALL"), cpu=root.find("CPU");
            if (!root.check(all.selected&&all.accentColor===Colors.white&&root.requests===0,"initial ALL")) return;
            cpu.leftClicked(null);
            if (!root.check(rail.selectedKey==="CPU"&&cpu.selected&&!all.selected&&root.requests===1,"selection route")) return;
            rail.visible=false; root.phase=1;
        }
    }
}
'''
with tempfile.TemporaryDirectory(prefix="cpu-system-target-") as folder:
    base=Path(folder); config=base/"scene"; config.mkdir()
    shutil.copytree(ROOT/"components",config/"components")
    dest=config/"widgets/cpuplus"; dest.mkdir(parents=True)
    shutil.copy2(ROOT/"widgets/cpuplus/CpuPlusSystemTargetStrip.qml",dest/"CpuPlusSystemTargetStrip.qml")
    icons=config/"assets/icons";icons.mkdir(parents=True)
    shutil.copy2(ROOT/"assets/icons/apollo-console.svg",icons/"apollo-console.svg")
    (config/"smoke.qml").write_text(scene)
    env=dict(os.environ,QT_QPA_PLATFORM="offscreen",QT_QUICK_BACKEND="software",
             LIBGL_ALWAYS_SOFTWARE="1",QS_DISABLE_FILE_WATCHER="1",WAYLAND_DISPLAY="",DISPLAY="")
    for name in ("HOME","XDG_CACHE_HOME","XDG_CONFIG_HOME","XDG_STATE_HOME","XDG_DATA_HOME","XDG_RUNTIME_DIR"):
        p=base/name; p.mkdir(mode=0o700); env[name]=str(p)
    result=subprocess.run(["qs","-p",str(config/"smoke.qml"),"--no-color"],cwd=config,env=env,
        stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,timeout=15)
    print(result.stdout)
    if result.returncode or "SYSTEM_TARGET_NATIVE_PASS" not in result.stdout or "SYSTEM_TARGET_FAIL" in result.stdout:
        raise SystemExit("Native SYSTEM target regression")
