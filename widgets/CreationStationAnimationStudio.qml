import QtQuick
import "../components"

Item {
    id:studio
    objectName:"creationStationAnimationStudio"
    required property var draft
    Component.onDestruction:if(draft)draft.pause()
    readonly property var labels:({opacity:"Opacity",scale:"Scale",x:"Move X",y:"Move Y",rotation:"Rotation"})
    function readValue(v){
        if(draft.selectedTrack==="rotation")return Math.round(v)+"°";
        return (v/10).toFixed(1)+"%";
    }
    Column {
        anchors.fill:parent;spacing:4
        GohuText {
            width:parent.width;height:14
            text:"ANIMATION STUDIO // LOCAL DRAFT"
            color:Colors.white;font.pixelSize:10;elide:Text.ElideRight
        }
        SectionFrame {
            id:stage
            objectName:"creationStationAnimationStage"
            width:parent.width;height:100;inset:5
            fillColor:Colors.black;fillOpacity:.5;borderColor:Colors.white;borderOpacity:.35
            Item {
                id:field;anchors.fill:parent;clip:true
                SurfaceFrame {
                    id:actor
                    objectName:"creationStationAnimationActor"
                    width:Math.min(116,field.width*.32);height:46
                    // Translation units are permille of the available local
                    // stage travel. Nothing writes native window geometry.
                    x:(field.width-width)/2+(field.width-width)/2*(studio.draft.sample?.x??0)/1000
                    y:(field.height-height)/2+(field.height-height)/2*(studio.draft.sample?.y??0)/1000
                    scale:(studio.draft.sample?.scale??1000)/1000
                    rotation:studio.draft.sample?.rotation??0
                    opacity:(studio.draft.sample?.opacity??1000)/1000
                    radius:4;fillColor:Colors.dark;borderColor:Colors.cyan
                    GohuText {
                        anchors.centerIn:parent;text:"PX //";color:Colors.white;font.pixelSize:13
                    }
                }
            }
            GohuText {
                anchors.right:parent.right;anchors.bottom:parent.bottom
                text:studio.draft.elapsedMs+" / "+studio.draft.recipe.durationMs+" ms"
                color:Colors.cyan;font.pixelSize:9
            }
        }
        Row {
            width:parent.width;height:26;spacing:4
            ActionButton {
                objectName:"creationStationAnimationPlay"
                width:64;height:parent.height;label:studio.draft.playing?"PAUSE":"PLAY"
                selected:studio.draft.playing;accentColor:Colors.cyan
                onTriggered:studio.draft.toggle()
            }
            ActionButton {
                objectName:"creationStationAnimationStop"
                width:44;height:parent.height;label:"START";labelPixelSize:9
                onTriggered:studio.draft.scrub(0)
            }
            GohuText {
                width:55;height:parent.height;text:"Duration";font.pixelSize:10;color:Colors.white
                verticalAlignment:Text.AlignVCenter
            }
            SelectorSlider {
                objectName:"creationStationAnimationDuration"
                width:Math.max(1,parent.width-64-44-55-52-4*parent.spacing);height:parent.height
                selectorProfile:"step";horizontalLayout:true;minimumValue:100;maximumValue:5000
                valueStep:25;currentValue:studio.draft.recipe.durationMs;showIndexReadout:false
                accentColor:Colors.cyan;responsiveHardware:true
                Accessible.name:"Animation duration in milliseconds"
                onValueRequested:v=>studio.draft.setDuration(Math.round(v))
            }
            GohuText {
                width:52;height:parent.height;text:studio.draft.recipe.durationMs+"ms";font.pixelSize:10;color:Colors.cyan
                verticalAlignment:Text.AlignVCenter;horizontalAlignment:Text.AlignRight
            }
        }
        Item {
            width:parent.width;height:32
            // Actual selected-track key times painted against the normalized
            // 0–1000 scrub ruler. A separate key row below remains pickable
            // even when neighboring markers are only one tick apart.
            Rectangle {
                x:3;y:0;width:Math.max(0,parent.width-6);height:2;color:Colors.white;opacity:.35
            }
            Repeater {
                model:studio.draft.keys
                Rectangle {
                    required property var modelData
                    width:2;height:7;y:0
                    x:3+Math.max(0,parent.width-8)*modelData.time/1000
                    color:modelData.time===studio.draft.selectedTime?Colors.magenta:Colors.cyan
                }
            }
            SelectorSlider {
                id:scrub
                objectName:"creationStationAnimationScrub"
                y:8;width:parent.width;height:24
                selectorProfile:"step";horizontalLayout:true;minimumValue:0;maximumValue:1000;valueStep:1
                currentValue:Math.round(studio.draft.playhead);showIndexReadout:false
                accentColor:Colors.cyan;responsiveHardware:true
                Accessible.name:"Animation playhead"
                onValueRequested:v=>studio.draft.scrub(v)
            }
        }
        Row {
            id:trackRail
            width:parent.width;height:24;spacing:3
            Repeater {
                model:studio.draft.trackIds
                ModeButton {
                    required property string modelData
                    objectName:"creationStationAnimationTrack_"+modelData
                    width:(trackRail.width-4*trackRail.spacing)/5;height:trackRail.height
                    textOnly:true;bordered:false;labelFontSize:10
                    labelText:studio.labels[modelData]
                    selected:studio.draft.selectedTrack===modelData
                    activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                    Keys.onReturnPressed:studio.draft.selectTrack(modelData)
                    Keys.onSpacePressed:studio.draft.selectTrack(modelData)
                    onTriggered:studio.draft.selectTrack(modelData)
                }
            }
        }
        Item {
            width:parent.width;height:31
            Flickable {
                id:keys
                objectName:"creationStationAnimationKeyRail"
                width:parent.width;height:24;contentWidth:Math.max(width,studio.draft.keys.length*64+3*Math.max(0,studio.draft.keys.length-1))
                contentHeight:height;clip:true;interactive:contentWidth>width
                boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.HorizontalFlick
                Row {
                    height:keys.height;spacing:3
                    Repeater {
                        model:studio.draft.keys
                        ModeButton {
                            required property var modelData
                            objectName:"creationStationAnimationKey_"+modelData.time
                            width:64;height:keys.height;textOnly:true;bordered:false;labelFontSize:9
                            labelText:Math.round(modelData.time*studio.draft.recipe.durationMs/1000)+"ms"
                            selected:studio.draft.selectedTime===modelData.time
                            activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                            onActiveFocusChanged:if(activeFocus) {
                                if(x<keys.contentX)keys.contentX=x;
                                else if(x+width>keys.contentX+keys.width)keys.contentX=x+width-keys.width;
                            }
                            onTriggered:studio.draft.selectKey(modelData.time)
                            Keys.onReturnPressed:studio.draft.selectKey(modelData.time)
                            Keys.onSpacePressed:studio.draft.selectKey(modelData.time)
                            onWheel:wheel=>keyBar.handleWheel(wheel)
                        }
                    }
                }
            }
            NeonScrollBar {
                id:keyBar
                flickable:keys;orientation:Qt.Horizontal;horizontalWheelMode:"convert"
                geometryMode:"viewport";placement:"bottom";handleStyle:"bar"
                barAreaWidth:6;barHandleWidth:5;railWidth:2
                visible:scrollable
            }
        }
        Row {
            width:parent.width;height:24;spacing:4
            ActionButton {
                objectName:"creationStationAnimationAddKey"
                width:(parent.width-8)/3;height:parent.height;label:"ADD KEY";labelPixelSize:10
                available:studio.draft.canAdd;enabled:available;accentColor:Colors.cyan
                onTriggered:studio.draft.addKey()
            }
            ActionButton {
                objectName:"creationStationAnimationRemoveKey"
                width:(parent.width-8)/3;height:parent.height;label:"REMOVE KEY";labelPixelSize:10
                available:studio.draft.canRemove;enabled:available;accentColor:Colors.red
                onTriggered:studio.draft.removeKey()
            }
            ActionButton {
                objectName:"creationStationAnimationNew"
                width:(parent.width-8)/3;height:parent.height;label:"RESET DRAFT";labelPixelSize:10
                accentColor:Colors.orange;onTriggered:studio.draft.newDraft()
            }
        }
        Row {
            width:parent.width;height:25;spacing:4
            GohuText {width:64;height:parent.height;text:"Key time";font.pixelSize:10;color:Colors.white;verticalAlignment:Text.AlignVCenter}
            SelectorSlider {
                objectName:"creationStationAnimationKeyTime"
                width:Math.max(1,parent.width-122);height:parent.height
                selectorProfile:"step";horizontalLayout:true;minimumValue:0;maximumValue:1000;valueStep:1
                currentValue:studio.draft.selectedTime;showIndexReadout:false;accentColor:Colors.cyan
                responsiveHardware:true;enabled:studio.draft.canRemove
                Accessible.name:"Selected key time; endpoints locked"
                onValueRequested:v=>studio.draft.setKeyTime(Math.round(v))
            }
            GohuText {width:50;height:parent.height;text:Math.round(studio.draft.selectedTime*studio.draft.recipe.durationMs/1000)+"ms";font.pixelSize:10;color:Colors.cyan;verticalAlignment:Text.AlignVCenter;horizontalAlignment:Text.AlignRight}
        }
        Row {
            width:parent.width;height:25;spacing:4
            GohuText {width:64;height:parent.height;text:studio.labels[studio.draft.selectedTrack];font.pixelSize:10;color:Colors.white;verticalAlignment:Text.AlignVCenter}
            SelectorSlider {
                objectName:"creationStationAnimationKeyValue"
                width:Math.max(1,parent.width-122);height:parent.height
                selectorProfile:"step";horizontalLayout:true
                minimumValue:studio.draft.limits[0];maximumValue:studio.draft.limits[1];valueStep:1
                currentValue:studio.draft.selectedKey?.value??0;showIndexReadout:false;accentColor:Colors.cyan
                responsiveHardware:true
                Accessible.name:"Selected key value"
                onValueRequested:v=>studio.draft.setKeyValue(Math.round(v))
            }
            GohuText {width:50;height:parent.height;text:studio.readValue(studio.draft.selectedKey?.value??0);font.pixelSize:10;color:Colors.cyan;verticalAlignment:Text.AlignVCenter;horizontalAlignment:Text.AlignRight}
        }
        Row {
            id:easingRail
            width:parent.width;height:24;spacing:3
            Repeater {
                model:[{id:"linear",label:"Linear"},{id:"in-quad",label:"In Quad"},{id:"out-cubic",label:"Out Cubic"},{id:"in-out-quad",label:"In/Out"},{id:"hold",label:"Hold"}]
                ModeButton {
                    required property var modelData
                    objectName:"creationStationAnimationEase_"+modelData.id
                    width:(easingRail.width-4*easingRail.spacing)/5;height:parent.height;textOnly:true;bordered:false;labelFontSize:9
                    labelText:modelData.label
                    enabled:studio.draft.selectedTime>0;opacity:enabled?1:.4
                    selected:studio.draft.selectedKey?.easing===modelData.id
                    onTriggered:studio.draft.setEasing(modelData.id)
                    activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                    Keys.onReturnPressed:studio.draft.setEasing(modelData.id)
                    Keys.onSpacePressed:studio.draft.setEasing(modelData.id)
                }
            }
        }
        GohuText {
            width:parent.width;height:16
            text:studio.draft.notice+" // EASING INTO SELECTED KEY"
            font.pixelSize:9;color:Colors.cyan;elide:Text.ElideRight
        }
    }
}
