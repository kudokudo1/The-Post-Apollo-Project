import QtQuick
import "../components"
import "CreationStationTextureRecipe.js" as Texture
import "CreationStationMaterialRelief.js" as Relief

Item {
    id:studio
    objectName:"creationStationEffectsStudio"
    required property var draft
    property string eventId:"open"
    Component.onDestruction:if(draft)draft.retire()
    Loader {id:audition;active:studio.draft.soundArmed;source:"CreationStationFxSoundPreview.qml"}
    Connections {target:studio.draft;function onSoundCue(tone){if(audition.item)audition.item.audition(tone)}}
    readonly property var ids:["glow","flash","glitter","sound","wear","light","distortion"]
    readonly property var labels:({glow:"Glow",flash:"Flash",glitter:"Glitter",sound:"Sound",wear:"Wear",light:"Light",distortion:"Warp",azimuth:"Angle",elevation:"Elevate",intensity:"Intensity",distance:"Distance",strength:"Strength",frequency:"Frequency",centerX:"Center X",centerY:"Center Y",atMs:"Cue ms",startMs:"Start ms",exposureSteps:"Exposure",stepMs:"Step ms",opacity:"Strength",spread:"Spread",durationMs:"Duration",count:"Stars"})
    readonly property var selected: draft.layer(draft.selectedEffect)
    readonly property bool colored:["glow","flash","glitter","light"].includes(draft.selectedEffect)
    Column {
        anchors.fill:parent;spacing:4
        GohuText {
            width:parent.width;height:14;text:"EFFECTS STUDIO // LOCAL COMPOSITION"
            color:Colors.white;font.pixelSize:10;elide:Text.ElideRight
        }
        SectionFrame {
            id:stage
            objectName:"creationStationEffectsStage"
            width:parent.width;height:118;inset:4
            fillColor:Colors.black;fillOpacity:.75;borderColor:Colors.white;borderOpacity:.3
            Item {
                id:field;anchors.fill:parent;clip:true
                WindowPanelFrame {
                    id:actor
                    objectName:"creationStationEffectsActor"
                    width:Math.min(160,field.width*.52);height:55;anchors.centerIn:parent
                    anchors.horizontalCenterOffset:studio.draft.synchronizedClock?(field.width-width)/2*(studio.draft.animationClock.sample.x/1000):0
                    anchors.verticalCenterOffset:studio.draft.synchronizedClock?(field.height-height)/2*(studio.draft.animationClock.sample.y/1000):0
                    scale:studio.draft.synchronizedClock?studio.draft.animationClock.sample.scale/1000:1
                    rotation:studio.draft.synchronizedClock?studio.draft.animationClock.sample.rotation:0
                    opacity:studio.draft.synchronizedClock?studio.draft.animationClock.sample.opacity/1000:1
                    fillColor:Colors.dark;borderColor:Colors.cyan
                    glowVisible:studio.draft.recipe.glow.enabled
                    fillVisible:!studio.draft.distortionActive
                    borderVisible:!studio.draft.distortionActive
                    glowColor:studio.draft.recipe.glow.color
                    closeGlowSpread:studio.draft.recipe.glow.spread
                    closeGlowOpacity:studio.draft.sample.glow
                    wideGlowSpread:studio.draft.recipe.glow.spread*2
                    wideGlowOpacity:studio.draft.sample.glow*.25
                    Loader {
                        anchors.fill:parent;anchors.margins:2
                        active:studio.draft.wearVisible
                        sourceComponent:CreationStationEffectsWearSpecimen {effects:studio.draft}
                    }
                    Loader {
                        anchors.fill:parent;anchors.margins:2
                        active:studio.draft.lightSource!==null
                        sourceComponent:CreationStationMaterialRelief {
                            objectName:"creationStationEffectsLightSpecimen"
                            parameters:Texture.preset("aluminum",null).layers[0]
                            settings:Relief.defaults;compactLightPreview:true;lightSource:studio.draft.lightSource
                        }
                    }
                    Loader {
                        anchors.fill:parent
                        active:studio.draft.distortionActive
                        sourceComponent:CreationStationDistortionRenderer {
                            objectName:"creationStationEffectsDistortion"
                            recipe:studio.draft.distortionRecipe
                            elapsedMs:studio.draft.distortionElapsed
                            appearanceRevision:studio.draft.distortionRecipe
                            SurfaceFrame {
                                anchors.fill:parent;radius:4;fillColor:Colors.dark;borderColor:Colors.cyan
                                GohuText {anchors.centerIn:parent;text:"PX //";font.pixelSize:16;color:Colors.white}
                            }
                        }
                    }
                    GohuText {anchors.centerIn:parent;text:"PX //";font.pixelSize:16;color:Colors.white;visible:!studio.draft.wearVisible&&!studio.draft.distortionActive&&studio.draft.lightSource===null}
                    Rectangle {
                        objectName:"creationStationEffectsFlash"
                        anchors.fill:parent;radius:3
                        color:studio.draft.recipe.flash.color
                        opacity:studio.draft.sample.flash
                    }
                }
                Repeater {
                    model:studio.draft.recipe.glitter.enabled?studio.draft.recipe.glitter.count:0
                    SurfaceFrame {
                        required property int index
                        objectName:"creationStationEffectsStar_"+index
                        readonly property real angle:index*2.399963
                        readonly property real distance:0.65+(index%3)*.13
                        width:8+(index%3)*3;height:width
                        x:field.width/2-width/2+Math.cos(angle)*(actor.width/2+25)*distance
                        y:field.height/2-height/2+Math.sin(angle)*(actor.height/2+14)*distance
                        starPoints:4;starInner:320;starCurved:true
                        borderVisible:false;fillColor:studio.draft.recipe.glitter.color
                        opacity:studio.draft.sample.glitter
                        scale:0.65+studio.draft.sample.glitter*.6
                    }
                }
            }
            GohuText {
                anchors.right:parent.right;anchors.bottom:parent.bottom
                text:Math.round(studio.draft.previewTime)+" / "+studio.draft.durationMs+" ms"
                font.pixelSize:9;color:Colors.cyan
            }
        }
        Row {
            width:parent.width;height:25;spacing:4
            ActionButton {
                objectName:"creationStationEffectsPlay";width:65;height:parent.height
                label:studio.draft.playing?"PAUSE":"PLAY";selected:studio.draft.playing
                onTriggered:studio.draft.play()
            }
            ActionButton {
                objectName:"creationStationEffectsStart";width:45;height:parent.height;label:"START";labelPixelSize:9
                onTriggered:studio.draft.scrub(0)
            }
            SelectorSlider {
                objectName:"creationStationEffectsScrub"
                width:Math.max(1,parent.width-65-45-2*parent.spacing);height:parent.height
                selectorProfile:"step";horizontalLayout:true;minimumValue:0;maximumValue:studio.draft.durationMs
                valueStep:1;currentValue:Math.round(studio.draft.previewTime);showIndexReadout:false
                responsiveHardware:true;accentColor:Colors.cyan;Accessible.name:"Effect preview time"
                onValueRequested:v=>studio.draft.scrub(v)
            }
        }
        ActionButton {
            objectName:"creationStationEffectsSync"
            width:parent.width;height:24
            label:studio.draft.synchronizedClock?"CLOCK // ANIMATION STUDIO":"CLOCK // EFFECTS LOCAL"
            selected:studio.draft.synchronizedClock;available:!!studio.draft.animationClock
            onTriggered:studio.draft.setLinked(!studio.draft.linked)
        }
        Row {
            width:parent.width;height:25;spacing:3
            Repeater {
                model:studio.ids
                ModeButton {
                    required property string modelData
                    objectName:"creationStationEffectsLayer_"+modelData
                    width:(parent.width-3*(studio.ids.length-1))/studio.ids.length;height:parent.height
                    textOnly:true;bordered:false;labelText:studio.labels[modelData]+(studio.draft.layer(modelData).enabled?" •":"")
                    selected:studio.draft.selectedEffect===modelData
                    onTriggered:studio.draft.select(modelData)
                }
            }
        }
        Row {
            width:parent.width;height:25;spacing:4
            ActionButton {
                objectName:"creationStationEffectsEnabled"
                width:85;height:parent.height;selected:studio.selected.enabled
                label:studio.selected.enabled?"LAYER ON":"LAYER OFF"
                onTriggered:studio.draft.edit(studio.draft.selectedEffect,"enabled",!studio.selected.enabled)
            }
            GohuText {visible:studio.colored;width:46;height:parent.height;text:"Color";color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter}
            SurfaceFrame {
                visible:studio.colored;width:Math.max(1,parent.width-85-46-62-3*parent.spacing);height:parent.height
                fillColor:Colors.black;borderColor:Colors.cyan
                PromptCompactInput {
                    objectName:"creationStationEffectsColor";anchors.fill:parent;anchors.margins:3
                    text:studio.selected.color??"";color:Colors.white;maximumLength:7;useNativeCaret:false
                    verticalAlignment:TextInput.AlignVCenter;accessibleName:"Effect color hex"
                    onTextEdited:if(/^#[0-9a-fA-F]{6}$/.test(text))studio.draft.edit(studio.draft.selectedEffect,"color",text)
                }
            }
            SurfaceFrame {visible:studio.colored;width:62;height:parent.height;fillColor:studio.selected.color??Colors.black;borderColor:studio.selected.color??Colors.black}
        }
        Row {
            visible:studio.colored;width:parent.width;height:visible?24:0;spacing:4
            Repeater {
                model:[Colors.cyan,Colors.magenta,Colors.yellow,Colors.orange,Colors.green,Colors.white]
                CreationStationSwatchButton {
                    swatchInk:modelData
                    required property var modelData
                    required property int index
                    objectName:"creationStationEffectsSwatch_"+index
                    width:(parent.width-20)/6;height:parent.height;label:"◆";accentColor:modelData
                    selected:String(modelData).toUpperCase()===studio.selected.color
                    onTriggered:studio.draft.edit(studio.draft.selectedEffect,"color",String(modelData))
                }
            }
        }
        Row {
            visible:studio.draft.selectedEffect==="sound";width:parent.width;height:visible?25:0;spacing:3
            Repeater {
                model:["hover","press"]
                ModeButton {
                    required property string modelData
                    objectName:"creationStationEffectsTone_"+modelData
                    width:(parent.width-90-6)/2;height:parent.height;textOnly:true;labelText:modelData.toUpperCase()
                    selected:studio.selected.tone===modelData
                    onTriggered:studio.draft.edit("sound","tone",modelData)
                }
            }
            ActionButton {
                objectName:"creationStationEffectsSoundArm";width:90;height:parent.height
                label:studio.draft.soundArmed?"SOUND ARMED":"ARM SOUND";labelPixelSize:9
                selected:studio.draft.soundArmed;onTriggered:studio.draft.setSoundArmed(!studio.draft.soundArmed)
            }
        }
        Row {
            visible:studio.draft.selectedEffect==="wear";width:parent.width;height:visible?25:0;spacing:3
            Repeater {
                model:["plastic","fur"]
                ModeButton {
                    required property string modelData
                    objectName:"creationStationEffectsWearMaterial_"+modelData
                    width:(parent.width-3)/2;height:parent.height;textOnly:true;labelText:modelData.toUpperCase()
                    selected:studio.selected.material===modelData
                    onTriggered:studio.draft.edit("wear","material",modelData)
                }
            }
        }
        Row {
            visible:studio.draft.selectedEffect==="light"||studio.draft.selectedEffect==="distortion"
            width:parent.width;height:visible?25:0;spacing:3
            Repeater {
                model:studio.draft.selectedEffect==="light"?["directional","point"]:["glitch","ripple","twist","burst","manifest"]
                ModeButton {
                    required property string modelData
                    objectName:"creationStationEffectsKind_"+modelData
                    width:(parent.width-3*((studio.draft.selectedEffect==="light"?2:5)-1))/(studio.draft.selectedEffect==="light"?2:5);height:parent.height
                    textOnly:true;labelText:modelData==="glitch"?"STATIC":modelData==="twist"?"BLACK HOLE":modelData.toUpperCase();labelFontSize:9
                    Accessible.name:labelText
                    selected:studio.selected.kind===modelData
                    onTriggered:studio.draft.edit(studio.draft.selectedEffect,"kind",modelData)
                }
            }
        }
        Row {
            visible:studio.draft.selectedEffect==="distortion"
            width:parent.width;height:visible?25:0;spacing:3
            Repeater {
                model:["linear","smooth","out"]
                ModeButton {
                    required property string modelData
                    objectName:"creationStationEffectsDistortionEase_"+modelData
                    width:(parent.width-6)/3;height:parent.height;textOnly:true;labelText:modelData.toUpperCase();labelFontSize:9
                    selected:studio.selected.easing===modelData;onTriggered:studio.draft.edit("distortion","easing",modelData)
                }
            }
        }
        Repeater {
            model:Object.keys(studio.draft.limits[studio.draft.selectedEffect])
            Row {
                required property string modelData
                visible:modelData!=="distance"||studio.selected.kind==="point"
                width:parent.width;height:visible?25:0;spacing:4
                GohuText {width:66;height:parent.height;text:studio.labels[modelData];font.pixelSize:10;color:Colors.white;verticalAlignment:Text.AlignVCenter}
                SelectorSlider {
                    objectName:"creationStationEffectsParameter_"+modelData
                    width:Math.max(1,parent.width-66-56-2*parent.spacing);height:parent.height
                    selectorProfile:"step";horizontalLayout:true
                    minimumValue:studio.draft.limits[studio.draft.selectedEffect][modelData][0]
                    maximumValue:studio.draft.limits[studio.draft.selectedEffect][modelData][1]
                    valueStep:1;currentValue:studio.selected[modelData];showIndexReadout:false
                    responsiveHardware:true;accentColor:Colors.cyan
                    Accessible.name:studio.labels[modelData]
                    onValueRequested:v=>studio.draft.edit(studio.draft.selectedEffect,modelData,Math.round(v))
                }
                GohuText {
                    width:56;height:parent.height;font.pixelSize:10;color:Colors.cyan;verticalAlignment:Text.AlignVCenter
                    text:studio.selected[modelData]+(["durationMs","atMs","startMs","stepMs"].includes(modelData)?"ms":modelData==="spread"?"px":"")
                }
            }
        }
        GohuText {
            width:parent.width;height:13;visible:studio.draft.selectedEffect==="sound"||studio.draft.selectedEffect==="wear"
            text:studio.draft.selectedEffect==="sound"?(audition.item?.outcome??"DISARMED")+" // play only; scrub silent":"TIME STUDY // "+studio.draft.wearStep+" simulated steps"
            color:Colors.cyan;font.pixelSize:9;elide:Text.ElideRight
        }
        Row {
            width:parent.width;height:23;spacing:4
            ActionButton {
                objectName:"creationStationEffectsReset";width:65;height:parent.height;label:"RESET";onTriggered:studio.draft.reset()
            }
            GohuText {
                width:parent.width-69;height:parent.height;text:studio.draft.notice+" // "+studio.eventId.toUpperCase()+" NOT ASSIGNED"
                font.pixelSize:9;color:Colors.cyan;verticalAlignment:Text.AlignVCenter;elide:Text.ElideRight
            }
        }
    }
}
