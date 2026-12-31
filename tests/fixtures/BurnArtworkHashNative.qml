import QtQuick
import QtTest
import Quickshell
import "components"
ShellRoot {
    id: root
    property int step: 0
    property int ticks: 0
    property int clicks: 0
    property string outDir: Quickshell.env("PA_MANIFEST_OUT")
    TestEvent { id: pointer }
    Window {
        id: win
        visible: true
        width: 240; height: 160; color: "#171717"
        Item {
            id: stage
            width: 120; height: 100; anchors.centerIn: parent
            BurnButton {
                legacyOwnerConfirmation:true
                id: burn
                anchors.centerIn: parent
                width: 44; height: 44
                onLeftClicked: root.clicks++
            }
        }
    }
    function find(item, name) {
        if (item.objectName===name) return item
        for (const child of item.children) { const result=find(child,name); if(result)return result }
        return null
    }
    function check(ok, reason) {
        if (!ok) { console.error("BURN_HASH_FAIL",reason); Qt.callLater(()=>Qt.exit(1)) }
        return ok
    }
    function capture(name, next) {
        check(stage.grabToImage(img=>{
            if(check(img.saveToFile(root.outDir+"/"+name+".png"),"save "+name))root.step=next
        }),"grab "+name)
    }
    Timer { interval: 180; repeat: true; running: true; onTriggered: {
        if (++root.ticks > 80) { root.check(false,"timeout");return }
        const glyph=root.find(burn,"burnGlyph"),halo=root.find(burn,"burnArtworkHashGlow")
        if(!glyph||glyph.status!==Image.Ready||!halo)return
        if(root.step===0) {
            if(!root.check(halo.safeSource===glyph&&halo.source===glyph&&burn.contentGlowSource===null
                &&burn.washSafePerimeter&&!burn.wideGlowEnabled&&burn.fillColor===Colors.black
                &&halo.radius===VisualLanguage.textHashRadius&&halo.samples===VisualLanguage.textHashSamples,"exact colored source; no monochrome sampler"))return
            console.info("BURN_HASH_RENDERER",stage.GraphicsInfo.api)
            root.step=10;root.capture("hash-on",1);return
        }
        if(root.step===1){burn.contentGlowEnabled=false;root.step=2;return}
        if(root.step===2){
            if(!root.check(!halo.visible&&halo.source===null,"disabled halo releases source"))return
            root.step=10;root.capture("hash-off",3);return
        }
        if(root.step===3){burn.contentGlowEnabled=true;root.step=4;return}
        if(root.step===4){
            win.requestActivate();if(!win.active)return
            if(!root.check(pointer.mouseClick(burn,burn.width/2,burn.height/2,Qt.LeftButton,Qt.NoModifier,0)&&root.clicks===1,"same native click"))return
            burn.confirmationLabel="YES";root.step=5;return
        }
        if(root.step===5){
            if(!root.check(!halo.visible&&halo.source===null&&burn.contentGlowSource===burn.labelItem,"confirmation text uses original guarded glow"))return
            console.info("BURN_HASH_NATIVE_PASS");Qt.quit()
        }
    }}
}
