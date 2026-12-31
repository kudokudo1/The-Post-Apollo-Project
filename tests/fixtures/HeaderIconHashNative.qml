import QtQuick
import QtTest
import Quickshell
import "components"
ShellRoot {
    id:r
    property int ticks:0
    property int step:0
    property int closes:0
    property int crosses:0
    property int resizes:0
    TestEvent{id:pointer}
    Window{id:win;visible:true;width:330;height:160;color:"#13131e"
        Item{id:stage;anchors.centerIn:parent;width:300;height:120
            Row{anchors.centerIn:parent;spacing:22
                CloseButton{id:x;onCloseRequested:r.closes++}
                CrossCloseButton{id:cross;onCloseRequested:r.crosses++}
                ResizeCubeButton{id:cube;onLeftClicked:r.resizes++}
                SoulButton{id:soul}
            }
        }
    }
    function find(i,n){if(i.objectName===n)return i;for(const c of i.children){const a=find(c,n);if(a)return a}return null}
    function check(v,msg){if(!v){console.error("HEADER_HASH_FAIL",msg);Qt.callLater(()=>Qt.exit(1))}return v}
    function click(i){return pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    Timer{interval:200;repeat:true;running:true;onTriggered:{
        if(++r.ticks>100){r.check(false,"timeout");return}
        const sh=r.find(soul,"soulArtworkHashGlow"),ch=r.find(cube,"resizeCubeArtworkHashGlow")
        if(!sh||!ch||!r.find(x,"closePrismRim")||!r.find(cross,"closePrismRim"))return
        if(r.step===0){
            if(!r.check(sh.source===r.find(soul,"soulArtwork")&&soul.contentGlowSource===null&&cube.contentGlowSource===null&&r.find(cube,"tesseractPrismRim").cubeMode&&r.find(soul,"soulPrismRim").flameMode,"actual independent sources/rims"))return
            if(!r.check(x.contentGlowRadius===VisualLanguage.textHashRadius&&cross.contentGlowRadius===VisualLanguage.textHashRadius&&x.contentGlowColor===Colors.red&&cross.contentGlowColor===Colors.red,"canonical red hash"))return
            if(!r.check(stage.GraphicsInfo.api===GraphicsInfo.Software? r.find(cube,"resizeCubeGlow").visible&&!ch.visible : !r.find(cube,"resizeCubeGlow").visible&&ch.source===r.find(cube,"resizeCubeArtwork"),"exact one cube halo per renderer"))return
            console.info("HEADER_HASH_RENDERER",stage.GraphicsInfo.api);r.step=10
            r.check(stage.grabToImage(img=>{if(r.check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/header-idle.png"),"idle raster"))r.step=1}),"grab");return
        }
        if(r.step===1){
            x.contentGlowEnabled=false;cross.contentGlowEnabled=false;sh.stateOpacity=0;ch.stateOpacity=0;
            r.step=11;return
        }
        if(r.step===11){r.step=10;r.check(stage.grabToImage(img=>{if(r.check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/header-off.png"),"off raster")){x.contentGlowEnabled=true;cross.contentGlowEnabled=true;sh.stateOpacity=Qt.binding(()=>Math.max(.75,soul.effectiveContentGlowOpacity));ch.stateOpacity=Qt.binding(()=>Math.max(.75,cube.effectiveContentGlowOpacity));r.step=12}}),"off grab");return}
        if(r.step===12){win.requestActivate();if(!win.active)return;if(!r.check(r.click(x)&&r.closes===1&&r.click(cross)&&r.crosses===1&&r.click(cube)&&r.resizes===1&&r.click(soul)&&soul.pinned,"actual independent close/cube/Soul actions"))return;r.step=2;return}
        if(r.step===2){r.step=10;r.check(stage.grabToImage(img=>{if(r.check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/header-selected.png"),"selected raster")){console.info("HEADER_HASH_NATIVE_PASS");Qt.quit()}}),"selected grab")}
    }}
}
