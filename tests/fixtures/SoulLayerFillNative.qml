import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot{
 id:h
 property int step:0
 property int ticks:0
 property bool guard:false
 property var pixels:null
 property var exportPixels:null
 property int middleValue:0
 property var style:{return {version:3,colorOverlay:{enabled:false,color:"#ff00ff",opacity:100},outline:{enabled:true,color:"#00ff00",opacity:100,size:4},outerGlow:{enabled:false,color:"#0000ff",opacity:100,size:8},dropShadow:{enabled:false,color:"#0000ff",opacity:100,size:5,offsetX:5,offsetY:3}}}
 TestEvent{id:pointer}
 SoulArtboardDraft{id:doc}
 SoulLayoutDraft{id:layout}
 SoulCanvasArchiveReader{id:archive;doc:doc}
 Window{id:window;visible:true;width:1400;height:900;color:"#14101f"
    SoulWorkspace{id:work;anchors.fill:parent;draft:layout;artboardDraft:doc;canvasArchive:archive;editorOpen:false;artboardOpen:false;helpOpen:false}
    SoulArtworkSampler{id:proof;onCompleted:(token,rgba,w,hh)=>h.pixels=rgba;onRefused:(token,reason)=>h.check(false,reason)}
    SoulCanvasExportCapture{id:exporter;onTileReady:tile=>h.exportPixels=h.decode(tile.rgba);onRefused:reason=>h.check(false,reason)}
 }
 function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children||[]){const q=find(c,n);if(q)return q;}return null;}
 function get(n){return find(work,n);}
 function check(ok,label){if(!ok){console.error("SOUL_LAYER_FILL_FAIL",step,label,doc.notice,JSON.stringify([rgba(30,30),rgba(21,30),rgba(19,30)]));Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i,x){return !!i&&pointer.mouseClick(i,x===undefined?i.width/2:x,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function sample(raw=false){pixels=null;return proof.start(step,doc.selectedBoard,doc.layerList(doc.selectedBoard),64,64,!raw);}
 function rgba(x,y,data=pixels){return data?.slice((y*64+x)*4,(y*64+x)*4+4)??[];}
 function near(a,b,t=2){return Math.abs(a-b)<=t;}
 function decode(s){const chars="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";let out=[];for(let i=0;i<s.length;i+=4){const n=(chars.indexOf(s[i])<<18)|(chars.indexOf(s[i+1])<<12)|((s[i+2]==="="?0:chars.indexOf(s[i+2]))<<6)|(s[i+3]==="="?0:chars.indexOf(s[i+3]));out.push((n>>16)&255);if(s[i+2]!=="=")out.push((n>>8)&255);if(s[i+3]!=="=")out.push(n&255);}return out;}
 function setStyle(value){const b=doc.selectedBoard,l=doc.selectedLayer(b);return doc.setLayerStyle(b.id,l.id,l.layerStyle??null,value);}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
    if(h.guard)return;h.guard=true;try{
    if(++h.ticks>200){h.check(false,"timeout");return;}
    const v=h.get("soulWorkspaceViewport"),slider=h.get("soulPane6FillSlider"),l=doc.selectedLayer(doc.selectedBoard);if(!v)return;
    if(h.step===0){window.requestActivate();v.forceActiveFocus();if(!window.active)return;
       if(Quickshell.env("SOUL_SNAP_PHASE")==="read"){if(!archive.busy&&archive.refresh())h.step=20;return;}
       if(!h.check(doc.spawnCanvas(300,300,64,64,{dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null},"Fill proof")&&doc.setGuideOpacity(37),"actual page"))return;
       layout.setExtent("right-inner",240);layout.setPaneExtent(6,600);layout.setPaneMode(6,1);v.centerSelected();
       if(!h.check(doc.commitRegion(Array.from({length:20},(_,i)=>({x:24,y:24+i,w:20})),{kind:"solid",color:"#ff0000",opacity:100}),"actual source pigment"))return;
       h.step++;return;}
    if(h.step===1){if(!slider)return;
       const fill=h.get("soulPane6FillControl"),filters=h.get("soulLayerKindFilters");
       if(!h.check(slider.enabledSlider&&slider.currentValue===100&&fill.mapToItem(filters,0,0).x+fill.width<=-1&&Math.abs(fill.mapToItem(filters,0,fill.height/2).y-filters.height/2)<.1,"real Fill left of same-row filters, default 100"))return;
       if(!h.check(h.click(slider),"actual slider midpoint pointer"))return;h.step++;return;}
    if(h.step===2){h.middleValue=l.fill;
       if(!h.check(l.fill>30&&l.fill<70&&l.opacity===100&&doc.selectedBoard.guideOpacity===37&&doc.undoEdit()&&!Object.prototype.hasOwnProperty.call(doc.selectedLayer(doc.selectedBoard),"fill")&&doc.redoEdit()&&doc.selectedLayer(doc.selectedBoard).fill===h.middleValue&&h.sample(),"separate Fill, one undo/redo, guide and layer opacity unchanged"))return;h.step++;return;}
    if(h.step===3){if(!h.pixels)return;if(!h.check(h.near(h.rgba(30,30)[3],Math.round(h.middleValue*2.55))&&h.rgba(5,5)[3]===0&&h.sample(true),"real unstyled source alpha attenuation"))return;h.step++;return;}
    if(h.step===4){if(!h.pixels)return;if(!h.check(h.rgba(30,30)[0]===255&&h.rgba(30,30)[3]===255,"raw edit sampler ignores Fill"))return;
       if(!h.check(h.setStyle(h.style)&&h.click(slider,1),"actual existing outline and Fill endpoint pointer"))return;h.step++;return;}
    if(h.step===5){if(!h.check(l.fill===0&&l.opacity===100&&h.sample(),"Fill 0, layer Opacity 100"))return;h.step++;return;}
    if(h.step===6){if(!h.pixels)return;if(!h.check(h.rgba(30,30)[3]===0&&h.rgba(21,30)[1]===255&&h.rgba(21,30)[3]===255,"Fill zero hides pigment but real original-alpha outline remains"))return;
       if(!h.check(doc.setLayerOpacity(l.id,0)&&h.sample(),"set actual layer opacity zero"))return;h.step++;return;}
    if(h.step===7){if(!h.pixels)return;if(!h.check(h.rgba(21,30)[3]===0,"Opacity zero hides effect as well"))return;
       const style=doc.copy(h.style);style.colorOverlay.enabled=true;style.outline.enabled=false;
       if(!h.check(doc.setLayerOpacity(l.id,100)&&h.setStyle(style)&&h.sample(),"actual independent Color Overlay at Fill 0"))return;h.step++;return;}
    if(h.step===8){if(!h.pixels)return;
       if(!h.check(h.rgba(30,30)[0]===255&&h.rgba(30,30)[2]===255&&h.rgba(30,30)[3]===255,"Color Overlay remains at Fill zero"))return;
       const style=doc.copy(h.style);style.outline.enabled=false;style.outerGlow.enabled=true;style.dropShadow.enabled=true;
       if(!h.check(h.setStyle(style)&&h.sample(),"actual glow and shadow source masks"))return;h.step++;return;}
    if(h.step===9){if(!h.pixels)return;
       if(!h.check(h.rgba(19,30)[2]>200&&h.rgba(19,30)[3]>0&&h.rgba(47,33)[3]>0,"actual outer glow and shadow remain at Fill zero"))return;
       if(!h.check(h.setStyle(h.style)&&doc.createFolderForSelectedLayer()&&doc.setFolderOpacity(doc.selectedLayer(doc.selectedBoard).folderId,50)&&doc.setLayerOpacity(l.id,50)&&h.sample(),"post-effect layer/group opacity"))return;h.step++;return;}
    if(h.step===10){if(!h.pixels)return;if(!h.check(h.near(h.rgba(21,30)[3],64,3)&&h.rgba(30,30)[3]===0,"layer and folder opacity apply after Fill and effects"))return;
       if(!h.check(doc.toggleLayerMask()&&doc.beginStroke(21,30,"#000000",10,100,"pen")&&doc.commitStroke()&&doc.toggleLayerMask()&&h.sample(),"actual layer mask applied after effects"))return;h.step++;return;}
    if(h.step===11){if(!h.pixels)return;if(!h.check(h.rgba(21,30)[3]===0&&h.near(h.rgba(46,30)[3],64,3)&&exporter.start(doc.selectedBoard,doc.layerList(doc.selectedBoard),64,64,null),"mask clips effect, actual export shared sample"))return;h.step++;return;}
    if(h.step===12){if(!h.exportPixels)return;if(!h.check(h.rgba(21,30,h.exportPixels)[3]===0&&h.near(h.rgba(46,30,h.exportPixels)[3],64,3),"actual alpha export preserves Fill/effects/group/mask"))return;
       layout.setExtent("right-inner",100);h.step++;return;}
    if(h.step===13){if(!slider)return;
       const fill=h.get("soulPane6FillControl"),action=h.get("soulLayerKindFilters");
       if(!h.check(fill&&action&&fill.mapToItem(action,0,0).y+fill.height<=0&&slider.width>=12,"compact reflow reserves actual Fill and leaves buttons reachable"))return;
       const folder=l.folderId;if(!h.check(doc.selectFolder(folder),"folder selection"))return;h.step++;return;}
    if(h.step===14){if(!slider)return;if(!h.check(!slider.enabledSlider&&doc.selectLayer("layer-1"),"unsupported folder Fill disabled"))return;
       if(!h.check(archive.saveSelected(false),"actual Fill project archive"))return;h.step++;return;}
    if(h.step===15){if(archive.busy)return;if(!h.check(doc.selectedBoard.archiveRef,"archive saved"))return;console.info("SOUL_LAYER_FILL_PASS");Qt.quit();}
    if(h.step===20){if(archive.busy)return;if(!h.check(archive.entries.length===1&&archive.open(archive.entries[0].ref),"cold project open"))return;h.step++;return;}
    if(h.step===21){if(archive.busy)return;if(!h.check(l.fill===0&&l.opacity===50&&l.layerStyle.outline.enabled&&l.mask.enabled&&doc.selectedBoard.guideOpacity===37&&h.sample(),"cold exact Fill, opacity, effect and mask"))return;h.step++;return;}
    if(h.step===22){if(!h.pixels)return;if(!h.check(h.rgba(21,30)[3]===0&&h.near(h.rgba(46,30)[3],64,3)&&h.rgba(30,30)[3]===0,"cold actual composite exact"))return;console.info("SOUL_LAYER_FILL_PASS");Qt.quit();}
    }finally{h.guard=false;}
 }}
}
