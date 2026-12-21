import QtQuick
import QtTest
import "../../../components/Px7MiniDisc.js" as Disc

TestCase {
    name:"Px7MiniDiscReceipt"
    property var proof: ({kind:"minidisc-aac",codec:"aac",path:"/tmp/synthetic.m4a",
        uri:"file:///tmp/synthetic.m4a",name:"synthetic.m4a",identity:"1:2:3:4:5"})
    function test_preserveSizeAndTypedSlot_data() {
        return [{tag:"compact",ruler:150},{tag:"standard",ruler:195}];
    }
    function test_preserveSizeAndTypedSlot(data) {
        const token=Disc.issue(proof,data.ruler/120);
        verify(Disc.valid(token));
        compare(token.width,68*data.ruler/120);
        compare(token.height,72*data.ruler/120);
        compare(Disc.mediaDiameterMm,64);
        verify(Disc.same(token,proof));
        verify(!Disc.same(token,Object.assign({},proof,{identity:"5:4:3:2:1"})));
        const mouth={x:5,y:200,width:token.width+20};
        const lined={x:15,y:199,width:token.width,height:token.height};
        verify(Disc.entrance(token,lined,mouth));
        verify(!Disc.entrance(token,lined,{x:5,y:200,width:token.width-1}));
        verify(!Disc.entrance(token,Object.assign({},lined,{x:55}),mouth));
        verify(!Disc.entrance(token,Object.assign({},lined,{y:209}),mouth));
        verify(!Disc.entrance(token,Object.assign({},lined,{height:15}),mouth));
        verify(!Disc.entrance({kind:"take"},lined,mouth));
    }
}
