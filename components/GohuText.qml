import QtQuick

Text {
    id:glyph
    font.family: "GohuFont 11 Nerd Font Mono"
    // Ordinary display text joins the nearest shared document automatically.
    // A real gesture-bearing control or protected renderer can explicitly
    // exclude itself or its descendants. Existing manually owned readers
    // keep their own scope; no duplicate hit surfaces.
    property string documentSelectionRole:"auto" // auto | action | exclude | owned
    property string documentSelectionValue:text
    property bool documentSelectionDraftEligible:false
    property bool documentSelectionContextMenuAllowed:true
    property int manualDocumentSelectionCount:0
    readonly property var automaticSelectionOwner: findDocumentOwner()
    readonly property bool automaticSelectionAdmitted: !!automaticSelectionOwner
        && visible&&enabled&&opacity>0&&width>0&&height>0&&documentSelectionValue.length>0
        && (textFormat===Text.PlainText||documentSelectionValue.indexOf("<")<0)
        && (textFormat!==Text.RichText&&textFormat!==Text.MarkdownText)
        && (text===documentSelectionValue||documentSelectionValue.indexOf("<")<0)
        && (!truncated||(fontSizeMode===Text.FixedSize&&lineCount===1&&text===documentSelectionValue
            &&documentSelectionValue.indexOf("<")<0&&elide!==Text.ElideNone))
        && contentWidth<=width+1&&contentHeight<=height+1

    function findDocumentOwner(){
        if(documentSelectionRole==="exclude"||documentSelectionRole==="owned"||manualDocumentSelectionCount>0)return null;
        const isAction=documentSelectionRole==="action";
        let node=parent;
        while(node){
            if(node.opacity===0)return null;
            const role=node.documentSelectionRole;
            if(role==="exclude"||role==="owned"||(role==="control"&&!isAction))return null;
            // Never enroll an editable input/placeholder as ordinary display
            // content, even when its caller nests a GohuText inside the input.
            if(typeof node.cursorPosition==="number"&&typeof node.selectionStart==="number")return null;
            if(node.documentSelectionBoundary===true){
                const scope=node.documentSelectionOwner;
                return scope?.active&&scope.automaticScope?scope:null;
            }
            node=node.parent;
        }
        return null;
    }

    // Lazy URL avoids a static recursion: a selection menu itself renders
    // GohuText; its explicitly excluded control subtree never loads another
    // fragment. A hidden/ineligible label allocates no native text editor.
    Loader {
        id:automaticFragment
        anchors.fill:parent
        active:glyph.automaticSelectionAdmitted
        source:active?Qt.resolvedUrl("DocumentSelectionFragment.qml"):""
        onLoaded:{
            item.automatic=true;
            item.owner=Qt.binding(()=>glyph.automaticSelectionOwner);
            item.source=glyph;
            item.value=Qt.binding(()=>glyph.documentSelectionValue);
            item.draftEligible=Qt.binding(()=>glyph.documentSelectionDraftEligible);
            item.allowContextMenu=Qt.binding(()=>glyph.documentSelectionContextMenuAllowed);
            item.focusOnPlainTap=Qt.binding(()=>glyph.documentSelectionRole!=="action");
        }
    }
}
