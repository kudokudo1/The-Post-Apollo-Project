import QtQuick
import "../components"

Item {
    id: pane
    objectName: "creationStationTextureBuild"
    required property var draft
    Flickable {
        id: workspace
        anchors.fill: parent
        contentWidth: Math.max(width, 500)
        contentHeight: Math.max(height, 120)
        clip: interactive
        interactive: contentWidth>width || contentHeight>height
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.AutoFlickDirection
        Row {
            width: Math.min(workspace.contentWidth,900)
            height: workspace.contentHeight
            spacing: 8
            SectionFrame {
                width: (parent.width-parent.spacing)*.5
                height: parent.height
                inset: 6; fillColor: Colors.black; fillOpacity: .4
                borderColor: Colors.white; borderOpacity: .35; borderWidth: 1
                GohuText {
                    id: previewHeading
                    anchors.top: parent.top
                    text: "PLASTIC GRAIN // DRAFT"
                    color: Colors.white; font.pixelSize: 10
                }
                SurfaceFrame {
                    id: specimen
                    objectName: "creationStationTextureSpecimen"
                    anchors.top: previewHeading.bottom; anchors.topMargin: 5
                    anchors.left: parent.left; anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    fillColor: Colors.forestPlastic("original-crt").base
                    borderColor: Colors.forestPlastic("original-crt").edge
                    borderWidth: 1
                    PlasticGrain {
                        objectName: "creationStationTextureGrain"
                        anchors.fill: parent; anchors.margins: 2
                        density: pane.draft.density/1000
                        strength: pane.draft.strength/1000
                        mottleStrength: pane.draft.mottle/1000
                    }
                }
            }
            SectionFrame {
                width: (parent.width-parent.spacing)*.5
                height: parent.height
                inset: 6; fillColor: Colors.black; fillOpacity: .4
                borderColor: Colors.white; borderOpacity: .35; borderWidth: 1
                Column {
                    anchors.fill: parent
                    spacing: 3
                    Row {
                        width: parent.width; height: 20; spacing: 4
                        GohuText {
                            width: parent.width-70; height: parent.height
                            text: "GRAIN PARAMETERS"
                            color: Colors.white; font.pixelSize: 10
                            verticalAlignment: Text.AlignVCenter
                        }
                        ModeButton {
                            objectName: "creationStationTextureReset"
                            width: 66; height: parent.height
                            textOnly: true; bordered: false; labelText: "Reset"; labelFontSize: 10
                            activeFocusOnTab: visible && enabled
                            keyboardActive: activeFocus; keyboardSelected: activeFocus
                            Keys.onReturnPressed: pane.draft.reset()
                            Keys.onSpacePressed: pane.draft.reset()
                            onTriggered: pane.draft.reset()
                        }
                    }
                    Repeater {
                        model: [{id:"density",label:"Density"},{id:"strength",label:"Strength"},{id:"mottle",label:"Mottle"}]
                        Item {
                            id: control
                            required property var modelData
                            readonly property int value: pane.draft[modelData.id]
                            width: parent.width; height: 24
                            GohuText {
                                width: 60; height: parent.height
                                text: control.modelData.label; color: Colors.white; font.pixelSize: 10
                                verticalAlignment: Text.AlignVCenter
                            }
                            SelectorSlider {
                                objectName: "creationStationTextureSlider_"+control.modelData.id
                                x: 64; width: Math.max(1,parent.width-112); height: parent.height
                                selectorProfile: "step"; horizontalLayout: true
                                horizontalTrackInset: 1
                                minimumValue: 0; maximumValue: 1000
                                valueStep: 1; currentValue: control.value
                                showIndexReadout: false
                                responsiveHardware: true; responsiveThumbMinLength: 9
                                accentColor: Colors.cyan
                                Accessible.name: control.modelData.label+" draft grain"
                                onValueRequested: value => pane.draft.setParameter(control.modelData.id,value)
                            }
                            GohuText {
                                anchors.right: parent.right; width: 44; height: parent.height
                                text: (control.value/10).toFixed(1)+"%"
                                color: Colors.cyan; font.pixelSize: 10
                                horizontalAlignment: Text.AlignRight; verticalAlignment: Text.AlignVCenter
                            }
                        }
                    }
                }
            }
        }
    }
}
