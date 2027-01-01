import QtQuick
import QtQuick.Window
import "../../widgets" as W
Window {
    id:root;width:1120;height:790;visible:true;color:"#14101f"
    W.SoulArtboardDraft{id:doc}
    W.SoulLayoutDraft{id:layout}
    W.SoulWorkspace{id:work;anchors.fill:parent;draft:layout;artboardDraft:doc;canvasArchive:null;editorOpen:false;artboardOpen:false;helpOpen:false
        onHelpRequested:on=>helpOpen=on
        TextInput{objectName:"eyedropperText";x:400;y:35;width:130;height:24;z:100;color:"white";text:""}
    }
    Item{objectName:"soulTestHeader";anchors.top:parent.top;width:90;height:20;z:300;activeFocusOnTab:true
        Keys.onPressed:event=>work.routePanelShortcut(event)
    }
    function setSkySettings(){work.editorOpen=true;return layout.setWorkspaceBackground({mode:"random"});}
    function skyState(){const sky=walk(work,"soulWorkspaceSky"),r=sky?walk(sky,"soulWorkspaceAstroReader"):null;return JSON.stringify({settings:work.editorOpen,visible:!!sky?.visible,reader:!!r,mode:layout.workspaceBackground.mode});}
    function closeSkySettings(){work.editorOpen=false;layout.setWorkspaceBackground({mode:"grid"});}
    function arrowWitness(){const c=walk(work,"soulSnapGestureDropdown"),a=walk(c,"soulComboArrow");return JSON.stringify({w:a.width,h:a.height,ow:a.opticalWidth,oh:a.opticalHeight,scale:a.opticalScale,b:a.glyphBounds});}
    function scrollHandle(name){const b=walk(work,name),h=b.handleItem,p=h.mapToItem(root.contentItem,h.width/2,h.height/2);return JSON.stringify({x:h.x,y:h.y,sx:p.x,sy:p.y});}
    function prepareRail(){layout.setRailVisible("upper-2",true);layout.setPaneMode(3,2);}
    function placementState(){return JSON.stringify({kind:work.placingKind,preview:work.placementPreview,rail:layout.paneLocation(3)});}
    function resetHotkeys(){layout.shortcutDraft.resetRow("open-hotkeys");}
    function setHelp(value){work.helpOpen=value;}
    function walk(i,name){if(i.objectName===name)return i;for(const c of i.children){const r=walk(c,name);if(r)return r;}return null;}
    function point(x,y){const v=walk(work,"soulWorkspaceViewport"),b=doc.selectedBoard,p=v.screenAt(b.x+x,b.y+y);return v.mapToItem(root.contentItem,p.x,p.y);}
    function prep(){return doc.beginStroke(25,25,"#ff0000",12,100,"pencil")&&doc.appendStroke(50,25)&&doc.commitStroke()&&layout.setStroke("1:1","thickness",37);}
    function state(){return JSON.stringify({help:work.helpOpen,tool:layout.paneOneActiveButton,temp:layout.temporaryEyedropper,hex:layout.colorDraft.selectedHex,alpha:layout.colorDraft.selectedAlpha,thickness:layout.activeStroke.thickness,marks:doc.selectedLayer(doc.selectedBoard).content.length,history:layout.colorDraft.colorHistory.length});}
    function rebind(){return layout.shortcutDraft.rebind("eyedropper",Qt.Key_Q,Qt.NoModifier);}
    function reset(){return layout.shortcutDraft.resetRow("eyedropper");}
}
