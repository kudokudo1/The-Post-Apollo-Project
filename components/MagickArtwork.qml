import QtQuick
import QtQuick.Window
import "MagickSparkPolicy.js" as Sparks

// Passive canonical artwork. Pointer/action ownership stays entirely in its
// caller. Local SVG texture layers keep exact authored alpha and contours.
// Only one star's pigment/opacity changes, and only while visible.
Item {
    id: art
    objectName:"magickArtwork"
    property bool animationEnabled:true
    property bool compactArtwork:false
    // The owning button supplies its existing interaction state. Only
    // the four white structural elements change; the exact star and sweep
    // inks and clock are wholly independent.
    property string wandState:"idle"
    property string wandGlowState:"idle"
    readonly property string wandSuffix: ["hover","active","press"].includes(wandState)?"-"+wandState:""
    readonly property bool wandGlowActive:presenting&&["hover","active"].includes(wandGlowState)
    function artworkSource(stem){return Qt.resolvedUrl("../assets/icons/magick/"+stem+wandSuffix+".svg")}

    readonly property bool presenting:visible&&width>=8&&height>=8
        && Window.window!==null&&Window.window.visible
    readonly property bool participating:presenting&&animationEnabled
    readonly property int rasterSide:Math.min(128,Math.max(1,Math.ceil(Math.min(width,height)*Screen.devicePixelRatio)))
    readonly property int activeIndex:MagickSparkClock.activeIndex
    readonly property var currentRoles:participating?MagickSparkClock.roles:Sparks.DEFAULT
    readonly property real faceOpacity:participating?MagickSparkClock.faceOpacity:1
    readonly property real haloOpacity:participating?MagickSparkClock.haloOpacity:0
    readonly property real brightOpacity:participating?MagickSparkClock.brightOpacity:0
    readonly property bool ready:compactArtwork?compact.item?.ready===true:(animated.item?.ready===true||resting.item?.status===Image.Ready)
    Accessible.ignored:true
    function sync() {if(participating)MagickSparkClock.observe(art);else MagickSparkClock.forget(art)}
    onParticipatingChanged:sync()
    Component.onCompleted:sync()
    Component.onDestruction:MagickSparkClock.forget(art)
    Loader {
        id:wandHash
        objectName:"magickWandHashHost"
        anchors.centerIn:parent;width:Math.min(parent.width,parent.height);height:width
        active:art.wandGlowActive
        z:-1
        sourceComponent:Item {
            Image {
                id:wandInk
                objectName:"magickWandGlowInk"
                anchors.fill:parent
                visible:false
                source:art.wandGlowActive?Qt.resolvedUrl("../assets/icons/magick/"+(art.compactArtwork?"compact-wand-glow-":"wand-glow-")+art.wandGlowState+".svg"):""
                sourceSize:Qt.size(art.rasterSide,art.rasterSide)
                smooth:true;asynchronous:false
            }
            SafeGaussianBlur {
                objectName:"magickWandHash"
                anchors.fill:wandInk
                safeSource:wandInk
                requestedVisible:art.wandGlowActive&&wandInk.status===Image.Ready
                radius:VisualLanguage.textHashRadius
                samples:VisualLanguage.textHashSamples
                opacity:VisualLanguage.textHashOpacity
                transparentBorder:true
            }
        }
    }
    Loader {
        id:resting
        anchors.centerIn:parent;width:Math.min(parent.width,parent.height);height:width
        active:art.presenting&&!art.compactArtwork&&(!art.participating||animated.item?.ready!==true)
        sourceComponent:Image {
            source:art.artworkSource("default")
            sourceSize:Qt.size(art.rasterSide,art.rasterSide)
            smooth:true;asynchronous:false;retainWhileLoading:true
        }
    }
    Loader {
        id:animated
        anchors.centerIn:parent;width:Math.min(parent.width,parent.height);height:width
        active:art.participating&&!art.compactArtwork
        visible:item?.ready===true
        sourceComponent:Item {
            id: layers
            readonly property bool initiallyReady:base.status===Image.Ready&&sparkCount.readyCount===12
            property bool ready:false
            onInitiallyReadyChanged:if(initiallyReady)ready=true
            Component.onCompleted:if(initiallyReady)ready=true
            Image {
                id:base;objectName:"magickBaseArtwork"
                anchors.fill:parent
                source:art.artworkSource("base")
                sourceSize:Qt.size(art.rasterSide,art.rasterSide)
                smooth:true;asynchronous:false;retainWhileLoading:true
            }
            // Local glow footprint is centred over the exact active star
            // geometry; no full-icon blur, shadow source or effect texture.
            Image {
                id:halo
                objectName:"magickActiveHalo"
                readonly property var center:Sparks.CENTERS[art.activeIndex]
                width:Math.min(layers.width,center[2]*layers.width/128*1.95)
                height:width
                x:center[0]*layers.width/128-width/2
                y:center[1]*layers.height/128-height/2
                source:Sparks.halo(art.currentRoles[art.activeIndex])
                sourceSize:Qt.size(Math.max(1,Math.ceil(width*Screen.devicePixelRatio)),Math.max(1,Math.ceil(height*Screen.devicePixelRatio)))
                smooth:true;asynchronous:false;retainWhileLoading:true
                opacity:art.haloOpacity;visible:opacity>0
            }
            Repeater {
                id:sparkCount
                model:12
                readonly property int readyCount:{
                    let count=0;
                    for(let i=0;i<sparkCount.count;i++)if(itemAt(i)?.readyInk)count++;
                    return count;
                }
                delegate:Image {
                    required property int index
                    objectName:"magickSpark_"+index
                    readonly property string role:art.currentRoles[index]
                    readonly property bool readyInk:status===Image.Ready
                    anchors.fill:parent
                    source:Sparks.source(index,role)
                    sourceSize:Qt.size(art.rasterSide,art.rasterSide)
                    smooth:true;asynchronous:false;retainWhileLoading:true
                    opacity:index===art.activeIndex?art.faceOpacity:1
                }
            }
            // One exact cream-colored mask adds the brightest star core,
            // never a bright wash across the wand or passive stars.
            Image {
                objectName:"magickActiveBrightInk"
                anchors.fill:parent
                source:Sparks.source(art.activeIndex,"cream")
                sourceSize:Qt.size(art.rasterSide,art.rasterSide)
                smooth:true;asynchronous:false;retainWhileLoading:true
                opacity:art.brightOpacity;visible:opacity>0
            }
        }
    }

    Loader {
        id:compact
        objectName:"magickCompactHost"
        anchors.centerIn:parent;width:Math.min(parent.width,parent.height);height:width
        active:art.presenting&&art.compactArtwork
        sourceComponent:Item {
            id:small
            readonly property bool ready:smallBase.status===Image.Ready&&compactStars.readyCount===Sparks.COMPACT_SLOTS.length
            readonly property int activeSlot:art.activeIndex%Sparks.COMPACT_SLOTS.length
            readonly property var slot:Sparks.COMPACT_SLOTS[activeSlot]
            Image {
                id:smallBase;objectName:"magickCompactBase"
                anchors.fill:parent;source:art.artworkSource("compact-base")
                sourceSize:Qt.size(art.rasterSide,art.rasterSide)
                smooth:true;asynchronous:false;retainWhileLoading:true
            }
            Image {
                objectName:"magickCompactHalo"
                width:Math.min(small.width,small.slot[2]*small.width/32*1.8);height:width
                x:small.slot[0]*small.width/32-width/2;y:small.slot[1]*small.height/32-height/2
                source:Sparks.halo(art.currentRoles[art.activeIndex])
                sourceSize:Qt.size(Math.max(1,Math.ceil(width*Screen.devicePixelRatio)),Math.max(1,Math.ceil(height*Screen.devicePixelRatio)))
                smooth:true;asynchronous:false;retainWhileLoading:true
                opacity:art.haloOpacity;visible:opacity>0
            }
            Repeater {
                id:compactStars
                model:Sparks.COMPACT_SLOTS
                readonly property int readyCount:{
                    let n=0;for(let i=0;i<count;i++)if(itemAt(i)?.readyInk)n++;return n
                }
                delegate:Image {
                    required property int index
                    required property var modelData
                    objectName:"magickCompactSpark_"+index
                    readonly property bool activeSpark:art.participating&&index===small.activeSlot
                    readonly property string role:activeSpark?art.currentRoles[art.activeIndex]:modelData[3]
                    readonly property bool readyInk:status===Image.Ready
                    width:modelData[2]*small.width/32;height:width
                    x:modelData[0]*small.width/32-width/2;y:modelData[1]*small.height/32-height/2
                    source:Sparks.compactSpark(role)
                    sourceSize:Qt.size(Math.max(1,Math.ceil(width*Screen.devicePixelRatio)),Math.max(1,Math.ceil(height*Screen.devicePixelRatio)))
                    smooth:true;asynchronous:false;retainWhileLoading:true
                    opacity:activeSpark?art.faceOpacity:1
                }
            }
            Image {
                objectName:"magickCompactBrightInk"
                width:small.slot[2]*small.width/32;height:width
                x:small.slot[0]*small.width/32-width/2;y:small.slot[1]*small.height/32-height/2
                source:Sparks.compactSpark("cream")
                sourceSize:Qt.size(Math.max(1,Math.ceil(width*Screen.devicePixelRatio)),Math.max(1,Math.ceil(height*Screen.devicePixelRatio)))
                smooth:true;asynchronous:false;retainWhileLoading:true
                opacity:art.brightOpacity;visible:opacity>0
            }
        }
    }
}
