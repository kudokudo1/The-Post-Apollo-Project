import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
    id: h
    property int phase: 0
    property int ticks: 0
    property int sizeIndex: 0
    readonly property var sizeTicks: [0,67]
    TestEvent { id: pointer }
    AppControlW {
        id: app
        screen: Quickshell.screens[0]
        systemTelemetry: null
        fanControl: null
        menuOpen: true
    }
    function find(item,name) {
        if(!item)return null
        if(item.objectName===name&&item.visible)return item
        for(const child of item.children??[]) {
            const hit=find(child,name)
            if(hit)return hit
        }
        return null
    }
    function get(name){return find(app.contentItem,name)}
    function require(ok,msg) {
        if(!ok){step.stop();console.error("CREDENZA_NATIVE_FAIL",sizeIndex,phase,msg);Qt.callLater(()=>Qt.exit(1))}
        return ok
    }
    function click(item,x,y){return pointer.mouseClick(item,x,y,Qt.LeftButton,Qt.NoModifier,0)}
    function geometry() {
        const selector=get("appControlFileViewSelector"),row=get("appControlFileViewSelectorRow"),
              search=get("appControlFileSearchModeButton"),track=get("appControlResultScrollTrack"),
              result=get("appControlResultList")
        if(!selector||!row||!search||!track||!result||result.count<30)return null
        if(!require(Math.abs(track.y-selector.y-selector.height)<.1
                &&Math.abs(result.y-track.y-8)<.1
                &&Math.abs(row.x-7)<.1
                &&Math.abs(selector.width-row.x-search.x-search.width-7)<.1
                &&track.x<row.x+search.x+search.width-3,
                "rail below divider, exact eight-pixel row gap and symmetric button margins"))return null
        return {selector,row,search,track,result}
    }
    Timer {
        id: step
        interval: 250; repeat: true; running: true
        onTriggered: {
            if(++h.ticks>220){h.require(false,"deadline");return}
            if(h.phase===0) {
                const button=h.get("appControlCredenzaModeButton"),caption=h.get("appControlCredenzaModeCaption"),icon=h.get("appControlCredenzaModeIcon")
                if(!button||!caption||!icon||icon.status!==Image.Ready)return
                if(!h.require(app.modes[app.filesModeIndex].name==="FILES"&&caption.text==="CREDENZA"&&icon.tone!=="selected"&&String(icon.source).endsWith(icon.tone==="hover"?"/assets/icons/appcontrol-credenza-orange.svg":"/assets/icons/appcontrol-credenza-cyan.svg"),"actual visible caption and stable internal mode"))return
                if(!h.require(h.click(button,button.width/2,button.height/2),"actual mode rail click"))return
                h.phase++;return
            }
            if(h.phase===1) {
                const header=h.get("appControlSelectorOrnateWords"),detail=h.get("appControlDetailModeHeading"),
                      ornament=h.get("appControlSelectorOrnateTitle"),leftDecor=h.get("appControlSelectorLeftOrnament"),rightDecor=h.get("appControlSelectorRightOrnament"),
                      left=h.get("appControlCredenzaHeaderIconLeft"),right=h.get("appControlCredenzaHeaderIconRight"),
                      modeIcon=h.get("appControlCredenzaModeIcon")
                if(!header||!detail||!ornament||!leftDecor||!rightDecor||!left||!right||!modeIcon||app.selectedModeIndex!==app.filesModeIndex||left.status!==Image.Ready||right.status!==Image.Ready||modeIcon.status!==Image.Ready)return
                if(!h.require(header.text==="CREDENZA"&&detail.text==="SHELF CONTROL"&&leftDecor.text.includes("⋆")&&rightDecor.text.includes("⋆")&&ornament.width<=ornament.parent.width&&modeIcon.tone==="selected"
                           &&left.tone==="selected"&&right.tone==="selected"&&String(left.source)===String(right.source)
                           &&String(left.source).endsWith("/assets/icons/appcontrol-credenza.svg")&&String(modeIcon.source)===String(left.source)
                           &&app.chassisSizeTick===h.sizeTicks[h.sizeIndex],"actual title, starred rail/detail identity and chassis size"))return
                const g=h.geometry()
                if(!g)return
                if(!h.require(h.click(g.search,g.search.width-3,g.search.height/2)&&app.fileViewMode===app.fileViewSearch,
                              "formerly occluded right edge activates actual Search"))return
                h.get("appControlSearchInput").text="credenza-fixture"
                h.phase++;return
            }
            if(h.phase===2) {
                if(app.fileSearchLoading||app.fileSearchEntries.length<30)return
                const g=h.geometry()
                if(!g)return
                if(!h.require(h.click(g.track,g.track.width/2,g.track.height-2),"actual scroll track pointer"))return
                h.phase++;return
            }
            if(h.phase===3) {
                const g=h.geometry(),browse=h.get("appControlFileBrowseModeButton")
                if(!g||!browse)return
                if(!h.require(g.result.contentY>0&&h.click(browse,browse.width/2,browse.height/2)
                         &&app.fileViewMode===app.fileViewBrowse,"actual results scroll and Browse returns"))return
                if(++h.sizeIndex<h.sizeTicks.length) {
                    if(!h.require(app.requestChassisSizeTick(h.sizeTicks[h.sizeIndex]),"wider chassis admitted"))return
                    h.phase=1;return
                }
                console.info("CREDENZA_NATIVE_PASS actual mode, title, icon, Browse/Search pointer and results scroll at standard and wider")
                step.stop();Qt.quit()
            }
        }
    }
}
