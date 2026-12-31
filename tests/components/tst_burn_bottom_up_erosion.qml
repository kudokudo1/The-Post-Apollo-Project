import QtQuick
import QtTest
import "../../components"
Item {
    id:root;width:240;height:220
    Rectangle{anchors.fill:parent;color:"#16051F"}
    BurnButton {
        id:button;x:70;y:80;width:60;height:60;burnTargetKey:"exact:fixture:1"
        onBurnCommitRequested:(key,token)=>finishBurn(key,token,true)
    }
    BurnReceiptLayer {id:receipts;anchors.fill:parent;z:100}
    TestCase {
        name:"BottomUpBurnErosion"
        when:windowShown
        function ink(img,ya,yb){let n=0;for(let y=Math.max(5,ya);y<Math.min(img.height-5,yb);y++)for(let x=10;x<img.width-10;x++){const c=img.pixel(x,y);if((c.r>.50&&c.g<c.r*.65)||(c.b>.75&&c.g>.75))n++};return n}
        function test_success_erodes_original_svg_bottom_up(){
            const ash=findChild(button,"burnAshFeedback")
            verify(ash);tryCompare(ash,"artworkReady",true)
            const art=findChild(ash,"burnErodedArtwork")
            verify(art);compare(findChild(button,"burnLoadBar"),null)
            mouseClick(button,30,30,Qt.RightButton);compare(button.burnState,"success");mouseMove(root,5,5)
            const fire=findChild(ash,"burnAshPixels");fire.visible=false
            wait(80);const early=grabImage(button)
            const earlyTop=ink(early,0,30),earlyBottom=ink(early,30,60)
            verify(earlyTop>0&&earlyBottom>0,"actual SVG pixels "+earlyTop+" "+earlyBottom)
            tryVerify(()=>ash.burnedFraction>.5,1800);wait(50)
            const mid=grabImage(button);verify(ink(mid,30,60)<earlyBottom/5,"bottom material vanishes "+ink(mid,30,60)+" vs "+earlyBottom);verify(ink(mid,0,30)>0,"upper material survives")
            tryCompare(ash,"burnedFraction",1,2500);wait(60)
            const late=grabImage(button);compare(ink(late,0,60),0)
            verify(ash.active);verify(button.burnState==="success");fire.visible=true
            // Receipt feedback remains non-actionable and the new exact target
            // remains immediately usable during old combustion.
            button.burnTargetKey="exact:fixture:2";mouseClick(button,30,30,Qt.RightButton);compare(button.burnState,"success")
        }
    }
}
