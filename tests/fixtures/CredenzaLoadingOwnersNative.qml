import QtQuick
import QtQuick.Window
import QtTest
import Quickshell
import Quickshell.Io
import "widgets"
import "services/files"
import "components" as C

// Actual FileService browse process + allocation measurement helper through
// the mounted real Credenza keys. Runner supplies private fictional folders.
ShellRoot {
    id:h
    property int stage:0
    property int ticks:0
    readonly property string home:Quickshell.env("HOME")
    FileService {
        id:provider
        currentDir:h.home+"/Data"
        shelfUnifiedBrowse:true
        measureDirectoryWitness:true
    }
    Window {
        visible:true;width:1120;height:820
        CredenzaExplorerLayout {
            id:explorer;anchors.fill:parent
            filesView:true;gridMode:false;fileProvider:provider;storageActive:true
        }
    }
    TestEvent{id:pointer}
    Process {
        id:mutation
        onExited: function(code) {
            if(!h.check(code===0,"private fixture filesystem transition"))return;
            h.stage++;
        }
    }
    function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children??[]){const r=find(c,n);if(r)return r;}return null;}
    function check(ok,msg){if(!ok){console.error("CREDENZA_LOADING_OWNER_FAIL",stage,msg);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(i){return pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function leave(key){pointer.mouseMove(key,-12,-12,40,Qt.NoButton,Qt.NoModifier)}
    Timer { interval:100;repeat:true;running:true;onTriggered:{
        if(++h.ticks>200){h.check(false,"timeout");stop();return;}
        const key=h.find(explorer,"shelfRefresh"), art=h.find(key,"shelfRefreshLoadingArtwork");
        const measure=h.find(explorer,"shelfMeasureFolders"), status=h.find(explorer,"credenzaMeasurementStatus");
        const measured=h.find(status,"credenzaMeasurementStatusLoading");
        if(!key||!art||!measure||!status)return;
        if(h.stage===0){
            if(!h.check(key.available&&art.phase==="idle"&&art.filledTailCount===0&&art.rotationAngle===0,"first read idle hollow"))return;
            if(!h.check(h.click(key)&&provider.scanLoading&&art.phase==="running"&&art.animationActive&&!key.available,"actual listing scan and disabled guard"))return;
            h.click(key);h.stage=1;return;
        }
        if(h.stage===1){
            if(provider.scanLoading)return;
            if(!h.check(provider.browseRowsDirectory===provider.currentDir&&!provider.scanError&&art.phase==="success"&&art.filledTailCount===6&&art.rotationAngle===0,"exact successful listing"))return;
            provider.currentDir=h.home+"/Missing";
            if(!h.check(art.phase==="idle","previous location receipt cannot complete current path"))return;
            if(!h.check(h.click(key)&&provider.scanLoading&&art.phase==="running","actual missing-location rescan"))return;
            h.stage=2;return;
        }
        if(h.stage===2){
            if(provider.scanLoading)return;
            h.leave(key);
            if(!h.check(!!provider.scanError&&key.available&&art.phase==="failure"&&art.filledTailCount===0&&!art.animationActive&&Qt.colorEqual(art.activeInk,C.Colors.red),"actual failed read, hollow red retry"))return;
            mutation.exec(["/usr/bin/mkdir",h.home+"/Missing"]);
            h.stage=3;return;
        }
        if(h.stage===3)return;
        if(h.stage===4){
            if(!h.check(h.click(key)&&provider.scanLoading&&art.phase==="running"&&art.filledTailCount===0,"same physical Retry, fresh unknown load"))return;
            h.stage=5;return;
        }
        if(h.stage===5){
            if(provider.scanLoading)return;
            if(!h.check(!provider.scanError&&provider.browseRowsDirectory===provider.currentDir&&art.phase==="success"&&art.filledTailCount===6,"actual retry success on new exact directory"))return;
            provider.currentDir=h.home+"/Data";
            if(!h.check(h.click(key)&&provider.scanLoading,"re-read actual measurement fixture"))return;
            h.stage=6;return;
        }
        if(h.stage===6){
            if(provider.scanLoading||!measure.available||explorer.measureRows.length!==2)return;
            // Preserve the listed identities, then replace one destination.
            // The existing helper, not the visual test, rejects the stale row.
            mutation.exec(["/usr/bin/mv",h.home+"/Data/B",h.home+"/B-retired"]);
            h.stage=7;return;
        }
        if(h.stage===7)return;
        if(h.stage===8){
            if(!measure.available)return;
            if(!h.check(h.click(measure),"actual manual measurement button"))return;
            h.stage=9;return;
        }
        if(h.stage===9){
            if(status.loadingPhase==="running")return;
            if(!measured)return;
            if(!h.check(status.loadingPhase==="failure"&&status.text.includes("1 MEASURED")&&status.text.includes("1 NOT FULLY MEASURED")
                &&measured.filledTailCount===3&&!measured.animationActive&&measured.rotationAngle===0&&Qt.colorEqual(measured.activeInk,C.Colors.red),
                "actual one-valid/one-stale measurement frozen red "+[status.loadingPhase,status.text,measured?.filledTailCount,status.loadingProgress]))return;
            mutation.exec(["/usr/bin/mv",h.home+"/B-retired",h.home+"/Data/B"]);
            h.stage=10;return;
        }
        if(h.stage===10)return;
        if(h.stage===11){
            if(!h.check(h.click(key)&&provider.scanLoading,"explicit rescan after corrected folder"))return;
            h.stage=12;return;
        }
        if(h.stage===12){
            if(provider.scanLoading||!measure.available||explorer.measureRows.length!==2)return;
            if(!h.check(h.click(measure),"same measurement action retries current exact rows"))return;
            h.stage=13;return;
        }
        if(h.stage===13){
            if(status.loadingPhase==="running"||!measured)return;
            if(!h.check(status.loadingPhase==="success"&&status.text==="2 MEASURED"&&measured.filledTailCount===6&&!measured.animationActive&&measured.rotationAngle===0,"actual corrected allocation success "+[status.loadingPhase,status.text,measured?.filledTailCount]))return;
            if(!h.check(measure.available&&h.click(measure)&&status.loadingPhase==="running","start same real measurement before cancel"))return;
            if(!h.check(h.click(measure),"actual CANCEL on running measurement"))return;
            h.stage=14;return;
        }
        if(h.stage===14){
            if(!measured)return;
            if(!h.check(status.loadingPhase==="cancelled"&&status.text.includes("MEASUREMENT CANCELED")&&measured.filledTailCount===0
                &&!measured.animationActive&&!Qt.colorEqual(measured.activeInk,C.Colors.red),"cancel neutral, not failure"))return;
            explorer.visible=false;h.stage=15;return;
        }
        if(h.stage===15){
            if(!h.check(!art.animationActive&&(!measured||!measured.animationActive),"hidden owner has no rotor activity"))return;
            console.info("CREDENZA_LOADING_OWNER_PASS actual listing success/failure/retry and measured partial failure/success/cancel");
            Qt.callLater(()=>Qt.exit(0));stop();
        }
    }}
}
