import QtQuick
import Qt5Compat.GraphicalEffects
import "CreationStationNegativeRecipe.js" as Recipe

// Owns only preview composition. The caller owns a static, shape-local draft
// subtree and supplies a revision whenever any underlying appearance changes.
Item {
    id: surface
    default property alias contentData: artwork.data
    property var negativeHoles: []
    property var appearanceRevision
    readonly property var parsedHoles: Recipe.normalize(negativeHoles)
    readonly property bool masking: parsedHoles !== null && parsedHoles.length > 0
    readonly property bool software: GraphicsInfo.api === GraphicsInfo.Software
    readonly property bool snapshotNeeded: masking && software
    readonly property bool ready: parsedHoles !== null
        && (!snapshotNeeded || (picture.imageReady && acceptedRevision === generation))
    property int generation: 0
    property int acceptedRevision: -1
    property bool captureActive: false
    clip: masking

    function requestRecompose() {
        generation++
        aperture.requestPaint()
        picture.requestPaint()
        if(snapshotNeeded && visible && width>0 && height>0) captureTimer.restart()
    }
    onNegativeHolesChanged: requestRecompose()
    onAppearanceRevisionChanged: requestRecompose()
    onWidthChanged: requestRecompose()
    onHeightChanged: requestRecompose()
    onVisibleChanged: requestRecompose()
    onSnapshotNeededChanged: {
        if(!snapshotNeeded) picture.release()
        requestRecompose()
    }
    Component.onCompleted: requestRecompose()

    // One coalesced grab on draft edits, never continuous frame acquisition.
    Timer {
        id: captureTimer
        interval: 34
        onTriggered: {
            if(!surface.snapshotNeeded || !surface.visible || surface.captureActive) return
            const ticket=surface.generation
            surface.captureActive=true
            const started=artwork.grabToImage(result=>{
                surface.captureActive=false
                if(!surface.snapshotNeeded || !surface.visible) return
                if(ticket!==surface.generation) { captureTimer.restart(); return }
                picture.accept(result)
                surface.acceptedRevision=ticket
            },Qt.size(Math.max(1,Math.ceil(surface.width)),Math.max(1,Math.ceil(surface.height))))
            if(!started) surface.captureActive=false
        }
    }

    Canvas {
        id: aperture
        width: surface.width; height: surface.height
        x: -width-1
        visible: surface.masking && !surface.software
        onPaint: {
            const ctx=getContext("2d");ctx.reset();ctx.clearRect(0,0,width,height)
            if(!surface.parsedHoles) return
            ctx.fillStyle="white"
            for(const h of surface.parsedHoles) { Recipe.path(ctx,h,width,height);ctx.fill() }
        }
    }

    Item {
        id: artwork
        width: surface.width
        height: surface.height
        x: surface.snapshotNeeded ? -width-1 : 0
        visible: surface.parsedHoles !== null
        layer.enabled: surface.masking && !surface.software
        layer.effect: OpacityMask { maskSource: aperture; invert: true }
    }

    Canvas {
        id: picture
        anchors.fill: parent
        visible: surface.snapshotNeeded
        opacity: surface.ready ? 1 : 0
        property var retainedGrab: null
        property url imageUrl: ""
        property bool imageReady: false
        function release() {
            imageReady=false
            if(imageUrl.toString()!=="") unloadImage(imageUrl)
            imageUrl=""
            retainedGrab=null
        }
        function accept(result) {
            release()
            retainedGrab=result
            imageUrl=result.url
            loadImage(imageUrl)
            imageReady=isImageLoaded(imageUrl)
            requestPaint()
        }
        onImageLoaded: { imageReady=isImageLoaded(imageUrl); requestPaint() }
        onPaint: {
            const ctx=getContext("2d"); ctx.reset();ctx.clearRect(0,0,width,height)
            if(!imageReady || !surface.parsedHoles) return
            ctx.drawImage(imageUrl,0,0,width,height)
            ctx.globalCompositeOperation="destination-out"; ctx.fillStyle="black"
            for(const h of surface.parsedHoles) { Recipe.path(ctx,h,width,height);ctx.fill() }
        }
    }
}
