import QtQuick

// Explicit document scope. Fragments are registered by the owning
// instrument, not discovered from arbitrary descendants or hidden text.
FocusScope {
    id: scope
    objectName: "postApolloDocumentSelection"
    property var fragments: []
    // Automatic chassis scopes use the actual visual content tree's
    // ordered children, not asynchronous registration order. Explicit
    // published readers keep their owner-supplied sequence unchanged.
    property bool automaticScope:false
    // Virtualized private readers admit only the currently visible entries.
    property bool visibleFragmentsOnly:false
    property Item documentRoot:parent
    function visualOrder(fragment){
        const path=[];let node=fragment.source;
        while(node&&node!==documentRoot){
            const host=node.parent;if(!host)return [];
            let index=-1;
            for(let i=0;i<host.children.length;i++)if(host.children[i]===node){index=i;break;}
            if(index<0)return [];
            path.unshift(index);
            node=host;
        }
        return node===documentRoot?path:[];
    }
    function compareVisual(x,y){
        const n=Math.min(x.length,y.length);
        for(let i=0;i<n;i++)if(x[i]!==y[i])return x[i]-y[i];
        return x.length-y.length;
    }
    property var anchorFragment: null
    property int anchorOffset: 0
    property string selectedText: ""
    property bool sessionEnabled: true
    property var selectedTextDraftHandoff: null
    property var copyLoadedTranscript: null
    readonly property bool selectionDraftEligible: fragments.some(f=>f&&f.selected)
        && fragments.every(f=>!f||!f.selected||f.draftEligible)
    // Source visibility can change without destruction. Read it afresh on
    // each gesture; scroll clipping affects endpoints, not document scope.
    property int geometryEpoch: 0
    function geometryChanged() { geometryEpoch++; clear(); }
    function openMenu(p) {
        if ((!active || !selectedText.length) && typeof copyLoadedTranscript!=="function") return;
        if(selectedText.length)clipboard.selectAll();
        contextMenu.openAt(p.x,p.y);
    }
    readonly property bool active: sessionEnabled && visible && enabled
    function add(fragment) {
        if (fragments.indexOf(fragment) < 0) fragments = fragments.concat([fragment]);
    }
    function remove(fragment) {
        if (anchorFragment === fragment || fragment.selected) clear();
        fragments = fragments.filter(f => f && f !== fragment);
    }
    function clear() {
        for (const f of fragments) if (f) f.reset();
        if (contextMenu) contextMenu.closeMenu();
        anchorFragment = null;
        selectedText = "";
    }
    onActiveChanged: if (!active) clear()
    onWidthChanged: geometryChanged()
    onHeightChanged: geometryChanged()
    function admitted() {
        const activeFragments=fragments.filter(f=>f&&f.admitted&&(!visibleFragmentsOnly||f.hitVisible));
        if(!automaticScope)return activeFragments.sort((a,b)=>a.sequence-b.sequence);
        return activeFragments.map(f=>({fragment:f,path:visualOrder(f)}))
            .filter(row=>row.path.length>0)
            .sort((a,b)=>compareVisual(a.path,b.path)).map(row=>row.fragment);

    }
    function begin(fragment, p) {
        clear();
        if (!active || !fragment.admitted || !fragment.hitVisible) return false;
        anchorFragment = fragment;
        fragment.prepareGeometry();
        anchorOffset = fragment.offsetAt(p);
        forceActiveFocus(Qt.MouseFocusReason);
        return true;
    }
    function extend(p) {
        if (!anchorFragment || !active) return;
        const list = admitted();
        const from = list.indexOf(anchorFragment);
        if (from < 0) { clear(); return; }
        let to = -1, nearest = Infinity;
        for (let i=0;i<list.length;i++) {
            if (!list[i].hitVisible) continue;
            const r=list[i].scopeRect();
            const dx=Math.max(r.x-p.x,0,p.x-r.x-r.width);
            const dy=Math.max(r.y-p.y,0,p.y-r.y-r.height);
            const d=dx*dx+dy*dy;
            if (d<nearest) { nearest=d; to=i; }
        }
        if (to<0) return;
        list[to].prepareGeometry();
        const offset=list[to].offsetAt(p);
        const forward=from<to || (from===to && anchorOffset<=offset);
        const a=Math.min(from,to), b=Math.max(from,to);
        let parts=[];
        for (let i=0;i<list.length;i++) {
            const f=list[i];
            if (i<a || i>b) { f.reset(); continue; }
            const first=i===a && f.precise ? (forward ? anchorOffset : offset) : 0;
            const last=i===b && f.precise ? (forward ? offset : anchorOffset) : f.renderedValue.length;
            f.setRange(first,last);
            if (f.selectedText.length) parts.push(f.selectedText);
        }
        selectedText=parts.join("\n");
    }
    function selectAll() {
        clear();
        let parts=[];
        for (const f of admitted()) {
            f.setRange(0,f.renderedValue.length);
            if (f.selectedText.length) parts.push(f.selectedText);
        }
        selectedText=parts.join("\n");
        forceActiveFocus();
    }
    function copy() {
        if (!active || selectedText.length===0) return;
        clipboard.selectAll();
        clipboard.copy();
    }
    // Plain-text clipboard only. It never receives focus or participates in
    // hit testing; no persisted record, implicit routing, or write.
    TextEdit { id: clipboard; visible:false; readOnly:true; text:scope.selectedText; textFormat:TextEdit.PlainText }
    TextInteractionMenu {
        id: contextMenu
        anchors.fill: parent
        pointerMenuEnabled: false
        textTarget: clipboard
        copySelection: scope.copy
        selectAllAction: scope.selectAll
        selectedTextDraftHandoff: scope.selectedTextDraftHandoff
        copyLoadedTranscript: scope.copyLoadedTranscript
        enabled: (scope.active && scope.selectedText.length>0) || typeof scope.copyLoadedTranscript==="function"
    }
    // Retire an old highlight on a new left press anywhere in this document.
    // The temporary transparent observer sits above content so even controls
    // that take an exclusive grab are seen first. PointHandler takes only a
    // passive grab; the underlying control, editor or drag keeps ownership.
    // The context menu is excluded so COPY and draft actions keep their text.
    Item {
        parent: scope.documentRoot
        anchors.fill: parent
        z: 100000
        visible: scope.active && scope.selectedText.length>0 && !contextMenu.menuOpen
        PointHandler {
            acceptedButtons: Qt.LeftButton
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onActiveChanged: if (active) scope.clear()
        }
    }
    // A native editor may take an exclusive press before a passive observer
    // receives the tap. Losing this reader's focus retires its old highlight,
    // except when the reader itself opened the selected-text context menu.
    onActiveFocusChanged: if (!activeFocus && selectedText.length && !contextMenu.menuOpen) clear()
    function handleKey(event) {
        if (!active) return;
        if (event.matches(StandardKey.Copy) && selectedText.length) { copy(); event.accepted=true; }
        else if (event.matches(StandardKey.SelectAll)) { selectAll(); event.accepted=true; }
        else if (event.key===Qt.Key_Escape && selectedText.length) { clear(); event.accepted=true; }
    }
    Keys.onPressed: event => scope.handleKey(event)
}
