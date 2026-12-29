import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
    id:h
    TestEvent {id:p}
    Window {
        visible:true;width:1340;height:780
        CreationStationSurface {id:surface;x:30;y:105;width:860;height:620;menuOpen:true}
    }
    property int phase:0
    property int kindIndex:0
    readonly property var kinds:["radius","chamfer","ellipse","polygon","star"]
    property bool captureDone:true
    property string baseline:""
    function capture(item,name) {
        captureDone=false
        return item.grabToImage(result=>{captureDone=result.saveToFile(Quickshell.env("PA_POSITIVE_CONTOURS_CAPTURE")+"/"+name+".png")})
    }
    function find(item,name) {
        if(!item)return null
        if(item.objectName===name)return item
        for(const child of item.children||[]){const result=find(child,name);if(result)return result}
        return null
    }
    function check(ok,label) {
        if(!ok){console.error("POSITIVE_CONTOURS_FAIL",label);Qt.callLater(()=>Qt.exit(1))}
        return ok
    }
    function click(name,fraction) {
        const item=find(surface,name)
        return !!item && item.visible && p.mouseClick(item,item.width*(fraction??.5),item.height/2,Qt.LeftButton,Qt.NoModifier,0)
    }
    Timer {
        id:driver;interval:220;running:true;repeat:false
        onTriggered:{
            const draft=surface.canvasDraftLoader.item
            const specimen=h.find(surface,"creationStationCanvasSpecimen")
            if(!h.captureDone){restart();return}
            switch(h.phase++) {
            case 0:
                if(!h.check(h.click("creationStationMode_surface"),"Canvas"))return
                break
            case 1:
                if(!h.check(draft.setRadius(50)&&h.click("creationStationCanvasMode_layers"),"rounded base and Positive"))return
                break
            case 2:
                if(!h.check(h.click("creationStationPositiveAddLayer"),"add actual layer"))return
                if(!h.check(draft.selectedPositiveLayer.contour==="inherit"&&draft.setPositiveParameter("color","#E03020")&&draft.setPositiveParameter("insetX",0)&&draft.setPositiveParameter("insetY",0),"legacy inherit and authored layer"))return
                break
            case 3:
                if(!h.check(h.click("creationStationPositiveContour_"+h.kinds[h.kindIndex]),"actual contour choice"))return
                break
            case 4:
                if(!h.check(draft.selectedPositiveLayer.contour===h.kinds[h.kindIndex]&&draft.cornerRadius===50,"layer only"))return
                const control=({radius:"radius",chamfer:"cut",polygon:"sides",star:"starPoints"})[h.kinds[h.kindIndex]]
                if(control&&!h.check(h.click("creationStationPositiveSlider_"+control,control==="sides"?.045:control==="starPoints"?.047:.94),"actual contour parameter"))return
                if(h.kinds[h.kindIndex]==="star"&&!h.check(h.click("creationStationPositiveSlider_starInner",.28)&&h.click("creationStationPositiveStarCurved")&&!draft.selectedPositiveLayer.starCurved&&h.click("creationStationPositiveStarCurved")&&draft.selectedPositiveLayer.starCurved,"actual star indent and curved toggle"))return
                break
            case 5:
                if(!specimen.ready){h.phase--;break}
                if(!h.check(h.capture(specimen,h.kinds[h.kindIndex]),"capture actual contour"))return
                if(++h.kindIndex<h.kinds.length)h.phase=3
                break
            case 6:
                if(!h.check(!draft.setPositiveParameter("starPoints",100)&&!draft.setPositiveParameter("starInner",12)&&!draft.setPositiveParameter("sides",2)&&draft.addNegativeHole(),"bounded controls and real hole"))return
                h.baseline=JSON.stringify(draft.shapes)
                break
            case 7:
                if(!specimen.ready){h.phase--;break}
                if(!h.check(h.capture(specimen,"canvas"),"actual holed Canvas"))return
                break
            case 8:
                if(!h.check(h.click("creationStationMode_textures"),"Magick"))return
                break
            case 9:
                if(!h.check(h.click("creationStationTexturePreview_form"),"Form"))return
                break
            case 10:
                const form=h.find(surface,"creationStationTextureGeometryShape_base")
                if(!form||!form.ready){h.phase--;break}
                if(!h.check(JSON.stringify(draft.shapes)===h.baseline&&h.capture(form,"form"),"shared actual Form and unchanged draft"))return
                break
            case 11:
                console.info("POSITIVE_CONTOURS_NATIVE_PASS");Qt.callLater(()=>Qt.exit(0));return
            }
            restart()
        }
    }
}
