import QtQuick
import QtTest
import "../../components" as C
Item {
 id: root
 width: 540; height: 210
 Rectangle { anchors.fill: parent; color: "#301C3A" }
 property int clicks: 0
 C.OpenButton { id: diagonal; x: 10; y: 10; width: 48; height: 48; onLeftClicked: root.clicks++ }
 C.OpenButton { id: horizontal; x: 75; y:10; width:180; height:48; label:"Owner"; onLeftClicked:root.clicks++ }
 C.OpenButton { id: right; x:270; y:10; width:48; height:48; rightFacing:true; onLeftClicked:root.clicks++ }
 C.OpenButton { id: unavailable; x:340; y:10; width:48;height:48; available:false }
 C.OpenActionContent { id: passive; x:10; y:80; width:160; height:48 }
 Rectangle { id: neutral; x:400; y:150;width: 60;height:40;color:"#301C3A" }
 TestCase {
  name:"OpenKeyState"; when:windowShown
  function checkState(b,kind) {
   const control=findChild(b,"openControlArtwork")
   const art=findChild(control,"openKeyArtwork")
   const mask=findChild(control,"openKeyMarkerMask")
   verify(control && art && mask)
   function state(s,border) {
    compare(control.inkState,s)
    verify(art.source.toString().endsWith("open-key-"+kind+(s?"-"+s:"")+".svg"))
    compare(b.activeBorderColor,border)
    verify(mask.source.toString().endsWith("open-key-"+kind+"-markers.svg"))
    tryCompare(art,"status",Image.Ready)
    wait(80)
    const image=grabImage(root)
    const pos=art.mapToItem(root,0,0)
    const target=s==="held"?C.Colors.black:s==="selected"?C.Colors.magenta:s==="hover"?C.Colors.orange:null
    let matched=0
    for(let y=Math.ceil(pos.y);y<Math.floor(pos.y+art.height);y++) for(let x=Math.ceil(pos.x);x<Math.floor(pos.x+art.width);x++) {
      const r=image.red(x,y),g=image.green(x,y),b0=image.blue(x,y)
      if(target ? Math.abs(r-target.r*255)+Math.abs(g-target.g*255)+Math.abs(b0-target.b*255)<16 : Math.min(r,g,b0)>153)
       matched++
    }
    verify(matched>=3,"actual structural pixels "+s+": "+matched)
   }
   mouseMove(neutral,20,20); wait(80)
   state("",C.Colors.orange)
   mouseMove(b,b.width/2,b.height/2);wait(80)
   state("hover",C.Colors.orange)
   mousePress(b,b.width/2,b.height/2,Qt.LeftButton);wait(80)
   state("held",C.Colors.magenta)
   mouseRelease(b,b.width/2,b.height/2,Qt.LeftButton);wait(80)
   state("hover",C.Colors.orange)
   b.selected=true; mouseMove(neutral,20,20);wait(80)
   state("selected",C.Colors.magenta)
   b.selected=false;wait(80)
   state("",C.Colors.orange)
   b.keyboardSelected=true;wait(80)
   state("hover",C.Colors.orange)
   b.keyboardSelected=false;wait(80)
   state("",C.Colors.orange)
  }
  function test_01_diagonal() { checkState(diagonal,"diagonal") }
  function test_02_horizontal() { checkState(horizontal,"horizontal") }
  function test_03_right() { checkState(right,"right"); compare(root.clicks,3) }
  function test_04_passive_and_disabled() {
   const c=findChild(passive,"openControlArtwork")
   passive.artworkHovered=true;compare(c.inkState,"hover")
   passive.artworkSelected=true;compare(c.inkState,"selected")
   passive.artworkPressed=true;compare(c.inkState,"held")
   passive.artworkPressed=false;passive.artworkSelected=false;passive.artworkHovered=false;compare(c.inkState,"")
   mouseMove(unavailable,20,20);mousePress(unavailable,20,20,Qt.LeftButton);wait(80)
   compare(findChild(unavailable,"openControlArtwork").inkState,"")
   mouseRelease(unavailable,20,20,Qt.LeftButton)
   compare(root.clicks,3)
  }
 }
}
