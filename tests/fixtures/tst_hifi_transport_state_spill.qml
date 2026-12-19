import QtQuick
import QtQuick.Window
import QtTest
import "../../components" as Post
Item {
    Window {
        id: win
        width: 240; height: 160; visible: true
        Rectangle {
            id: stage
            anchors.fill: parent
            color: "#241727"
            Post.PlaybackTransportKey {
                id: key
                x: 70; y: 57; width: 88; height: 38
                symbol: "play"
                accessibleLabel: "Play"
                compactMaterial: Post.Colors.forestPlastic("post-apollo-black")
            }
            Post.ActionButton {
                id: molded
                x: 70; y: 109; width: 88; height: 30
                label: "QUEUE"
                moldedInkStates: true
                raisedUnavailableMoldedCap: true
                plasticMaterial: Post.Colors.forestPlastic("post-apollo-black")
            }
        }
    }
    TestCase {
        name: "HiFiTransportStateSpill"
        when: win.visible
        function find(item,n) {
            if (item.objectName===n) return item;
            for (const child of item.children||[]) { const c=find(child,n);if(c)return c; }
            return null;
        }
        function test_moldedCapDoesNotSinkUntilPressed() {
            const face=find(molded,"moldedActionKeyFace")
            const shade=find(molded,"moldedActionKeyPressedShade")
            verify(face&&shade)
            const y=face.y
            molded.available=false
            compare(face.y,y)
            verify(molded.moldedKeyUnpowered && !shade.visible)
            mousePress(stage,100,123,Qt.LeftButton)
            verify(!molded.pressed && face.y===y)
            mouseRelease(stage,100,123,Qt.LeftButton)
            molded.available=true
            mousePress(stage,100,123,Qt.LeftButton)
            verify(molded.pressed && shade.visible)
            compare(face.y,y+4)
            mouseRelease(stage,100,123,Qt.LeftButton)
            compare(face.y,y)
        }
        function test_exactStates() {
            const face=find(key,"mediaDeckTransportInsetCap")
            const rim=find(key,"mediaDeckTransportRimSpill")
            const art=find(key,"mediaDeckTransportArtworkHalo")
            verify(face&&rim&&art)
            const paint=face.color.toString()
            const restY=face.y
            mouseMove(stage,12,12)
            key.compactStateSpill=true
            compare(rim.active,false)
            verify(key.restingAccent)
            compare(art.requestedVisible,true)
            mouseMove(stage,100,73)
            tryVerify(()=>key.hovered)
            compare(key.compactRim.toString(),Post.Colors.yellow.toString())
            compare(art.color.toString(),Post.Colors.orange.toString())
            compare(face.color.toString(),paint)
            compare(rim.active,true)
            key.compactStateSpill=false
            compare(key.compactRim.toString(),Post.Colors.cyan.toString())
            compare(rim.active,false)
            key.compactStateSpill=true
            mousePress(stage,100,73,Qt.LeftButton)
            compare(key.pressed,true)
            compare(face.y,restY+4)
            compare(key.compactInk.toString(),Post.Colors.black.toString())
            compare(key.compactRim.toString(),Post.Colors.magenta.toString())
            compare(art.color.toString(),Post.Colors.magenta.toString())
            compare(rim.active,true)
            compare(face.color.toString(),paint)
            mouseRelease(stage,100,73,Qt.LeftButton)
            key.available=false
            compare(face.y,restY)
            compare(face.color.toString(),paint)
            compare(rim.active,false)
            compare(art.requestedVisible,false)
            compare(key.compactInk.toString(),Post.Colors.black.toString())
        }
    }
}
