import QtQuick
import QtTest
import "../../widgets" as W
Item{
    id:root;width:850;height:460
    Rectangle{anchors.fill:parent;color:"#140d24";z:-10}
    W.SoulArtboardDraft{id:artDoc}
    W.SoulLayoutDraft{id:layoutDraft}
    Image{id:lut;visible:false;source:"soul-proof-fixture.png";smooth:true}
    W.SoulPaletteProof{id:palette}
    QtObject{id:viewport;property var doc:artDoc;property var paletteProof:palette}
    W.SoulPaneThreeEditor{id:editor;x:0;y:0;width:260;height:340;draft:layoutDraft.colorDraft;guideViewport:viewport}
    W.SoulPaneFourModeOne{id:sets;x:275;y:0;width:250;height:340;draft:layoutDraft;paletteProof:palette}
    W.SoulPaneEightBrushPreview{id:brush;x:0;y:355;width:260;height:95;draft:layoutDraft;viewport:viewport}
    W.SoulInkSwatches{id:swatch;x:550;y:10;width:65;height:60;sideLimit:35;draft:layoutDraft.colorDraft;guideViewport:viewport}
    TestCase{
        name:"SoulPaletteProof";when:windowShown
        function pixel(item,x,y){
            const p=item.mapToItem(root,x,y),im=grabImage(root);
            return [im.red(Math.round(p.x),Math.round(p.y)),im.green(Math.round(p.x),Math.round(p.y)),im.blue(Math.round(p.x),Math.round(p.y))];
        }
        function matches(value,expected){return Math.abs(value.r-expected.r)<.02&&Math.abs(value.g-expected.g)<.02&&Math.abs(value.b-expected.b)<.02}
        function test_palette(){
            layoutDraft.selectOpeningPencil();verify(brush.supported)
            verify(layoutDraft.colorDraft.selectHex("#00ff00"));verify(layoutDraft.colorSetDraft.addColor("#00ff00",255))
            wait(140)
            const rawHex=layoutDraft.colorDraft.selectedHex, rawHistory=JSON.stringify(layoutDraft.colorDraft.colorHistory),rawSets=JSON.stringify(layoutDraft.colorSetDraft.colors)
            const wheel=findChild(editor,"soulPane3HsvWheel"),field=findChild(editor,"creationStationColorField")
            verify(!!wheel&&!!field)
            const x=wheel.centerX+Math.cos(Math.PI*1.63)*wheel.ringMarkerRadius,y=wheel.centerY+Math.sin(Math.PI*1.63)*wheel.ringMarkerRadius
            const before=pixel(field,x,y)
            const chip=findChild(editor,"soulPane3SelectedColor"),setChip=findChild(sets,"soulColorSetSwatch_0")
            verify(!!chip&&!!setChip)
            palette.texture=lut;palette.lutUri=Qt.resolvedUrl("soul-proof-fixture.png").toString();tryCompare(palette,"ready",true);wait(160)
            const display=palette.color("#00ff00")
            verify(matches(chip.color,display));verify(matches(setChip.idleFillColor,display))
            verify(field.layer.enabled)
            const after=pixel(field,x,y),expected=palette.color(Qt.rgba(before[0]/255,before[1]/255,before[2]/255,1))
            verify(after.every((v,i)=>Math.abs(v-[expected.r*255,expected.g*255,expected.b*255][i])<=4),"wheel actual "+after+" expected "+expected)
            compare(layoutDraft.colorDraft.selectedHex,rawHex);compare(JSON.stringify(layoutDraft.colorDraft.colorHistory),rawHistory);compare(JSON.stringify(layoutDraft.colorSetDraft.colors),rawSets)
            // Actual pointer selection returns the numerical original, not the
            // simulated monitor color displayed in the swatch.
            verify(layoutDraft.colorDraft.selectHex("#ff0000"));mouseClick(setChip,setChip.width/2,setChip.height/2);tryCompare(layoutDraft.colorDraft,"selectedHex","#00FF00")
            sets.historyMode=true;wait(120)
            const h=findChild(sets,"soulColorHistoryChip_0");verify(!!h&&matches(h.idleFillColor,display))
            editor.mode=2;wait(150)
            const track=findChild(editor,"selectorHorizontalSemanticTrack");verify(!!track&&track.layer.enabled)
            const dab=findChild(brush,"soulBrushPreviewDabInk");verify(!!dab&&dab.layer.enabled)
            palette.lutUri="";palette.texture=null;tryCompare(palette,"ready",false);wait(130)
            verify(!track.layer.enabled&&!dab.layer.enabled);compare(chip.color,"#00ff00")
        }
    }
}
