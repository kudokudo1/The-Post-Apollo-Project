import QtQuick
import QtTest
import Quickshell
import "widgets"

ShellRoot {
    id:root
    property int phase:0
    property int ticks:0
    TestEvent{id:pointer}
    CreationStationPaletteDraft{id:palette}
    CreationStationFontDraft{id:font;paletteDraft:palette}
    Window {
        visible:true;width:1080;height:330
        CreationStationFontCatalog{id:pane;anchors.fill:parent;draft:font}
    }
    function find(item,name){
        if(item.objectName===name)return item;
        for(const child of item.children||[]){const result=find(child,name);if(result)return result;}
        return null;
    }
    function click(name){
        const item=find(pane,name);
        return !!item&&pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0);
    }
    function check(ok,label){
        if(!ok){console.error("FONT_IMPORT_FAIL",label);Qt.callLater(()=>Qt.exit(1));}
        return ok;
    }
    Timer {
        interval:180;repeat:true;running:true
        onTriggered:{
            if(++root.ticks>120){root.check(false,"timeout "+root.phase+" "+font.importedStatus);return;}
            const panel=root.find(pane,"creationStationFontImportPanel");
            if(!panel)return;
            switch(root.phase){
            case 0:
                if(!root.check(root.click("creationStationFontImport"),"pointer import"))return;
                root.phase++;break;
            case 1:
                if(panel.picking)return;
                if(!root.check(font.importedCandidate?.aliases.includes("Post Apollo Synthetic Font Witness")&&!font.importedActive,"actual selected bytes "+font.importedStatus))return;
                if(!root.check(root.click("creationStationFontImportPreview"),"pointer preview"))return;
                root.phase++;break;
            case 2:
                if(font.importedLoading)return;
                const plain=root.find(pane,"creationStationFontSample"),fx=root.find(pane,"creationStationFontEffectsSample");
                if(!root.check(font.importedActive&&font.importedFamily==="Post Apollo Synthetic Font Witness"
                    && plain.font.family===font.importedFamily&&fx.font.family===font.importedFamily
                    && pane.familyRows.indexOf(font.importedFamily)<0,"actual native preview "+font.importedStatus))return;
                if(!root.check(root.click("creationStationFontImport"),"pointer invalid import"))return;
                root.phase++;break;
            case 3:
                if(panel.picking)return;
                if(!root.check(font.importedStatus==="INVALID FONT"&&font.importedActive,"invalid selection refused "+font.importedStatus))return;
                if(!root.check(root.click("creationStationFontImport"),"pointer cancellation"))return;
                root.phase++;break;
            case 4:
                if(panel.picking)return;
                if(!root.check(font.importedStatus==="SELECTION CANCELLED"&&font.importedActive,"cancel retained "+font.importedStatus))return;
                if(!root.check(pane.selectFamily("")&&!font.importedActive,"return to existing font"))return;
                console.info("CREATION_FONT_IMPORT_NATIVE_PASS");Qt.callLater(()=>Qt.exit(0));break;
            }
        }
    }
}
