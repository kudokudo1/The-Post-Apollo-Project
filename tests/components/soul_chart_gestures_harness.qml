import QtQuick
import QtQuick.Window
import "../../widgets" as W
Window {
    id:root;width:1120;height:790;visible:true;color:"#14101f"
    W.SoulArtboardDraft{id:doc}
    W.SoulLayoutDraft{id:layout}
    W.SoulWorkspace{id:work;anchors.fill:parent;draft:layout;artboardDraft:doc;canvasArchive:null;editorOpen:false;artboardOpen:false;helpOpen:false
        TextInput{objectName:"eyedropperText";x:400;y:35;width:130;height:24;z:100;color:"white";text:""}
    }
    Item{objectName:"soulTestHeader";anchors.top:parent.top;width:90;height:20;z:300;activeFocusOnTab:true
        Keys.onPressed:event=>work.routePanelShortcut(event)
    }
    function setHelp(value){work.helpOpen=value;}
    function walk(i,name){if(i.objectName===name)return i;for(const c of i.children){const r=walk(c,name);if(r)return r;}return null;}
    function point(x,y){const v=walk(work,"soulWorkspaceViewport"),b=doc.selectedBoard,p=v.screenAt(b.x+x,b.y+y);return v.mapToItem(root.contentItem,p.x,p.y);}
    function prep(){return doc.beginStroke(25,25,"#ff0000",12,100,"pencil")&&doc.appendStroke(50,25)&&doc.commitStroke()&&layout.setStroke("1:1","thickness",37);}
    function state(){return JSON.stringify({tool:layout.paneOneActiveButton,temp:layout.temporaryEyedropper,hex:layout.colorDraft.selectedHex,alpha:layout.colorDraft.selectedAlpha,thickness:layout.activeStroke.thickness,marks:doc.selectedLayer(doc.selectedBoard).content.length,figure:layout.figureMode,stamp:layout.stampShape,history:layout.colorDraft.colorHistory.length});}
    function selection(){return JSON.stringify(doc.activeRegion);}
    function makeRegion(){return doc.beginLasso(20,20)&&doc.appendLasso(55,20)&&doc.appendLasso(55,55)&&doc.appendLasso(20,55)&&doc.finishLasso();}
    function pending(){return JSON.stringify(doc.pendingStroke?.mark??null);}
    function records(){return JSON.stringify(doc.selectedLayer(doc.selectedBoard).content);}
    function pixel(){return layout.togglePixelBrush();}
    function rebind(){return layout.shortcutDraft.rebind("eyedropper",Qt.Key_Q,Qt.NoModifier);}
    function reset(){return layout.shortcutDraft.resetRow("eyedropper");}
}
