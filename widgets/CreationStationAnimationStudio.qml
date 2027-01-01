import QtQuick
import "../components"
import "CreationStationAnimationRecipe.js" as Recipe

Item {
    id:studio
    objectName:"creationStationAnimationStudio"
    required property var draft
    property string sourceId:""
    property string eventId:"open"
    property int starterIndex:0
    readonly property var chosenStarter:Recipe.beginnerPresets[starterIndex]
    signal copyRequested()
    readonly property var sourceInfo:Recipe.sourceInfo(sourceId,eventId)
    readonly property bool sourceMode:!!sourceInfo
    property real sourcePlayhead:0
    readonly property int durationMs:sourceMode?sourceInfo.durationMs:draft.recipe.durationMs
    readonly property real playhead:sourceMode?sourcePlayhead:draft.playhead
    readonly property bool playing:sourceMode?sourceMotion.running:draft.playing
    NumberAnimation {id:sourceMotion;target:studio;property:"sourcePlayhead";to:1000;easing.type:Easing.Linear}
    function resetSource(){sourceMotion.stop();sourcePlayhead=0;if(weatherPreview?.item)weatherPreview.item.reset();}
    onSourceIdChanged:resetSource()
    onEventIdChanged:resetSource()
    Component.onDestruction:{sourceMotion.stop();if(draft)draft.pause();}
    function scrub(t){
        if(!sourceMode)return draft.scrub(t);if(!sourceInfo.scrubbable)return false;
        sourceMotion.stop();sourcePlayhead=Math.max(0,Math.min(1000,t));return true;
    }
    function play(){
        if(!sourceMode)return draft.toggle();
        if(playing){if(sourceInfo.scrubbable){sourceMotion.stop();return true;}return false;}
        if(!sourceInfo.scrubbable){sourcePlayhead=0;weatherPreview.item?.replay();}
        else if(sourcePlayhead>=1000)sourcePlayhead=0;
        sourceMotion.from=sourcePlayhead;sourceMotion.duration=Math.max(1,Math.round(durationMs*(1000-sourcePlayhead)/1000));sourceMotion.start();return true;
    }
    readonly property var labels:({opacity:"Opacity",scale:"Scale",x:"Move X",y:"Move Y",rotation:"Rotation"})
    function readValue(v){
        if(draft.selectedTrack==="rotation")return Math.round(v)+"°";
        return (v/10).toFixed(1)+"%";
    }
    Column {
        anchors.fill:parent;spacing:4
        GohuText {
            width:parent.width;height:14
            text:studio.sourceMode?"ANIMATION STUDIO // "+studio.sourceInfo.title:"ANIMATION STUDIO // LOCAL DRAFT"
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
                    visible:!studio.sourceMode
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
                Loader {
                    anchors.fill:parent;active:studio.sourceMode&&studio.sourceId.startsWith("sway-")
                    sourceComponent:CreationStationFxMotionPreview {style:studio.sourceId.slice(5);eventId:studio.eventId;externalClock:true;externalRunning:studio.playing;progress:studio.sourcePlayhead/1000}
                }
                Loader {id:weatherPreview;anchors.fill:parent;active:studio.sourceMode&&studio.sourceId==="weather-motion";sourceComponent:CreationStationAnimationWeatherPreview {}}
            }
            GohuText {
                anchors.right:parent.right;anchors.bottom:parent.bottom
                text:Math.round(studio.playhead*studio.durationMs/1000)+" / "+studio.durationMs+" ms"
                color:Colors.cyan;font.pixelSize:9
            }
        }
        Row {
            width:parent.width;height:26;spacing:4
            ActionButton {
                objectName:studio.sourceMode?(studio.sourceId==="weather-motion"?"creationStationFxWeatherPlay":"creationStationFxMotionPlay"):"creationStationAnimationPlay"
                width:64;height:parent.height;label:studio.playing?(studio.sourceMode&&!studio.sourceInfo.scrubbable?"PLAYING":"PAUSE"):"PLAY"
                selected:studio.playing;accentColor:Colors.cyan
                available:!studio.sourceMode||studio.sourceInfo.scrubbable||!studio.playing;enabled:available
                onTriggered:studio.play()
            }
            ActionButton {
                objectName:"creationStationAnimationStop"
                width:44;height:parent.height;label:"START";labelPixelSize:9
                available:!studio.sourceMode||studio.sourceInfo.scrubbable;enabled:available
                onTriggered:if(studio.sourceMode)studio.resetSource();else studio.draft.scrub(0)
            }
            GohuText {
                width:55;height:parent.height;text:"Duration";font.pixelSize:10;color:Colors.white
                verticalAlignment:Text.AlignVCenter
            }
            SelectorSlider {
                objectName:"creationStationAnimationDuration"
                width:Math.max(1,parent.width-64-44-55-52-4*parent.spacing);height:parent.height
                selectorProfile:"step";horizontalLayout:true;minimumValue:100;maximumValue:5000
                valueStep:25;currentValue:studio.durationMs;showIndexReadout:false;enabled:!studio.sourceMode
                accentColor:Colors.cyan;responsiveHardware:true
                Accessible.name:"Animation duration in milliseconds"
                onValueRequested:v=>studio.draft.setDuration(Math.round(v))
            }
            GohuText {
                width:52;height:parent.height;text:studio.durationMs+"ms";font.pixelSize:10;color:Colors.cyan
                verticalAlignment:Text.AlignVCenter;horizontalAlignment:Text.AlignRight
            }
        }
        Row {
            visible:!studio.sourceMode
            width:parent.width;height:visible?27:0;spacing:3
            CreationStationArrowButton {
                objectName:"creationStationStarterPrevious";width:24;height:parent.height;direction:"left"
                Accessible.name:"Previous animation starter"
                onTriggered:studio.starterIndex=(studio.starterIndex+Recipe.beginnerPresets.length-1)%Recipe.beginnerPresets.length
            }
            GohuText {
                objectName:"creationStationStarterChoice";width:Math.max(30,parent.width-24-24-66-66-4*parent.spacing);height:parent.height
                text:studio.chosenStarter.title;color:Colors.cyan;font.pixelSize:10;elide:Text.ElideRight;verticalAlignment:Text.AlignVCenter
            }
            CreationStationArrowButton {
                objectName:"creationStationStarterNext";width:24;height:parent.height;direction:"right"
                Accessible.name:"Next animation starter"
                onTriggered:studio.starterIndex=(studio.starterIndex+1)%Recipe.beginnerPresets.length
            }
            ModeButton {
                objectName:"creationStationStarterAppend";width:66;height:parent.height;textOnly:true;bordered:false;labelText:"Append";labelFontSize:10
                enabled:!studio.draft.playing;onTriggered:studio.draft.combineStarter(studio.chosenStarter.id,"append")
            }
            ModeButton {
                objectName:"creationStationStarterOverlay";width:66;height:parent.height;textOnly:true;bordered:false;labelText:"Overlay";labelFontSize:10
                enabled:!studio.draft.playing;onTriggered:studio.draft.combineStarter(studio.chosenStarter.id,"overlay")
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
                model:studio.sourceMode?[{time:0},{time:1000}]:studio.draft.keys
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
                currentValue:Math.round(studio.playhead);showIndexReadout:false;enabled:!studio.sourceMode||studio.sourceInfo.scrubbable
                accentColor:Colors.cyan;responsiveHardware:true
                Accessible.name:"Animation playhead"
                onValueRequested:v=>studio.scrub(v)
            }
        }
        Column {
            width:parent.width;height:visible?implicitHeight:0;visible:studio.sourceMode;spacing:5
            GohuText {width:parent.width;wrapMode:Text.Wrap;color:Colors.cyan;font.pixelSize:10;text:studio.sourceInfo?.description??""}
            GohuText {width:parent.width;wrapMode:Text.Wrap;color:Colors.white;font.pixelSize:9;text:studio.sourceInfo?.scrubbable?"READ-ONLY SOURCE // pinned 6592ad5f / config 2a6e0bf4":"READ-ONLY SOURCE // actual module transition; seek/pause unavailable"}
            ActionButton {
                objectName:"creationStationAnimationCopySource";width:180;height:24;label:"COPY TO EDIT";available:!!studio.sourceInfo?.copyable&&!studio.draft.dirty&&!studio.playing;enabled:available
                onTriggered:studio.copyRequested()
            }
            GohuText {width:parent.width;wrapMode:Text.Wrap;color:Colors.cyan;font.pixelSize:9;text:studio.draft.dirty?"UNSAVED LOCAL DRAFT RETAINED":studio.sourceInfo?.copyable?"Copy normalized motion to editable tracks. Native source remains unchanged.":"Source needs additional track types; no approximate conversion."}
        }
        Row {
            id:trackRail
            visible:!studio.sourceMode
            width:parent.width;height:visible?24:0;spacing:3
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
            visible:!studio.sourceMode;width:parent.width;height:visible?31:0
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
            visible:!studio.sourceMode;width:parent.width;height:visible?24:0;spacing:4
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
            visible:!studio.sourceMode;width:parent.width;height:visible?25:0;spacing:4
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
            visible:!studio.sourceMode;width:parent.width;height:visible?25:0;spacing:4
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
            visible:!studio.sourceMode;width:parent.width;height:visible?24:0;spacing:3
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
            visible:!studio.sourceMode;width:parent.width;height:visible?16:0
            text:studio.draft.notice+(studio.draft.factoryOrigin?" // FROM "+studio.draft.factoryOrigin.id+" "+studio.draft.factoryOrigin.event:"")+" // EASING INTO SELECTED KEY"
            font.pixelSize:9;color:Colors.cyan;elide:Text.ElideRight
        }
    }
}
