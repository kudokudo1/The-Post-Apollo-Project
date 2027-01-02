import QtQuick
import QtQuick.Controls as Controls
import "../components"
import "CreationStationPickerIcons.js" as PickerIcons

// Native ComboBox retains pointer, keyboard, selection, popup dismissal and
// accessibility semantics. Only the face, rows and popup chassis are themed.
Controls.ComboBox {
    id: box
    property var starGroups: []
    property var optionEnabled:null // Optional per-row admission; existing menus unchanged.
    // Explicit Soul top-menu opt-in; Network and other existing callers stay unchanged.
    property bool semanticMenuInk:false
    property bool colorModelInk:false
    property bool unitInk:false
    property bool squareSwatches: false
    property string optionPrefix:objectName+"Option_"
    property string optionIdRole:""
    property int optionIndexOffset:0
    property int indicatorWidth:16
    // Respect compact callers while preserving actual arrow ink and label budget.
    readonly property real actualIndicatorWidth:Math.max(1,Math.min(width*.43,Math.max(14,indicatorWidth)))
    function optionCaption(value){return textRole&&typeof value==="object"?String(value[textRole]??""):String(value);}
    function optionName(index,value){return optionPrefix+(optionIdRole&&typeof value==="object"?String(value[optionIdRole]):index+optionIndexOffset);}
    // A real complete chassis input surface, above decorative Text/Canvas.
    // Native ComboBox still owns keyboard selection, delegateModel and signal.
    MouseArea{
        anchors.fill:parent;z:100;enabled:box.enabled;acceptedButtons:Qt.LeftButton
        preventStealing:true;hoverEnabled:true;cursorShape:Qt.PointingHandCursor
        property bool wasOpen:false
        onPressed:mouse=>{wasOpen=box.popup.visible;box.forceActiveFocus();}
        onClicked:if(wasOpen)box.popup.close();else box.popup.open()
    }
    property real minimumPopupWidth:starGroups.length>0?210:150
    font.family: "GohuFont 11 Nerd Font Mono"
    font.pixelSize:10
    leftPadding:4
    rightPadding:actualIndicatorWidth+4
    topPadding:0
    bottomPadding:0
    function starsAt(index) { return starGroups[index] || []; }

    component InkStars: Row {
        property var inks: []
        spacing:1
        Repeater {
            model:parent.inks
            Canvas {
                required property color modelData
                width:10;height:12
                onModelDataChanged:requestPaint()
                onAvailableChanged:if(available)requestPaint()
                onPaint:{
                    const c=getContext("2d");
                    c.clearRect(0,0,width,height);
                    c.fillStyle=modelData
                    if(box.squareSwatches){c.fillRect(.5,1.5,9,9);c.strokeStyle=Colors.white;c.lineWidth=1;c.strokeRect(.5,1.5,9,9);return;}
                    PickerIcons.traceSolarStar(c,width/2,height/2,4.5);c.fill();
                    // Preserve the actual dark swatch ink, but make it legible.
                    if(modelData.r+modelData.g+modelData.b<.5){
                        c.strokeStyle=Colors.white;c.lineWidth=.65;c.stroke();
                    }
                }
            }
        }
    }
    component InkLabel: Item {
        id:inkLabel
        property string caption:""
        property var inks:[]
        property color ink:Colors.white
        InkStars {
            id:stars
            anchors.left:parent.left;anchors.verticalCenter:parent.verticalCenter
            inks:parent.inks
            visible:inks.length>0 && parent.width>=42
        }
        PrismTextGlow { visible:!box.semanticMenuInk;labelItem:label; strength:.3;solidColorEnabled:true;solidColor:label.color }
        GohuText {
            id:label
            visible:!box.semanticMenuInk
            anchors.left:stars.visible?stars.right:parent.left
            anchors.leftMargin:stars.visible?3:0
            anchors.right:parent.right;anchors.verticalCenter:parent.verticalCenter
            height:parent.height;verticalAlignment:Text.AlignVCenter
            text:parent.caption;color:parent.ink;font.pixelSize:10;elide:Text.ElideRight
        }
        Loader{active:box.semanticMenuInk;anchors.fill:label;sourceComponent:SoulMenuHashText{objectName:"soulComboSemanticInk";text:inkLabel.caption;color:inkLabel.ink;font.pixelSize:10;verticalAlignment:Text.AlignVCenter;elide:Text.ElideRight;surfaceSelectable:false;modelInk:box.colorModelInk;unitLabel:box.unitInk}}
    }
    background: Rectangle {
        color:Colors.dark
        border.width:1
        border.color:box.popup.visible?Colors.magenta:box.hovered||box.activeFocus?Colors.yellow:Colors.rose
        Loader{anchors.fill:parent;z:-1;active:box.semanticMenuInk;sourceComponent:HaloGlow{glowEnabled:box.visible;spread:VisualLanguage.modeCloseSpread/3;blur:2;baseOpacity:VisualLanguage.modeCloseActiveOpacity;glowStrength:.28;color:box.background.border.color}}
    }
    contentItem: InkLabel {
        caption:box.displayText
        inks:box.starsAt(box.currentIndex)
        ink:Colors.white
    }
    indicator: SoulDropdownArrow {
        x:box.width-width-2;y:0;width:box.actualIndicatorWidth;height:box.height
        expanded:box.popup.visible
        ink:box.popup.visible?Colors.magenta:Colors.yellow
    }
    delegate: Controls.ItemDelegate {
        id:row
        required property int index
        required property var modelData
        objectName:box.optionName(index,modelData)
        width:list.width;height:27
        text:box.optionCaption(modelData)
        enabled:typeof box.optionEnabled!=="function"||box.optionEnabled(modelData,index)
        opacity:enabled?1:.45
        highlighted:box.highlightedIndex===index
        hoverEnabled:true
        leftPadding:5;rightPadding:4;topPadding:0;bottomPadding:0
        background: Rectangle {
            color:row.down?Colors.magenta:(row.hovered||row.highlighted)?Qt.tint(Colors.dark,Qt.rgba(Colors.yellow.r,Colors.yellow.g,Colors.yellow.b,.17)):Colors.dark
            border.width:row.hovered||row.highlighted||box.currentIndex===row.index?1:0
            border.color:row.hovered||row.highlighted?Colors.yellow:Colors.magenta
        }
        contentItem:InkLabel {
            caption:box.optionCaption(row.modelData);inks:box.starsAt(row.index)
            ink:row.down?Colors.black:row.hovered||row.highlighted?Colors.yellow:box.currentIndex===row.index?Colors.magenta:Colors.white
        }
    }
    popup: Controls.Popup {
        id: menu
        objectName:box.objectName+"Popup"
        popupType:Controls.Popup.Item
        parent:box
        onAboutToShow:{
            // Align inward at a screen/window edge and flip above when
            // necessary, so all rows stay inside the layer-shell input mask.
            const p=box.mapToItem(null,0,0),ww=box.Window.width,wh=box.Window.height;
            x=Math.max(5-p.x,Math.min(0,ww-5-width-p.x));
            y=p.y+box.height+height<=wh-5?box.height:Math.max(5-p.y,-height);
        }
        width:Math.max(1,Math.min(Math.max(box.minimumPopupWidth,box.width),box.Window.width-10))
        height:Math.max(1,Math.min(box.count*27+2*padding,190,box.Window.height-10))
        margins:5;padding:2
        closePolicy:Controls.Popup.CloseOnEscape|Controls.Popup.CloseOnPressOutsideParent
        background:Rectangle {color:Colors.dark;border.color:Colors.magenta;border.width:1}
        contentItem:Item {
            ListView {
                id:list
                objectName:box.objectName+"Options"
                anchors.fill:parent;anchors.rightMargin:rail.visible?rail.reservedExtent:0
                clip:true
                model:menu.visible?box.delegateModel:null
                currentIndex:box.highlightedIndex
                highlightMoveDuration:0
                boundsBehavior:Flickable.StopAtBounds
                onCurrentIndexChanged:if(currentIndex>=0)positionViewAtIndex(currentIndex,ListView.Contain)
            }
            NeonScrollBar {
                id:rail
                objectName:box.objectName+"Scrollbar"
                flickable:list;geometryHost:parent
                handleStyle:"star";starSceneGraphRenderer:true
                edgeInset:1;railWidth:2;boxTopInset:0;boxBottomInset:0
                railColor:Colors.orange;handleColor:Colors.rose
                visible:list.contentHeight>list.height
            }
        }
    }
}
