import QtQuick
import QtTest
import "../../widgets" as W
import "../../widgets/SoulLayerStylePolicy.js" as Style
Item {
    id:root;width:660;height:420
    Rectangle{anchors.fill:parent;color:"#302f35"}
    W.SoulArtboardDraft{id:doc}
    readonly property var activeLayer:doc.selectedLayer(doc.selectedBoard)
    W.SoulArtboardLayerContent{id:display;x:10;y:10;width:120;height:120;board:doc.selectedBoard;layers:doc.layerList(board);zoom:1;objectPrefix:"liveFx"}
    W.SoulArtboardLayerContent{id:raw;x:145;y:10;width:120;height:120;board:doc.selectedBoard;layers:doc.layerList(board);zoom:1;objectPrefix:"rawFx";isolatedLayer:true}
    W.SoulLayerStyleDialog{id:dialog;parent:root;x:355;y:15;owner:doc}
    W.SoulArtworkSampler{id:sampler;onCompleted:(token,rgba,w,h)=>root.sampled=rgba;onRefused:(token,reason)=>root.error=reason}
    W.SoulCanvasExportCapture{id:exporter;onTileReady:tile=>root.exported=tile;onRefused:r=>root.error=r}
    property var sampled:null
    property string error:""
    property var exported:null
    function recipe(){return {version:4,colorOverlay:Style.defaults().colorOverlay,outline:Object.assign(Style.outlineDefaults(),{antiAlias:true}),dropShadow:Style.shadowDefaults(),outerGlow:Style.glowDefaults(),layerColor:Style.layerColorDefaults(),tone:Style.toneDefaults(),watercolorEdge:Style.watercolorDefaults()}}
    function apply(v){return doc.setLayerStyle(doc.selectedId,activeLayer.id,activeLayer.layerStyle??null,v)}
    function ink(x,y,color){return doc.beginStroke(x,y,color,20,100,"pen")&&doc.commitStroke()}
    TestCase{
        name:"SoulLayerFX";when:windowShown
        function initTestCase(){
            verify(ink(20,25,"#000000"))
            verify(ink(50,25,"#ffffff"))
            verify(ink(80,25,"#808080"))
            verify(ink(30,75,"#cc8844"))
            tryVerify(()=>display.sampleReady&&raw.sampleReady,5000)
        }
        function actualPixel(owner,x,y){
            const p=findChild(owner,owner===display?"liveFxStrokePaint_"+activeLayer.id:"rawFxStrokePaint_"+activeLayer.id);
            verify(!!p&&p.paintReady,p?.styleFailure??"no canvas")
            return Array.from(p.getContext("2d").getImageData(Math.floor(x*p.scale-p.panX),Math.floor(y*p.scale-p.panY),1,1).data)
        }
        function ready(){tryVerify(()=>display.sampleReady&&raw.sampleReady,5000);wait(120)}
        function test_01_twoColorDialogUndoAndSampler(){
            const prior=JSON.stringify(activeLayer.content);dialog.edit(doc.selectedBoard,activeLayer);wait(150)
            verify(dialog.visible)
            const tab=findChild(root,"soulLayerStyleExtraTab");verify(tab)
            mouseClick(tab,tab.width/2,tab.height/2);wait(75)
            const check=findChild(root,"soulLayerStyleLayerColorEnabled");verify(check.visible)
            mouseClick(check,check.width/2,check.height/2);wait(75);verify(check.checked)
            const dark=findChild(root,"soulLayerStyleDarkInk"),light=findChild(root,"soulLayerStyleLightInk")
            dark.text="#102030";light.text="#f0e0d0"
            const applyButton=findChild(root,"soulLayerStyleApply");mouseClick(applyButton,applyButton.width/2,applyButton.height/2);wait(150)
            verify(!dialog.visible,dialog.notice)
            compare(activeLayer.layerStyle.version,4)
            compare(JSON.stringify(activeLayer.content),prior)
            ready()
            compare(actualPixel(display,20,25),[16,32,48,255])
            compare(actualPixel(display,50,25),[240,224,208,255])
            compare(actualPixel(raw,20,25),[0,0,0,255])
            compare(actualPixel(raw,50,25),[255,255,255,255])
            root.sampled=null;verify(sampler.start(1,doc.selectedBoard,doc.layerList(doc.selectedBoard),1,1,true,20,25))
            tryVerify(()=>root.sampled!==null||root.error!=="",5000);compare(root.error,"");compare(root.sampled,[16,32,48,255])
            verify(doc.undoEdit());ready();compare(activeLayer.layerStyle,undefined);compare(actualPixel(display,20,25),[0,0,0,255])
            verify(doc.redoEdit());ready();compare(actualPixel(display,20,25),[16,32,48,255])
            dialog.edit(doc.selectedBoard,activeLayer);wait(100);mouseClick(findChild(root,"soulLayerStyleCancel"));wait(50)
            compare(activeLayer.layerStyle.layerColor.dark,"#102030")
        }
        function test_02_tone(){
            verify(apply(recipe()));ready()
            dialog.edit(doc.selectedBoard,activeLayer);wait(100)
            mouseClick(findChild(root,"soulLayerStyleExtraTab"));wait(70)
            const toneCheck=findChild(root,"soulLayerStyleToneEnabled");verify(toneCheck.enabled&&toneCheck.visible)
            mouseClick(toneCheck);verify(toneCheck.checked);wait(60)
            findChild(root,"soulLayerStyleToneAngle").text="0"
            mouseClick(findChild(root,"soulLayerStyleApply"));wait(100);verify(!dialog.visible,dialog.notice)
            compare(activeLayer.layerStyle.tone.recipe.angle,0);ready()
            const original=actualPixel(raw,80,25);compare(original,[128,128,128,255])
            let dots=0,clear=0
            for(let y=20;y<30;y++)for(let x=75;x<85;x++){const c=actualPixel(display,x,y);if(c[3]>240)dots++;if(!c[3])clear++}
            verify(dots>15&&clear>15,"actual screened luminance "+dots+"/"+clear)
            compare(actualPixel(display,50,25)[3],0)
            const s=doc.exportSnapshot(doc.selectedId)
            verify(doc.openArchived({ref:{id:"activeLayer-fx-native-reopen"},document:s}));ready()
            compare(activeLayer.layerStyle.tone.recipe.angle,0)
            compare(actualPixel(raw,80,25),original)
            let dots2=0;for(let y=20;y<30;y++)for(let x=75;x<85;x++)if(actualPixel(display,x,y)[3]>240)dots2++;
            compare(dots2,dots)
        }
        function test_03_watercolor_outline_export(){
            const v=recipe();verify(apply(v));ready()
            dialog.edit(doc.selectedBoard,activeLayer);wait(100)
            mouseClick(findChild(root,"soulLayerStyleExtraTab"));wait(70)
            const scroll=findChild(root,"soulLayerStyleFormScroll")
            scroll.contentY=Math.max(0,scroll.contentHeight-scroll.height);wait(100)
            const waterCheck=findChild(root,"soulLayerStyleWatercolorEnabled");verify(waterCheck.visible)
            mouseClick(waterCheck);verify(waterCheck.checked)
            findChild(root,"soulLayerStyleWatercolorSize").text="5"
            findChild(root,"soulLayerStyleWatercolorStrength").text="100"
            mouseClick(findChild(root,"soulLayerStyleApply"));wait(100);verify(!dialog.visible,dialog.notice)
            verify(activeLayer.layerStyle.watercolorEdge.enabled);ready()
            compare(actualPixel(display,30,75),actualPixel(raw,30,75))
            const edge=actualPixel(display,21,75),base=actualPixel(raw,21,75)
            verify(edge[0]<base[0]&&edge[3]===base[3],JSON.stringify([edge,base]))
            compare(actualPixel(display,17,75)[3],0)
            root.exported=null;verify(exporter.start(doc.selectedBoard,doc.layerList(doc.selectedBoard),120,120))
            tryVerify(()=>root.exported!==null||root.error!=="",5000)
            compare(root.error,"");verify(root.exported.rgba.length>0)
            const encoded=root.exported.rgba,chars="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/",i=(75*120+21)*4
            function byteAt(i){const o=Math.floor(i/3)*4,a=chars.indexOf(encoded[o]),b=chars.indexOf(encoded[o+1]),c=chars.indexOf(encoded[o+2]),d=chars.indexOf(encoded[o+3]);const v=(a<<18)|(b<<12)|(c<<6)|d;return (v>>(16-(i%3)*8))&255}
            verify(Math.abs(byteAt(i)-edge[0])<5&&Math.abs(byteAt(i+3)-edge[3])<3,JSON.stringify([edge,byteAt(i),byteAt(i+3)]))
            v.watercolorEdge.enabled=false;v.outline.enabled=true;v.outline.color="#ffffff";v.outline.size=4;v.outline.antiAlias=true;verify(apply(v));ready()
            const smooth=[];for(let x=12;x<22;x++)smooth.push(actualPixel(display,x,75)[3])
            dialog.edit(doc.selectedBoard,activeLayer);wait(100)
            scroll.contentY=Math.max(0,scroll.contentHeight-scroll.height);wait(100)
            const aa=findChild(root,"soulLayerStyleOutlineAA");verify(aa.visible&&aa.checked)
            mouseClick(aa);verify(!aa.checked)
            mouseClick(findChild(root,"soulLayerStyleApply"));wait(100);verify(!dialog.visible,dialog.notice)
            compare(activeLayer.layerStyle.outline.antiAlias,false);ready()
            const hard=[];for(let x=12;x<22;x++)hard.push(actualPixel(display,x,75)[3])
            verify(hard.some((a,i)=>a!==smooth[i]),JSON.stringify([smooth,hard]))
        }
    }
}
