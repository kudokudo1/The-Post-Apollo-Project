import QtQuick
import Quickshell
import Quickshell.Wayland
import "widgets"
ShellRoot{
    id:h;property int step:0;property int ticks:0;property bool pending:false
    SoulW{id:w;screen:Quickshell.screens[0];menuOpen:true;WlrLayershell.keyboardFocus:WlrKeyboardFocus.Exclusive}
    function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const r=find(c,n);if(r)return r;}return null;}
    function fail(s){console.error("SOUL_SNAP_ICON_FAIL",s);pending=true;Qt.callLater(()=>Qt.exit(1));}
    Timer{interval:400;repeat:true;running:true;onTriggered:{
        if(h.pending)return;if(++h.ticks>36){h.fail("timeout");return;}
        if(!w.layoutPreferences.loaded)return;
        const bar=h.find(w.contentItem,"soulSnapRail");if(!bar)return;
        const records=[];
        for(const name of ["soulSnapUndo","soulSnapRedo"]){
            const button=h.find(bar,name),soft=h.find(button,"actionButtonBroadSoftGlow"),wide=h.find(button,"actionButtonBroadWideGlow");
            if(!button||!button.washSafePerimeter||!button.perimeterGlowEnabled||!soft||soft.visible||!wide||wide.visible){h.fail("history button broad backing wash "+name);return;}
        }
        for(const n of [2,6,4,5,3,7,9,8,10]){
            const button=h.find(bar,"soulSnapMode_"+n),glow=h.find(button,"modePrimaryGlow"),source=button?.primaryGlowSource;
            if(!button||!glow||!source||glow.safeSource!==source||source.parent!==glow.parent){h.fail("missing mode "+n);return;}
            const p=source.mapToItem(glow.parent,0,0);
            if(button.width!==(h.step===0?18:h.step===1?28:14)){h.fail("unexpected actual button size "+button.width);return;}
            records.push([n,source.x,source.y,p.x,p.y,glow.x,glow.y]);
        }
        console.info("SOUL_SNAP_ICON_COORDS",h.step,JSON.stringify(records));
        const star=h.find(bar,"soulSnapReservedStar"),starGlow=h.find(star,"modePrimaryGlow");if(!star||!starGlow||star.primaryGlowSource.parent!==starGlow.parent){h.fail("star sibling artwork host");return;}
        const bad=records.some(r=>Math.abs(r[3]-r[5])>.1||Math.abs(r[4]-r[6])>.1);
        if(bad){h.fail("glow displaced from visible artwork");return;}
        h.pending=true;
        bar.grabToImage(img=>{img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/snap-icons-"+h.step+".png");h.pending=false;
            if(h.step===0)w.layoutDraft.setExtent("upper-2",40);else if(h.step===1)w.layoutDraft.setExtent("upper-2",18);else{console.info("SOUL_SNAP_ICON_PASS");Qt.quit();}
            h.step++;
        });
    }}
}
