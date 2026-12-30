import QtQuick
import QtQuick.Window
import "../../widgets" as W
Window {
    id:root;width:1120;height:790;visible:true;color:"#14101f"
    property bool settings:false
    property bool help:false
    W.SoulArtboardDraft{id:doc}
    W.SoulLayoutDraft{id:layout}
    W.SoulWorkspace{id:work;anchors.fill:parent;draft:layout;artboardDraft:doc;canvasArchive:null;editorOpen:root.settings;artboardOpen:false;helpOpen:root.help
        onEditorRequested:on=>root.settings=on
        onHelpRequested:on=>root.help=on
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
    function bindings(){return JSON.stringify({row:layout.shortcutDraft.rows.find(r=>r.id==="pencil").chord,pen:layout.penProfile.rightAction,observation:layout.penProfile.observation});}
    function pixel(){return layout.togglePixelBrush();}
    function rebind(){return layout.shortcutDraft.rebind("eyedropper",Qt.Key_Q,Qt.NoModifier);}
    function reset(){return layout.shortcutDraft.resetRow("eyedropper");}
}
