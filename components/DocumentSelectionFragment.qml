import QtQuick

// One explicitly admitted visible text source. Drag recognition is passive
// until the system drag threshold; the original action receives a normal
// click. No component-level editable or pointer-capturing text replacement.
Item {
    id: fragment
    property var owner: null
    property Item source: null
    property string value: source ? source.text : ""
    property int sequence: 0
    property bool automatic:false
    property bool focusOnPlainTap:false
    property bool allowContextMenu:true
    // Explicit private-reader-only inline rich adapter. The original Text
    // retains links and hit custody; the disabled native document supplies
    // only proved visible characters, caret geometry and selected paint.
    property bool richInlineEnabled:false
    property var richProbe:null
    signal richLinkActivated(string link)
    readonly property bool richInlineSupported: richInlineEnabled && !!richProbe && richProbe.proven
    readonly property bool richPaintActive:richInlineSupported && selected && !!richProbe.editor.selectedText.length
    function inlineCandidate(body,format){
        if(typeof body!=="string"||!body.length||body.length>4096
                || /[\x00-\x1f\u2028\u2029\u202a-\u202e\u2066-\u2069]/.test(body))return false;
        if(format===Text.MarkdownText){
            // No block layout, embedded HTML, resources or image parser.
            return !/[<>]/.test(body)&&! /!\s*\[/.test(body)
                && !/^\s*(?:#{1,6}\s|[-+*]\s|\d+[.)]\s|>|```|~~~|---|\*\*\*)/.test(body);
        }
        if(format===Text.RichText){
            const plain=body.replace(/<\/?(?:b|strong|i|em|u|s|strike|code)>/gi,"")
                .replace(/<a\s+href=(?:"https?:\/\/[^"<>\s]+"|'https?:\/\/[^'<>\s]+')>/gi,"")
                .replace(/<\/a>/gi,"");
            return !/[<>]/.test(plain);
        }
        return false;
    }
    property bool metricRequested:false
    property var manualSource:null
    property int rangeStart:0
    property int rangeEnd:0
    function prepareGeometry(){if(automatic)metricRequested=true;}
    function updateManualSource(){
        const next=!automatic&&owner?.active&&source&&typeof source.manualDocumentSelectionCount==="number"?source:null;
        if(next===manualSource)return;
        if(manualSource)manualSource.manualDocumentSelectionCount=Math.max(0,manualSource.manualDocumentSelectionCount-1);
        manualSource=next;
        if(manualSource)manualSource.manualDocumentSelectionCount++;
    }
    onSourceChanged:updateManualSource()
    onAutomaticChanged:updateManualSource()
    Connections{target:fragment.owner;ignoreUnknownSignals:true;function onActiveChanged(){fragment.updateManualSource()}}
    // An owning instrument must explicitly classify public explanatory text.
    property bool draftEligible: false
    readonly property bool safeElision: !!source && source.truncated
        && source.fontSizeMode===Text.FixedSize && source.lineCount===1
        && source.text===value && value.indexOf("<")<0 && source.elide!==Text.ElideNone
    readonly property string renderedValue: richInlineEnabled ? (richInlineSupported ? richProbe.plain : "") : safeElision ? elision.elidedText : value
    TextMetrics {
        id:elision
        text:fragment.safeElision ? fragment.value : ""
        font:fragment.source ? fragment.source.font : Qt.font({})
        elide:fragment.source ? fragment.source.elide : Text.ElideNone
        elideWidth:fragment.source ? fragment.source.width : 0
    }
    property var registeredOwner: null
    property bool selected: false
    property string selectedText: ""
    readonly property bool admitted: !!owner && owner.active && !!source
        && source.visible && source.enabled && source.width>0 && source.height>0
        && (!source.truncated || safeElision) && source.contentWidth<=source.width+1
        && source.contentHeight<=source.height+1 && renderedValue.length>0
        && (richInlineEnabled ? richInlineSupported : (source.textFormat===Text.PlainText || value.indexOf("<")<0))
    readonly property bool hitVisible: admitted && visibleRect().height>0 && visibleRect().width>0
    // Clip against the actual active viewport. Partially visible paragraphs
    // can still be selected; Ctrl+A includes logical offscreen document
    // fragments, never inactive/hidden or truncated controls.
    function visibleRect() {
        if (!owner || !source) return Qt.rect(0,0,0,0);
        const epoch=owner.geometryEpoch;
        const p=source.mapToItem(owner,0,0);
        let l=p.x,t=p.y,r=l+source.width,b=t+source.height;
        let item=source.parent;
        while(item && item!==owner.documentRoot) {
            if (!item.visible || !item.enabled) return Qt.rect(0,0,0,0);
            if (item.clip) {
                const q=item.mapToItem(owner,0,0);
                l=Math.max(l,q.x);t=Math.max(t,q.y);
                r=Math.min(r,q.x+item.width);b=Math.min(b,q.y+item.height);
            }
            item=item.parent;
        }
        if (item!==owner.documentRoot) return Qt.rect(0,0,0,0);
        return Qt.rect(l,t,Math.max(0,r-l),Math.max(0,b-t));
    }
    function scopeRect() { return visibleRect(); }
    function register() {
        if (registeredOwner===owner) return;
        if (registeredOwner) registeredOwner.remove(fragment);
        registeredOwner=owner;
        if (owner) owner.add(fragment);
    }
    onOwnerChanged:{register();updateManualSource();}
    Component.onCompleted:{register();updateManualSource();}
    Component.onDestruction:{
        if(manualSource)manualSource.manualDocumentSelectionCount=Math.max(0,manualSource.manualDocumentSelectionCount-1);
        if(registeredOwner)registeredOwner.remove(fragment);
    }
    onRenderedValueChanged: if (selected && owner) owner.clear()
    onValueChanged: if (richInlineEnabled && selected && owner) owner.clear()
    onAdmittedChanged: if (!admitted && selected && owner) owner.clear()
    // Resizing a selected renderer invalidates the caret geometry. Scroll
    // changes are separately reported by the actual viewport owner.
    Connections {
        target:fragment.source
        function onWidthChanged() { if(fragment.selected && fragment.owner) fragment.owner.geometryChanged(); }
        function onHeightChanged() { if(fragment.selected && fragment.owner) fragment.owner.geometryChanged(); }
    }
    // Use a genuine geometry match for partial endpoints; labels rendered
    // with fit/style or unproven spacing use whole visible fragment only.
    readonly property bool precise:richInlineEnabled ? richInlineSupported : !!metric.item && metric.item.proven
    readonly property var preciseEditor: precise ? (richInlineEnabled ? richProbe.editor : metric.item.editor) : null
    function offsetAt(p) {
        const local=source.mapFromItem(owner,p.x,p.y);
        if (precise) {
            const q=preciseEditor.mapFromItem(owner,p.x,p.y);
            return preciseEditor.positionAt(q.x,q.y);
        }
        return local.x<source.width/2 ? 0 : renderedValue.length;
    }
    function reset() {
        selected=false; selectedText="";rangeStart=0;rangeEnd=0;
        if (metric.item) metric.item.editor.deselect();
        if(richProbe)richProbe.editor.deselect();
        if(automatic)metricRequested=false;
    }
    function setRange(first,last) {
        if (first===last) { reset(); return; }
        if (!precise) { first=0; last=renderedValue.length; }
        rangeStart=first;rangeEnd=last;
        selectedText=renderedValue.substring(first,last);
        selected=selectedText.length>0;
        if(automatic&&selected)metricRequested=true;
        if (precise) preciseEditor.select(first,last);
    }
    // This fragment stays in the original content tree (including its
    // clipping and scrolling). A selection never paints hidden descendants.
    // The host admits only text-only navigation buttons with no drag
    // actions; their original click remains owned by the button.
    anchors.fill: parent
    visible: !!owner && owner.active
    Loader {
        id: metric
        parent: fragment.source ?? fragment
        anchors.fill: parent
        active: !fragment.richInlineEnabled && fragment.visible && !!fragment.source
            && (!fragment.automatic||fragment.metricRequested||fragment.selected)
            && !fragment.source.truncated && fragment.source.fontSizeMode===Text.FixedSize
            && fragment.source.text===fragment.value
            && fragment.source.textFormat!==Text.RichText && fragment.value.indexOf("<")<0
        sourceComponent: fragment.source && fragment.source.lineHeight===1.25 ? spaced : plain
        onLoaded:if(fragment.selected&&fragment.precise)item.editor.select(fragment.rangeStart,fragment.rangeEnd)
    }
    Component {
        id: spaced
        SpacedReadonlyText {
            surface: fragment.source
            editor.selectByMouse: false
            editor.activeFocusOnPress: false
            editor.persistentSelection: true
        }
    }
    Component {
        id: plain
        Item {
            readonly property alias editor: edit
            readonly property bool proven: fragment.source.lineHeight===1
                && edit.lineCount===fragment.source.lineCount
                && Math.abs(edit.contentWidth-fragment.source.contentWidth)<0.5
                && Math.abs(edit.contentHeight-fragment.source.contentHeight)<0.5
            TextEdit {
                id: edit
                anchors.fill: parent
                readOnly:true
                persistentSelection:true
                selectByMouse:false
                activeFocusOnPress:false
                activeFocusOnTab:false
                text:fragment.value
                textFormat:TextEdit.PlainText
                font:fragment.source.font
                color:"transparent"
                opacity: selectedText.length ? 1 : 0
                selectionColor:Colors.magenta
                selectedTextColor:Colors.black
                horizontalAlignment:fragment.source.horizontalAlignment
                verticalAlignment:fragment.source.verticalAlignment
                wrapMode:fragment.source.wrapMode
            }
        }
    }
    Rectangle {
        parent: fragment.source ?? fragment
        anchors.fill: parent
        color:"#70ff00ff"
        visible:fragment.selected && !fragment.precise && fragment.selectedText===fragment.renderedValue
    }
    DragHandler {
        id: drag
        enabled:fragment.hitVisible
        target:null
        acceptedButtons:Qt.LeftButton
        acceptedDevices:PointerDevice.Mouse | PointerDevice.TouchPad
        grabPermissions:PointerHandler.CanTakeOverFromItems | PointerHandler.CanTakeOverFromHandlersOfDifferentType
        onActiveChanged: {
            if (!active) return;
            const a=fragment.mapToItem(fragment.owner,centroid.pressPosition.x,centroid.pressPosition.y);
            if (fragment.owner.begin(fragment,a))
                fragment.owner.extend(fragment.mapToItem(fragment.owner,centroid.position.x,centroid.position.y));
        }
        onCentroidChanged: if (active && fragment.owner)
            fragment.owner.extend(fragment.mapToItem(fragment.owner,centroid.position.x,centroid.position.y))
    }
    TapHandler {
        enabled:fragment.hitVisible && fragment.selected && fragment.allowContextMenu
        acceptedButtons:Qt.RightButton
        acceptedDevices:PointerDevice.Mouse | PointerDevice.TouchPad
        gesturePolicy:TapHandler.DragThreshold
        onTapped: eventPoint => fragment.owner.openMenu(fragment.mapToItem(fragment.owner,eventPoint.position.x,eventPoint.position.y))
    }
    TapHandler {
        enabled:fragment.hitVisible
        acceptedButtons:Qt.LeftButton
        acceptedDevices:PointerDevice.Mouse | PointerDevice.TouchPad
        gesturePolicy:TapHandler.DragThreshold
        onPressedChanged:if(pressed)fragment.prepareGeometry()
        onTapped: eventPoint => {
            // The native Text remains the link hit-map even while its paint
            // is replaced by the selected readonly document. Emit only on
            // this stationary tap, never on a drag or selection extension.
            const p=fragment.source.mapFromItem(fragment,eventPoint.position.x,eventPoint.position.y);
            const link=fragment.richInlineSupported?fragment.source.linkAt(p.x,p.y):"";
            fragment.owner.clear();
            if (fragment.focusOnPlainTap||fragment.source===fragment.parent) fragment.owner.forceActiveFocus(Qt.MouseFocusReason);
            if(link)fragment.richLinkActivated(link);
        }
    }
}
