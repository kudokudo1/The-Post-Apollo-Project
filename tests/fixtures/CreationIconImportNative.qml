import QtQuick
import QtTest
import Quickshell
import "widgets"
import "components"
ShellRoot {
    id:root
    // This isolated authoring fixture supplies explicit synthetic selections
    // after the actual import pointer. The separate common-picker native test
    // exercises the genuine Credenza browser and selection owner.
    QtObject {
        id: fixturePicker
        property var lease:null
        property int count:0
        function ownsGeneralPicker(owner){return !!lease&&lease.owner===owner}
        function cancelGeneralPick(owner,notify=true){
            if(!ownsGeneralPicker(owner))return false;
            const q=lease;lease=null;if(notify)q.canceled();return true;
        }
        function beginGeneralPick(owner,spec,accepted,canceled){
            if(lease||spec.mode!=="file"||!spec.extensions.includes("png"))return false;
            const n=count++,q={owner,accepted,canceled};lease=q;
            const directory=Quickshell.env("PA_CREATION_PICKER_ROOT")||Quickshell.env("HOME");
            const path=directory+"/"+(n===0?"selected.png":"invalid.png");
            const uri="file://"+path.split("/").map(encodeURIComponent).join("/");
            Qt.callLater(()=>{
                if(lease!==q)return;lease=null;
                if(n>=2)q.canceled();else q.accepted([uri]);
            });
            return true;
        }
    }
    Component.onCompleted:CredenzaFilePicker.endpoint=fixturePicker
    property int phase:0
    property int ticks:0
    property string retained:""
    property bool captured:false
    TestEvent {id:pointer}
    CreationStationIconDraft {id:draft}
    Window {
        id:window
        visible:true;width:860;height:360
        CreationStationIconCatalog {id:pane;anchors.fill:parent;draft:draft}
    }
    function find(item,name){
        if(!item)return null;
        if(item.objectName===name)return item;
        for(const child of item.children||[]){const f=find(child,name);if(f)return f;}
        return null;
    }
    function check(ok,label){if(!ok){console.error("ICON_IMPORT_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(name){const item=find(pane,name);return !!item&&item.visible&&pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    Timer {
        interval:180;repeat:true;running:true
        onTriggered:{
            if(++root.ticks>160){root.check(false,"timeout "+root.phase+" picking="+pane.picking+" notice="+draft.importNotice+" imported="+!!draft.importedIcon);return;}
            const art=root.find(pane,"creationStationIconSpecimen");
            if(!art)return;
            switch(root.phase){
            case 0:
                if(!art.previewReady)return;
                if(!root.check(root.click("creationStationIconRow_wand")&&draft.selectedId==="wand"
                    &&root.click("creationStationIconImport"),"actual catalog and import pointer"))return;
                root.phase++;break;
            case 1:
                if(pane.picking)return;
                if(!root.check(!!draft.importedIcon,"picker settled: "+draft.importNotice))return;
                if(!art.previewReady)return;
                if(!root.check(!!draft.importedIcon&&draft.importedSelected
                    &&draft.importedIcon.source.sha256===Quickshell.env("PA_ICON_EXPECTED_SHA")
                    &&draft.importedIcon.source.width===64&&draft.importedIcon.source.height===64,
                    "exact local PNG receipt and rendered preview"))return;
                root.retained=JSON.stringify(draft.importedIcon);
                if(!root.check(art.grabToImage(result=>root.captured=result.saveToFile(Quickshell.env("PA_ICON_CAPTURE")+"/icon.png")),"capture actual PNG pixels"))return;
                root.phase++;break;
            case 2:
                if(!root.captured)return;
                if(!root.check(root.click("creationStationIconRow_chair")&&!draft.importedSelected&&draft.selectedId==="chair"
                    &&root.click("creationStationIconImportPreview")&&draft.importedSelected
                    &&root.click("creationStationIconImport"),"independent bundled selection and explicit imported preview then malformed input"))return;
                root.phase++;break;
            case 3:
                if(pane.picking)return;
                if(!root.check(draft.importNotice==="INVALID PNG // KEPT"&&JSON.stringify(draft.importedIcon)===root.retained
                    &&draft.importedSelected&&root.click("creationStationIconImport"),"malformed PNG leaves exact previous receipt; actual cancel next"))return;
                root.phase++;break;
            case 4:
                if(pane.picking)return;
                if(!root.check(draft.importNotice==="SELECTION CANCELLED // KEPT"&&JSON.stringify(draft.importedIcon)===root.retained
                    &&art.previewReady,"actual chooser cancel retains prior preview"))return;
                window.width=620;window.height=145;root.phase++;break;
            case 5:{
                const a=root.find(pane,"creationStationIconListPanel"),b=root.find(pane,"creationStationIconPreviewPanel"),c=root.find(pane,"creationStationIconImportPanel");
                const list=root.find(pane,"creationStationIconList"),rail=root.find(pane,"creationStationIconScrollRail");
                if(!root.check(a.mapToItem(pane,a.width,0).x<b.mapToItem(pane,0,0).x&&b.mapToItem(pane,b.width,0).x<c.mapToItem(pane,0,0).x
                    &&list.mapToItem(pane,list.width,0).x<rail.mapToItem(pane,0,0).x
                    &&rail.scrollable&&pointer.mouseClick(rail,rail.width/2,rail.height-3,Qt.LeftButton,Qt.NoModifier,0),"compact 3-column and gutter; actual catalog scrollbar pointer"))return;
                root.phase++;break;
            }
            case 6:
                if(!root.check(root.find(pane,"creationStationIconList").contentY>0&&root.click("creationStationIconImportClear")
                    &&draft.importedIcon===null&&!draft.importedSelected&&draft.selectedId==="chair",
                    "catalog scroll and explicit clear returns selected bundled asset"))return;
                console.info("CREATION_ICON_IMPORT_NATIVE_PASS");Qt.callLater(()=>Qt.exit(0));break;
            }
        }
    }
}
