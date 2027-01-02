import QtQuick
import QtQuick.Window
import QtTest
import Quickshell
import "widgets"
import "components"
ShellRoot {
    id:root
    property int phase:0
    property int ticks:0
    property int done:0
    property var chosenRgb:null
    property var chosenPrint:null
    property int customCalls:0
    Component.onCompleted:CredenzaFilePicker.endpoint=picker
    QtObject{id:picker;function ownsGeneralPicker(owner){return false;}function cancelGeneralPick(owner,notify){return false;}function beginGeneralPick(owner,spec,accepted,canceled){root.customCalls++;Qt.callLater(()=>accepted([Quickshell.env("PA_CUSTOM_ICC_URI")]));return true;}}
    property var savedRef:null
    property string selectedIdBefore:""
    TestEvent{id:pointer}
    SoulArtboardDraft{id:documentOwner}
    SoulLayoutDraft{id:layout}
    SoulCanvasArchiveReader{id:archiveOwner;doc:documentOwner}
    SoulArtboardDraft{id:coldDocument}
    SoulCanvasArchiveReader{id:coldArchive;doc:coldDocument}
    Window{
        id:win;title:"PRIVATE SOUL ICC CATALOG";width:1000;height:940;visible:true
        SoulArtboardViewport{id:view;doc:documentOwner;drawingTools:layout;width:200;height:200;visible:false}
        // Headless renderer is software. The actual working owner is admitted
        // for profile-lifecycle proof only; GPU color correctness is already a
        // distinct native ICC witness and is not asserted by this fixture.
        SoulWorkingProfileSession{id:actualWorking;document:documentOwner;rendererAvailable:true}
        Item{id:canvasAdapter;width:200;height:200;visible:false;property var workingProfile:actualWorking;property var drawingTools:layout
            function logicalAt(x,y){return view.logicalAt(x,y);}
            function createCanvas(...args){return view.createCanvas(...args);}
        }
        Loader{id:host;anchors.fill:parent;active:true;sourceComponent:SoulCanvasNewDialog{
            doc:documentOwner;canvas:canvasAdapter;archive:archiveOwner
            onCreated:root.done++
        }}
    }
    function find(i,name){if(!i)return null;if(i.objectName===name)return i;for(const c of i.children||[]){const v=find(c,name);if(v)return v;}return null;}
    function check(ok,msg){if(!ok){console.error("SOUL_ICC_FAIL",phase,msg,archiveOwner.notice,actualWorking.notice,host.item?.notice);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(i){return i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function row(combo,key){return find(combo.popup.contentItem,combo.objectName+"Option_"+key)}
    function reopen(){host.active=false;Qt.callLater(()=>host.active=true);}
    Timer{interval:200;repeat:true;running:true;onTriggered:{
        if(++root.ticks>260){root.check(false,"timeout");return;}const d=host.item;if(!d||!d.settingsHydrated)return;
        const rgb=find(d,"soulNewWorkingRgbCatalog"),print=find(d,"soulNewPrintCmykCatalog");
        if(root.phase===0){if(!root.check(d.rgbChoiceIndex===0&&!d.workingDraft&&rgb.enabled,"default sRGB"))return;
            root.click(rgb);root.phase=1;return;}
        if(root.phase===1){if(!d.profileRows.length)return;root.chosenRgb=d.profileRows.find(p=>p.space==="RGB"&&p.available);root.chosenPrint=d.profileRows.find(p=>p.space==="CMYK"&&p.available);if(!root.check(!!root.chosenRgb&&!!root.chosenPrint,"real local catalog profiles"))return;const missing=d.profileRows.find(p=>p.space==="RGB"&&!p.available);const unavailable=row(rgb,missing.id);if(!unavailable)return;
            if(!root.check(!unavailable.enabled,"missing profile disabled"))return;root.click(unavailable);
            if(!root.check(!d.workingDraft&&d.rgbChoiceIndex===0,"missing choice unchanged"))return;
            const option=row(rgb,root.chosenRgb.id);if(!option)return;root.click(option);root.phase=2;return;}
        if(root.phase===2){if(!d.workingDraft)return;if(!root.check(d.workingDraft.profile.digest===root.chosenRgb.digest&&d.workingCatalogId===root.chosenRgb.id,"actual exact stage receipt"))return;
            root.click(find(d,"soulNewChooseWorkingRgb"));root.phase=11;return;}
        if(root.phase===11){if(actualWorking.busy||!root.customCalls||d.workingCatalogId!=="")return;if(!root.check(!!d.workingDraft&&root.customCalls===1,"exact existing local ICC picker callback"))return;root.click(rgb);root.phase=12;return;}
        if(root.phase===12){const option=row(rgb,root.chosenRgb.id);if(!option)return;root.click(option);root.phase=13;return;}
        if(root.phase===13){if(actualWorking.busy||d.workingCatalogId!==root.chosenRgb.id)return;root.selectedIdBefore=documentOwner.selectedId;root.click(find(d,"soulNewOkay"));root.phase=3;return;}
        if(root.phase===3){if(root.done!==1)return;if(!root.check(documentOwner.selectedId!==root.selectedIdBefore&&documentOwner.selectedBoard.workingProfile?.digest===root.chosenRgb.digest,"new actual RGB canvas embeds catalog profile"))return;
            if(!root.check(archiveOwner.saveSelected(true,"ICC Catalog Fixture"),"actual archive save"))return;root.phase=4;return;}
        if(root.phase===4){if(archiveOwner.busy)return;root.savedRef=documentOwner.selectedBoard.archiveRef;if(!root.check(!!root.savedRef,"archive exact ref"))return;
            if(!root.check(coldArchive.open(root.savedRef),"cold archive re-open request"))return;root.phase=5;return;}
        if(root.phase===5){if(coldArchive.busy)return;if(!root.check(coldDocument.selectedBoard.workingProfile?.digest===root.chosenRgb.digest,"cold archive exact working profile"))return;
            root.reopen();root.phase=6;return;}
        if(root.phase===6){if(!root.check(!d.workingDraft&&d.rgbChoiceIndex===0,"fresh New defaults sRGB"))return;
            d.colorExpression="CMYK";root.phase=7;return;}
        if(root.phase===7){if(!print.visible)return;root.click(print);root.phase=8;return;}
        if(root.phase===8){const option=row(print,root.chosenPrint.id);if(!option)return;root.click(option);root.phase=9;return;}
        if(root.phase===9){if(!root.check(d.printCatalog?.digest===root.chosenPrint.digest&&!d.workingDraft,"CMYK choice separate"))return;
            root.click(find(d,"soulNewOkay"));root.phase=10;return;}
        if(root.phase===10){if(root.done!==2)return;const mark=documentOwner.printMark(documentOwner.selectedBoard);if(!root.check(documentOwner.selectedBoard.metadata.colorExpression==="CMYK"&&!documentOwner.selectedBoard.workingProfile&&mark?.cmyk?.profileSha256===root.chosenPrint.digest,"actual native CMYK separation profile"))return;
            console.info("SOUL_ICC_NATIVE_PASS",root.chosenRgb.name,root.chosenPrint.name);Qt.quit();}
    }}
}
