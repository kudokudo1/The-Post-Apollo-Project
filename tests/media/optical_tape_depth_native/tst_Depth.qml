import QtQuick
import QtTest
import "../../../widgets" as Widgets
TestCase {
    id: testCase
    name: "Exact turned cassette depth"
    width: 360; height: 300
    when: windowShown
    property var tape: Object.freeze({id:"cassette:1",folder:"/fixture/music",label:"Fixture",palette:"apollo",scale:.8,width:225.5*.8,height:132.5*.8})
    Widgets.MediaDeckOpticalSourceCartridge {
        id: slot; width: 185; x: 60; y: 50
    }
    function test_both_sideways_directions() {
        for (const turn of [1,3]) {
            slot.stagedPacket={kind:"tape",media:tape,feedTurns:turn};
            wait(60)
            compare(slot.stagedHeight,Math.floor(tape.width*.5))
            const clip=findChild(slot,"cartridgeStagedAperture")
            const envelope=findChild(clip,"cartridgeExactTurnedEnvelope")
            const face=findChild(envelope,"cartridgeExactTurnedFace")
            verify(clip && envelope && face)
            const e=envelope.mapToItem(clip,envelope.width/2,envelope.height/2)
            const a=face.mapToItem(clip,face.frontPaintBounds.x*tape.scale,face.frontPaintBounds.y*tape.scale)
            const b=face.mapToItem(clip,(face.frontPaintBounds.x+face.frontPaintBounds.width)*tape.scale,
                (face.frontPaintBounds.y+face.frontPaintBounds.height)*tape.scale)
            compare(Math.round(Math.min(a.x,b.x)),0)
            compare(Math.round(Math.max(a.x,b.x)),Math.round(slot.stagedWidth))
            compare(Math.round(Math.max(a.y,b.y)),Math.round(clip.height))
            verify(Math.abs(Math.min(a.y,b.y)-(clip.height-tape.width))<.75)
            verify(Math.abs(e.x-slot.stagedWidth/2)<1)
        }
    }
}
