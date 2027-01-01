import QtQuick
import QtTest
import "../../widgets" as W
Item{
    id:root;width:260;height:650
    QtObject{
        id:session;property bool busy:false
        property var result:({space:"CMYK"})
        function changeTone(tone){result=Object.assign({},result,{tone:tone});return true}
    }
    W.SoulProofToneFields{id:menu;width:parent.width;session:session}
    TestCase{
        name:"ProofTone";when:windowShown
        function click(name){const x=findChild(menu,name);verify(!!x,name);mouseClick(x,x.width/2,x.height/2);wait(50);return x}
        function enter(name,value){const x=click(name);x.forceActiveFocus();keyClick(Qt.Key_A,Qt.ControlModifier);for(const c of value)keyClick(Qt.Key_0+Number(c));wait(50)}
        function test_channels(){
            click("soulProofToneOpen")
            enter("soulProofToneOutputBlack","10")
            click("soulProofToneApply")
            compare(session.result.tone.C.outputBlack,10)
            const kindCombo=findChild(menu,"soulProofToneKind");kindCombo.forceActiveFocus();keyClick(Qt.Key_Down);keyClick(Qt.Key_Return);wait(70);
            compare(kindCombo.currentIndex,1);
            enter("soulProofTonePoint2","90");click("soulProofToneApply");
            compare(session.result.tone.C.kind,"curves");compare(session.result.tone.C.points[2],90);
            click("soulProofToneChannel_K")
            enter("soulProofToneOutputWhite","180")
            click("soulProofToneApply")
            compare(session.result.tone.K.outputWhite,180)
            compare(session.result.tone.C.points[2],90)
            click("soulProofToneResetChannel")
            verify(!session.result.tone.K)
            compare(session.result.tone.C.points[2],90)
            click("soulProofToneOff")
            compare(session.result.tone,null)
            session.result={space:"RGB"}
            verify(!menu.visible)
        }
    }
}
