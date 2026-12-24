import QtQuick
import QtTest
import "../../../widgets" as Deck
import "../../../widgets/MediaDeckPx7WellMaterial.js" as Well

Item {
    id: stage
    width:240; height:240
    Rectangle {
        id: backdrop
        width: paint.width; height: paint.height
        color:"#211229"
        Canvas {
            id: paint
            width:120; height:width
            property int stack:0
            property bool spindle:false
            onStackChanged:requestPaint()
            onSpindleChanged:requestPaint()
            onWidthChanged:requestPaint()
            onAvailableChanged:if(available)requestPaint()
            onPaint: {
                const c=getContext("2d"),center=width/2;
                c.reset();
                Well.paintRecessWall(c,center,center-1,1);
                c.save(); c.translate(center,center);
                // Model real overlapping annular faces and their limited
                // depth wash; repeated layers must not tint the bore.
                const layers=[];
                for(let i=0;i<stack;i++) layers.push({x:0,y:0,radius:center*(.88-i*.10)});
                for(let i=0;i<layers.length;i++) {
                    const layer=layers[i],r=layer.radius;
                    Well.paintRing(c,r,center*.24,"#9cacb9");
                    Well.paintDiscWash(c,r,Well.guaranteedCover(0,0,layers.slice(i+1)),
                        center*.24,.35,i<layers.length-1);
                }
                c.restore();
                if(spindle)Well.paintSpindle(c,center,center*.136);
            }
        }
        Deck.MediaDeckPx7OpenTapeRack {
            id:rack
            visible:false
            wellRadius:paint.width/2
            receipts:[]
            capacity:4
        }
    }
    TestCase {
        name:"Px7WellMaterial"
        when:windowShown
        function test_depth_data(){return [{tag:"compact",w:120},{tag:"standard",w:200}]}
        function test_depth(data) {
            paint.width=data.w;paint.stack=0;paint.spindle=false;rack.visible=false;
            wait(120);
            const mid=Math.floor(data.w/2);
            const empty=grabImage(backdrop);
            const floor=empty.pixel(mid,mid).toString();
            verify(empty.pixel(mid,3).toString()!==floor,"fixed recess must have lit/shadowed wall");
            paint.stack=1;wait(120);
            const single=grabImage(backdrop);
            compare(single.pixel(mid,mid).toString(),floor,"single disc darkened real bore");
            paint.stack=4;wait(120);
            const full=grabImage(backdrop);
            compare(full.pixel(mid,mid).toString(),floor,"full stack compounded wash over bore");
            // The top visible art's shade should not depend on hidden layers.
            compare(full.pixel(mid,mid-Math.floor(mid*.37)).toString(),
                single.pixel(mid,mid-Math.floor(mid*.37)).toString());
            paint.stack=0;paint.spindle=true;wait(120);
            const pin=grabImage(backdrop);
            const metal=pin.pixel(mid,mid-Math.floor(mid*.095));
            const emptyPixel=empty.pixel(mid,mid-Math.floor(mid*.095));
            verify(metal.r>emptyPixel.r+.18 && metal.b>emptyPixel.b+.18,"empty spindle blends into floor");
            paint.spindle=false;rack.visible=true;wait(120);
            const tape=grabImage(backdrop);
            // Existing gaps reveal the actual shared floor, not another
            // duplicate opaque rack circle; occupied areas have inset paint.
            compare(tape.pixel(mid,mid).toString(),floor);
            verify(tape.pixel(Math.floor(data.w*.23),Math.floor(data.w*.26)).toString()!==floor);
        }
    }
}
