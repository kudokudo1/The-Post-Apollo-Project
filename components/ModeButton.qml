import QtQuick
import "TimePunctuation.js" as WidgetTypography

// Reusable MAIN MODE button: owning menu controls geometry, selection, keyboard
// navigation and activation effects. This component owns the shared visual
// grammar, pointer signaling and sampled icon/label glows.
// No existing widget is automatically migrated by its presence.
Rectangle {
    id: modeButton
    property string documentSelectionRole:"control"

    // Supply menu-specific artwork as direct children; it will live inside
    // customContentHost. Set customArtwork: true and supply the relevant
    // customPrimaryGlowSource / customLabelGlowSource if it needs sampled glow.
    default property alias contentData: customContentHost.data

    property bool interiorGlowEnabled: false
    property bool selected: false
    property bool keyboardActive: false
    property bool keyboardSelected: false
    property bool interactive: true
    // External exclusive drag owns pointer grab; retain primary hover paint
    // without simulating a press, changing selection or emitting activation.
    property bool heldHoverPaint: false

    property bool bordered: false
    property real borderThickness: 1
    property color idleFillColor: Colors.black
    property color hoveredFillColor: Colors.yellow
    property color selectedFillColor: Colors.yellow
    property color pressedFillColor: Colors.magenta
    property color idlePrimaryColor: Colors.cyan
    property color hoverPrimaryColor: Colors.orange
    property color selectedPrimaryColor: Colors.magenta
    property color pressedPrimaryColor: Colors.black
    property color pressedBorderColor: Colors.black
    // Opt-in preview paint only. Null retains the canonical mode recipe.
    property var authoredStateColors: null
    readonly property string authoredPaintState: pressed ? "press"
        : hovered ? "hover" : (selected || keyboardSelected) ? "" : "idle"
    function authoredPaint(plane, fallback) {
        const value=authoredStateColors?.[authoredPaintState]?.[plane];
        return typeof value==="string" && /^#[0-9a-fA-F]{6}$/.test(value) ? value : fallback;
    }
    readonly property bool authoredBorder: typeof authoredStateColors?.[authoredPaintState]?.border==="string"
        && /^#[0-9a-fA-F]{6}$/.test(authoredStateColors[authoredPaintState].border)
    // An opened/activated mode retains its magenta identity and halo.
    // Hover-only controls use orange; callers may still override specialized
    // perimeter glow identities without changing their selected state.
    property color perimeterGlowColor: settingsHoverRim ? Colors.orange
        : importantArtwork && persistentArtworkRim ? Colors.magenta : authoredPaint("rim",
        selected && !heldHoverPaint ? selectedPrimaryColor
        : settingsIdleRimGlow && !hovered && !pressed ? idlePrimaryColor : hoverPrimaryColor)

    // Menu chooses arrangement, sizing and custom glyph composition.
    property bool customArtwork: false
    // Built-in Grid icon/caption sampling tracks its own coordinates by
    // default, not a potentially stale mapToItem() projection. Effects stay
    // OUTSIDE the Grid so they never become layout cells. Custom artwork and
    // explicitly hosted effects retain their independent placement.
    property bool trackDefaultGlowsLocally: true
    property Item customPrimaryGlowSource: null
    property Item customLabelGlowSource: null
    property bool primaryGlowEnabled: true
    property bool labelGlowEnabled: true
    // Caption illumination is independent of its quiet foreground opacity.
    // Specialized modes can retain a restrained recipe explicitly.
    property real labelGlowIdleOpacity: VisualLanguage.modeLabelGlowIdleOpacity
    property real labelGlowActiveOpacity: VisualLanguage.modeLabelGlowActiveOpacity

    // Source artwork and sampled glow remain distinct objects. By default the
    // glow lives on a separate sibling effect plane, under the button's scale,
    // but below the root-level front wash. A consumer may select a DIFFERENT
    // independent host that shares an animated coordinate space with its icon.
    // Never parent a glow under its sampled source (feedback/self-sampling).
    property Item primaryGlowHost: null
    property Item labelGlowHost: null
    readonly property Item primaryGlowSource:
        customArtwork ? customPrimaryGlowSource
        : resetArtwork ? null
        : magickArtwork&&!textOnly ? null
        : visualArtwork ? (defaultLabel.visible ? defaultLabel : null) : textOnly ? defaultLabel : defaultIcon
    readonly property Item labelGlowSource:
        customArtwork ? customLabelGlowSource
        : resetArtwork ? null
        : magickArtwork&&!textOnly ? defaultLabel
        : (textOnly || visualArtwork) ? null : defaultLabel
    readonly property Item contentEffectPlane: contentLayer

    function validGlowHost(candidate, sourceItem) {
        if (candidate === null || sourceItem === null)
            return candidate !== null;

        // A sampled Item may not also contain its own effect host.
        let ancestor = candidate;
        while (ancestor !== null) {
            if (ancestor === sourceItem)
                return false;
            ancestor = ancestor.parent;
        }

        // Do not project an effect into an unrelated Quickshell surface.
        if (sourceItem.Window.window !== null
            && candidate.Window.window !== null
            && sourceItem.Window.window !== candidate.Window.window)
            return false;

        return true;
    }

    readonly property Item effectivePrimaryGlowHost:
        validGlowHost(primaryGlowHost, primaryGlowSource)
        ? primaryGlowHost : contentLayer
    readonly property Item effectiveLabelGlowHost:
        validGlowHost(labelGlowHost, labelGlowSource)
        ? labelGlowHost : contentLayer
    property bool horizontalContent: false
    property bool textOnly: false
    // Explicit semantic Settings routes may display the shared multi-ink art.
    // No label matching: unrelated controls and gear concepts are unchanged.
    property bool settingsArtwork: false
    property bool resetArtwork: false
    property var repeatLifecycle: null
    Accessible.name: resetArtwork ? labelText : ""
    // Contextual gears may share a selected row without opening the menu.
    property bool settingsInkActive: selected
    // The artwork palette and perimeter are independent. Contextual gears
    // can belong to a selected row without their own Settings being open.
    readonly property bool settingsHoverRim: settingsArtwork && interactive && hovered && !pressed && !settingsInkActive
    readonly property color effectivePerimeterGlowColor: settingsHoverRim ? Colors.orange : perimeterGlowColor
    property bool settingsIdleRimGlow: false
    property bool clockArtwork: false
    // Important artwork and its white caption need not force a permanent
    // magenta rim. Contextual mode rails may use normal button states.
    property bool persistentArtworkRim: true
    // Some rails pair these optical masters with ordinary mode clicks.
    // Default remains unchanged for permanent white-caption Settings.
    property bool ordinaryArtworkInteraction: false
    readonly property bool fixedArtworkCaption: importantArtwork && !ordinaryArtworkInteraction
    property var clockAngles: null
    readonly property bool importantArtwork: settingsArtwork || clockArtwork
    readonly property bool liveClockArtwork: clockArtwork && clockAngles!==null
        && Number.isFinite(clockAngles.hour)&&Number.isFinite(clockAngles.minute)&&Number.isFinite(clockAngles.second)
    property real settingsArtworkSize: Math.max(1, Math.min(width-4,
        labelText.length ? height-labelFontSize-6 : height-4, 30))
    // Clock has a wider/heavier optical master, fitted inside the same
    // content area; no independent time source or changed hand pivot.
    property real clockArtworkSize: Math.max(1, Math.min(width-4,
        labelText.length && !horizontalContent ? height-labelFontSize-contentSpacing-4 : height-4, 40))
    // Explicit Magick mode presentation. Preserve ordinary mode border,
    // selection, hover and caption semantics; its star clock is independent
    // of the shared sampled label glow.
    property bool magickArtwork: false
    property bool magickArtworkAnimationAllowed: true
    property bool magickCompactArtwork: false
    readonly property bool visualArtwork: importantArtwork || magickArtwork
    property real magickArtworkSize: Math.max(1,Math.min(30,height-4,
        horizontalContent?width*.31:Math.min(width-4,height-labelFontSize-contentSpacing-4)))
    readonly property real effectiveLabelMaximumWidth:magickArtwork&&horizontalContent
        ? Math.max(1,Math.min(labelMaximumWidth>0?labelMaximumWidth:Infinity,width-magickArtworkSize-contentSpacing-4))
        : labelMaximumWidth
    property string iconText: "✦"
    property string labelText: "MODE"
    readonly property Item documentLabelItem: defaultLabel
    // Format only the rendered label, leaving actions and accessible values
    // bound to the original text. Existing label glow owns the same ink.
    property var labelTextFormatter: WidgetTypography.plain
    property int iconFontSize: 17
    property int labelFontSize: 11
    // Optional bound for text-only labels in compact document tabs.
    property real labelMaximumWidth: 0
    property real contentSpacing: 2

    // Provisional until the orange-vs-magenta caption glow screen comparison.
    property color labelGlowColor: Colors.white

    // Read only during pointer activation; ordinary keyboard/owner calls remain unmodified.
    property int activationModifiers: Qt.NoModifier
    signal triggered()
    property bool doubleClickEnabled:false
    signal doubleTriggered()
    // Host resets keyboard-primary and synchronizes its navigation anchor to
    // this item on ACTUAL pointer motion. Stationary pointer does not steal it.
    signal pointerMoved()
    signal pointerExited()
    signal wheel(var wheelEvent)

    readonly property bool pointerInside: pointer.containsMouse
    readonly property bool primaryHovered:
        heldHoverPaint || (keyboardActive ? keyboardSelected : pointerInside)
    readonly property bool secondaryHovered:
        !heldHoverPaint && keyboardActive && pointerInside && !keyboardSelected
    readonly property bool hovered: primaryHovered || secondaryHovered
    readonly property bool pressed: pointer.pressed

    readonly property color primaryColor: authoredPaint("icon",
        pressed ? pressedPrimaryColor
        : heldHoverPaint ? hoverPrimaryColor
        : selected ? selectedPrimaryColor
        : hovered ? hoverPrimaryColor
        : idlePrimaryColor)

    // Black pressed glyph, but retain its earlier COLOR IDENTITY in the glow.
    readonly property color primaryGlowColor: authoredPaint("glow",
        heldHoverPaint ? hoverPrimaryColor
        : selected ? selectedPrimaryColor
        : hovered ? hoverPrimaryColor
        : idlePrimaryColor)

    readonly property color labelColor:
        pressed ? pressedPrimaryColor : Colors.white
    readonly property real labelOpacity:
        pressed ? VisualLanguage.modeLabelPressedOpacity
        : selected || hovered ? VisualLanguage.modeLabelActiveOpacity
        : VisualLanguage.modeLabelIdleOpacity

    // The secondary mouse hover is orange-foreground on BLACK, not yellow.
    color: authoredPaint("fill",
        pressed ? pressedFillColor
        : heldHoverPaint ? hoveredFillColor
        : selected ? selectedFillColor
        : primaryHovered ? hoveredFillColor
        : idleFillColor)

    border.width: bordered || authoredBorder || importantArtwork ? borderThickness : 0
    border.color: settingsHoverRim ? Colors.orange : importantArtwork && persistentArtworkRim ? Colors.magenta : authoredPaint("border",
        pressed ? pressedBorderColor
        : heldHoverPaint ? hoverPrimaryColor
        : selected ? selectedPrimaryColor
        : hovered ? hoverPrimaryColor
        : idlePrimaryColor)
    clip: false

    Loader {
        anchors.fill: parent
        active: modeButton.settingsArtwork && modeButton.settingsIdleRimGlow
        z: -1
        sourceComponent: HaloGlow {
            objectName: "settingsIdleRimHalo"
            glowEnabled: !modeButton.hovered && !modeButton.selected && !modeButton.pressed
            spread: VisualLanguage.modeCloseSpread/3
            blur: 2
            baseOpacity: VisualLanguage.modeCloseActiveOpacity
            glowStrength: .28
            color: modeButton.idlePrimaryColor
        }
    }
    ModeButtonCloseHalo {
        selected: modeButton.selected && !modeButton.heldHoverPaint
        hovered: modeButton.hovered
        pressed: modeButton.pressed
        keyboardSelected: modeButton.keyboardActive && modeButton.keyboardSelected
        color: modeButton.effectivePerimeterGlowColor
    }
    ModeButtonWideHalo {
        selected: modeButton.selected && !modeButton.heldHoverPaint
        hovered: modeButton.hovered
        pressed: modeButton.pressed
        keyboardSelected: modeButton.keyboardActive && modeButton.keyboardSelected
        color: modeButton.effectivePerimeterGlowColor
    }

    // Dedicated CONTENT/EFFECT plane. Both icon artwork and its independent
    // shadow follow whole-button scale, while the front perimeter wash at z: 1
    // still paints over the entire plane (just like DockButton).
    Item {
        id: contentLayer
        anchors.fill: parent
        z: 0

        Loader {
            anchors.fill: parent
            active: modeButton.interiorGlowEnabled && modeButton.visible
            sourceComponent: InteriorStrokeGlow {
                tint: modeButton.primaryColor
                corner: modeButton.radius
            }
        }
        Item {
            id: defaultContentHost
            anchors.fill: parent
            visible: !modeButton.customArtwork && !modeButton.resetArtwork
    
            Grid {
                id: defaultArtworkGrid
                anchors.centerIn: parent
                columns: modeButton.horizontalContent ? 2 : 1
                rows: modeButton.horizontalContent || (modeButton.visualArtwork && !modeButton.labelText.length) ? 1 : 2
                spacing: modeButton.visualArtwork && !modeButton.labelText.length ? 0 : modeButton.contentSpacing
                horizontalItemAlignment: modeButton.visualArtwork ? Grid.AlignHCenter : Grid.AlignLeft
                // A horizontal Magick row is one paired label/artwork unit.
                // Grid defaults to top alignment, putting a tall wand below
                // the text's center. Only this visual row gets alignment.
                verticalItemAlignment: modeButton.magickArtwork && modeButton.horizontalContent
                    ? Grid.AlignVCenter : Grid.AlignTop
    
                GohuText {
                    id: defaultIcon
                    visible: !modeButton.textOnly && !modeButton.visualArtwork
                    text: modeButton.iconText
                    font.pixelSize: modeButton.iconFontSize
                    color: modeButton.primaryColor
                }
                Loader {
                    active: modeButton.settingsArtwork && !modeButton.customArtwork
                    visible: active
                    width: modeButton.settingsArtworkSize
                    height: width
                    sourceComponent: SettingsControlArtwork {
                        activeInk: modeButton.settingsInkActive
                        hoverInk: modeButton.hovered
                        pressedInk: modeButton.ordinaryArtworkInteraction && modeButton.pressed
                        hoverContrast: modeButton.ordinaryArtworkInteraction && modeButton.primaryHovered
                    }
                }
                Loader {
                    active: modeButton.liveClockArtwork && !modeButton.customArtwork
                    visible: active
                    width: modeButton.clockArtworkSize
                    height: width
                    sourceComponent: ImportantClockArtwork {
                        angles: modeButton.clockAngles
                        activeInk: modeButton.selected
                        hoverInk: modeButton.hovered
                        pressedInk: modeButton.ordinaryArtworkInteraction && modeButton.pressed
                    }
                }
                Loader {
                    active: modeButton.magickArtwork&&!modeButton.customArtwork&&modeButton.visible
                    visible:active
                    width:modeButton.magickArtworkSize;height:width
                    // No hidden artwork component dependency for the
                    // thousands of unrelated ordinary mode buttons.
                    source:active?Qt.resolvedUrl("MagickArtwork.qml"):""
                    onLoaded:{
                        item.animationEnabled=Qt.binding(()=>modeButton.magickArtworkAnimationAllowed)
                        item.compactArtwork=Qt.binding(()=>modeButton.magickCompactArtwork)
                        item.wandState=Qt.binding(()=>modeButton.pressed?"press":modeButton.heldHoverPaint?"hover":modeButton.selected?"active":modeButton.hovered?"hover":"idle")
                        item.wandGlowState=Qt.binding(()=>modeButton.heldHoverPaint?"hover":modeButton.selected?"active":modeButton.hovered?"hover":"idle")
                    }
                }
                QuietText {
                    id: defaultLabel
                    objectName: "modeButtonRenderedLabel"
                    documentSelectionRole:modeButton.doubleClickEnabled?"exclude":"action"
                    documentSelectionValue:modeButton.labelText
                    visible: modeButton.labelText.length > 0
                    textFormat: modeButton.labelTextFormatter ? Text.StyledText : Text.AutoText
                    text: modeButton.labelTextFormatter
                        ? modeButton.labelTextFormatter(modeButton.labelText) : modeButton.labelText
                    font.pixelSize: modeButton.labelFontSize
                    width: modeButton.effectiveLabelMaximumWidth > 0 ? Math.min(implicitWidth, modeButton.effectiveLabelMaximumWidth) : implicitWidth
                    elide: modeButton.effectiveLabelMaximumWidth > 0 ? Text.ElideRight : Text.ElideNone
                    color: modeButton.fixedArtworkCaption ? Colors.white : modeButton.textOnly
                           ? modeButton.primaryColor : modeButton.labelColor
                    quietOpacity: modeButton.textOnly
                                  ? 1.0 : modeButton.labelOpacity
                }
            }
        }
    
        Loader {
            anchors.fill: parent
            active: modeButton.resetArtwork && !modeButton.customArtwork
            sourceComponent: ResetActionContent {
                activationTarget: modeButton
                activationMode: "triggered"
                caption: modeButton.labelText
                repeatLifecycle: modeButton.repeatLifecycle
                failureInk: modeButton.hovered || modeButton.pressed || modeButton.selected || modeButton.keyboardSelected
                    ? modeButton.primaryColor : Colors.red
                captionPixelSize: modeButton.labelFontSize
                ink: modeButton.primaryColor
                glowEnabled: modeButton.enabled && modeButton.interactive && modeButton.primaryGlowEnabled && !modeButton.pressed
                showToolTip: modeButton.hovered && !modeButton.pressed
                tooltipText: modeButton.Accessible.name
            }
        }

        Item {
            id: customContentHost
            anchors.fill: parent
            visible: modeButton.customArtwork
        }
    
        TextHashGlow {
            objectName: "modePrimaryGlow"
            parent: modeButton.effectivePrimaryGlowHost
            safeSource: modeButton.primaryGlowSource
            // Keep default artwork effects on the independent content plane,
            // but bind to each glyph's actual Grid coordinates.
            x: modeButton.trackDefaultGlowsLocally
               && !modeButton.customArtwork && sourceAttached
               && modeButton.effectivePrimaryGlowHost === contentLayer
               ? defaultContentHost.x + defaultArtworkGrid.x
                 + ((modeButton.textOnly || modeButton.visualArtwork) ? defaultLabel.x : defaultIcon.x)
               : sourceOrigin.x
            y: modeButton.trackDefaultGlowsLocally
               && !modeButton.customArtwork && sourceAttached
               && modeButton.effectivePrimaryGlowHost === contentLayer
               ? defaultContentHost.y + defaultArtworkGrid.y
                 + ((modeButton.textOnly || modeButton.visualArtwork) ? defaultLabel.y : defaultIcon.y)
               : sourceOrigin.y
            requestedVisible: modeButton.primaryGlowEnabled
                              && modeButton.primaryGlowSource !== null
                              && modeButton.primaryGlowSource.visible
            foregroundColor: modeButton.fixedArtworkCaption && !modeButton.customArtwork ? Colors.white : modeButton.primaryColor
            preferredGlowColor: modeButton.fixedArtworkCaption && !modeButton.customArtwork ? Colors.cyan : modeButton.primaryGlowColor
            modeButtonRecipe: true
            modeSelected: modeButton.selected
            modeHovered: modeButton.hovered
            modePressed: modeButton.pressed
        }
    
        TextHashGlow {
            parent: modeButton.effectiveLabelGlowHost
            safeSource: modeButton.labelGlowSource
            x: modeButton.trackDefaultGlowsLocally
               && !modeButton.customArtwork && sourceAttached
               && modeButton.effectiveLabelGlowHost === contentLayer
               ? defaultContentHost.x + defaultArtworkGrid.x + defaultLabel.x
               : sourceOrigin.x
            y: modeButton.trackDefaultGlowsLocally
               && !modeButton.customArtwork && sourceAttached
               && modeButton.effectiveLabelGlowHost === contentLayer
               ? defaultContentHost.y + defaultArtworkGrid.y + defaultLabel.y
               : sourceOrigin.y
            requestedVisible: modeButton.labelGlowEnabled
                              && !modeButton.pressed
                              && modeButton.labelGlowSource !== null
                              && modeButton.labelGlowSource.visible
            foregroundColor: modeButton.labelColor
            preferredGlowColor: modeButton.labelGlowColor
            radius: VisualLanguage.modeLabelGlowRadius
            samples: VisualLanguage.modeLabelGlowSamples
            opacity: modeButton.selected || modeButton.hovered
                     ? modeButton.labelGlowActiveOpacity
                     : modeButton.labelGlowIdleOpacity
        }
    }

    MouseArea {
        id: pointer
        anchors.fill: parent
        z: 10
        hoverEnabled: true
        enabled: modeButton.interactive
        acceptedButtons: Qt.LeftButton
        onPositionChanged: modeButton.pointerMoved()
        onExited: modeButton.pointerExited()
        onWheel: function(wheelEvent) { modeButton.wheel(wheelEvent); }
        onClicked: mouse=>{modeButton.activationModifiers=mouse.modifiers;modeButton.triggered();modeButton.activationModifiers=Qt.NoModifier}
        onDoubleClicked:mouse=>{if(modeButton.doubleClickEnabled){modeButton.doubleTriggered();mouse.accepted=true;}else mouse.accepted=false;}
    }
}
