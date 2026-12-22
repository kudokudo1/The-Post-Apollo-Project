import QtQuick
import QtQuick.Shapes

// One physical rocker. Owners supply mount coordinates and their own
// bypass state; the chrome never knows what processing it controls.
MouseArea {
    id: rocker
    required property bool bypassed
    required property string artNamePrefix
    required property color hoverInk
    required property color pressInk
    property bool leftMounted: false
    property bool checked: bypassed
    property point pressOrigin: Qt.point(0, 0)
    readonly property bool interactionFeedback: enabled && (containsMouse || pressed)
    signal bypassRequested(bool next)

    acceptedButtons: Qt.LeftButton
    preventStealing: true
    hoverEnabled: enabled
    activeFocusOnTab: enabled
    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    Accessible.role: Accessible.CheckBox
    Accessible.checked: checked
    Accessible.onPressAction: if (enabled) toggle()
    Keys.onReturnPressed: event => { if (enabled && !event.isAutoRepeat) toggle(); }
    Keys.onEnterPressed: event => { if (enabled && !event.isAutoRepeat) toggle(); }
    Keys.onSpacePressed: event => { if (enabled && !event.isAutoRepeat) toggle(); }
    function toggle() { bypassRequested(!bypassed); }
    function metal(base) {
        if (!interactionFeedback)
            return activeFocus ? Qt.lighter(base, 1.07) : base;
        return Qt.tint(base, Qt.alpha(pressed ? pressInk : hoverInk, pressed ? .25 : .14));
    }
    onPressed: mouse => {
        forceActiveFocus(Qt.MouseFocusReason);
        pressOrigin = Qt.point(mouse.x, mouse.y);
    }
    onReleased: mouse => {
        if (!enabled) return;
        const dx = mouse.x - pressOrigin.x;
        const dy = mouse.y - pressOrigin.y;
        if (Math.abs(dy) >= 6 && Math.abs(dy) > Math.abs(dx)) {
            const next = dy > 0;
            if (next !== bypassed) bypassRequested(next);
        } else if (Math.hypot(dx, dy) < 6 && containsMouse) {
            toggle();
        }
    }

    // The cap fills the old plate's paint envelope without growing the
    // grip area or letting tilted metal intrude on either neighbor.
    Item {
        id: paintEnvelope
        objectName: rocker.artNamePrefix + "MetalEnvelope"
        // Flip the free edge and its projected drop around the real case
        // edge. Pointer, key focus and labels are kept in the owner frame.
        transform: Scale {
            origin.x: paintEnvelope.width / 2
            xScale: rocker.leftMounted ? -1 : 1
        }
        x: 0; y: 1
        width: rocker.width
        height: rocker.height - 2
        clip: true
        Item {
            id: fxLever
            objectName: rocker.artNamePrefix + "TiltLever"
            x: 1; y: 1
            width: rocker.width - 4
            height: Math.max(0, parent.height - 7)
            readonly property real facetDepth: .8 + 1.45 * hinge.dip
            transform: MediaDeckSideLeverProjection { id: hinge; down: rocker.bypassed }

            // The lower edge is part of the moving cap, not a painted
            // shadow left behind on the fixed wall.
            Shape {
                id: fxNearFacet
                objectName: rocker.artNamePrefix + "HingeNearFacet"
                y: fxLever.height - .5
                width: fxLever.width
                height: fxLever.facetDepth
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeWidth: -1
                    fillColor: rocker.metal("#4F4359")
                    // Both ends taper back into the face's chamfer. The
                    // depth strip is physically on the near edge.
                    PathSvg {
                        path: "M .5 0 H " + (fxNearFacet.width - 2.8)
                            + " L " + (fxNearFacet.width - 1.8) + " " + fxNearFacet.height
                            + " H 1.3 Z"
                    }
                }
            }
            Item {
                id: fxHingeFace
                objectName: rocker.artNamePrefix + "HingeFace"
                anchors.fill: parent
                // Old cap profile, expressed in its mounted coordinates:
                // two chamfered outer corners and a face that darkens into the shell.
                Shape {
                    id: fxCapMetal
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeWidth: -1
                        fillGradient: LinearGradient {
                            x1: fxCapMetal.width; y1: 0; x2: 0; y2: 0
                            GradientStop { position: 0; color: rocker.metal("#aaa1b3") }
                            GradientStop { position: .31; color: rocker.metal("#71677d") }
                            GradientStop { position: .80; color: rocker.metal("#4a4058") }
                            GradientStop { position: 1; color: rocker.metal("#2a1f32") }
                        }
                        PathSvg {
                            path: "M " + (fxCapMetal.width - .5) + " 3 V "
                                + (fxCapMetal.height - 3) + " L " + (fxCapMetal.width - 3)
                                + " " + (fxCapMetal.height - .5) + " H .5 V .5 H "
                                + (fxCapMetal.width - 3) + " Z"
                        }
                    }
                }
                // Engrave the two lip lines in the moving face's local
                // frame. Their lighting remains top/light and bottom/
                // shadow, but both share the lever's actual rotation.
                Repeater {
                    model: [true, false]
                    delegate: Shape {
                        id: lip
                        required property bool modelData
                        objectName: modelData ? rocker.artNamePrefix + "UpperLip" : rocker.artNamePrefix + "LowerLip"
                        x: .85
                        y: modelData ? .85 : parent.height - 1.6
                        width: Math.max(0, parent.width - 3.8)
                        height: .75
                        ShapePath {
                            strokeWidth: .72
                            strokeColor: rocker.metal(lip.modelData ? "#AE9FB4" : "#241829")
                            fillColor: "transparent"
                            startX: 0; startY: lip.height / 2
                            PathLine { x: lip.width; y: lip.height / 2 }
                        }
                    }
                }
            }
        }
    }
}
