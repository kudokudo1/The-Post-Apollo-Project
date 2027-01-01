import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "modules"
import "widgets"
ShellRoot{
 id:h
 property int step:0
 property int ticks:0
 property bool busy:false
 TestEvent{id:pointer}
 TestCase{id:mouse;when:false}
 SoulArtboardDraft{id:document}
 SoulLayoutDraft{id:layout}
 SoulCanvasArchiveReader{id:archiveOwner;doc:document}
 Window{
    id:window
    readonly property alias artboardDraft:document
    readonly property alias layoutDraft:layout
    readonly property alias canvasArchive:archiveOwner
    visible:true;width:1400;height:900;color:"#14101f"
    SoulWorkspace{id:work;objectName:"soulWidgetFrame";anchors.fill:parent;draft:layout;artboardDraft:document;canvasArchive:archiveOwner;editorOpen:false;artboardOpen:false;helpOpen:false}
 }
 function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const q=find(c,n);if(q)return q;}return null;}
 function get(n){return find(window.contentItem,n);}
 function check(ok,label){if(!ok){console.error("SOUL_TEXT_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i){return i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function point(view,b,x,y){const p=b.mapToItem(view,x,y);return pointer.mouseClick(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);}
 function reveal(item){const v=get("soulToolGroupViewport"),p=item.mapToItem(v,0,0);if(p.y+item.height>v.height)v.contentY=Math.min(v.contentHeight-v.height,v.contentY+p.y+item.height-v.height);else if(p.y<0)v.contentY=Math.max(0,v.contentY+p.y);}
 function capture(i,name,next){busy=true;i.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;busy=false;step=next;});}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
    if(h.busy)return;if(++h.ticks>180){h.check(false,"timeout "+h.step);return;}
    if(h.step===0){window.requestActivate();const viewport=h.get("soulWorkspaceViewport");if(!viewport)return;viewport.forceActiveFocus();if(!window.active)return;h.step++;return;}
    const a=window.artboardDraft,d=window.layoutDraft,t=d.textDraft,archive=window.canvasArchive,view=h.get("soulWorkspaceViewport"),board=h.get("soulWorkspaceSquare"),art=h.get("soulSceneArtworkComposite_"+a.selectedId);
    if(!view||!board||!art)return;
    if(h.step===1){if(Quickshell.env("SOUL_TEXT_PHASE")==="read"){if(!archive.busy&&archive.refresh())h.step=20;return;}
        a.resizeSelected(320);a.setGuideOpacity(0);d.setExtent("left-outer",100);d.setExtent("left-inner",180);d.setPaneExtent(2,500);view.centerSelected();d.colorDraft.selectSlot("secondary");d.colorDraft.editHsv(1/3,1,1);d.colorDraft.selectSlot("primary");d.colorDraft.editHsv(0,1,1);h.step++;return;}
    if(h.step===2){if(!h.check(h.click(h.get("soulPaneOneSection_4_button_3"))&&view.textTool==="text","actual Text tool"))return;h.step++;return;}
    if(h.step===3){if(!h.check(h.point(view,board,20,20),"real canvas text point"))return;h.step++;return;}
    if(h.step===4){const editor=h.get("soulInlineTextInput");if(!editor)return;if(!h.check(editor.activeFocus&&a.selectedBoard.layers.length===1,"inline editor focus, no empty layer"))return;if(!h.check(pointer.keyClick(Qt.Key_H,Qt.NoModifier,0)&&pointer.keyClick(Qt.Key_I,Qt.NoModifier,0),"native inline text"))return;h.step=40;return;}
    if(h.step===40){if(!h.check(t.fields("text").text==="hi"&&a.selectedBoard.layers.length===1,"draft only before commit"))return;if(!h.check(pointer.keyClick(Qt.Key_Return,Qt.ControlModifier,0),"Ctrl+Enter commit"))return;h.step=5;return;}
    if(h.step===5){const l=a.selectedLayer(a.selectedBoard),m=l.content[0];if(!h.check(a.selectedBoard.layers.length===2&&l.id!=="layer-1"&&a.layerType(l)==="Text"&&m?.id==="text-1"&&m.text==="hi"&&m.ink.hex==="#ff0000"&&m.fill===null,"actual dedicated editable text layer"))return;if(!h.check(view.rotateView()&&view.viewRotation===30,"rotate view without changing text"))return;h.step=50;return;}
    if(h.step===50){h.point(view,board,24,24);h.step=6;return;}
    if(h.step===6){const editor=h.get("soulInlineTextInput");if(!h.check(t.context("text")?.id==="text-1"&&editor?.text==="hi"&&editor.activeFocus,"hit reopens exact inline text object"))return;d.colorDraft.editHsv(2/3,1,1);pointer.keyClick(Qt.Key_End,Qt.NoModifier,0);pointer.keyClick(Qt.Key_X,Qt.NoModifier,0);h.step++;return;}
    if(h.step===7){if(!h.check(t.fields("text").text==="hix","native inline edit"))return;h.step++;return;}
    if(h.step===8){if(!h.check(pointer.keyClick(Qt.Key_Return,Qt.ControlModifier,0),"actual inline Update"))return;h.step++;return;}
    if(h.step===9){const l=a.selectedLayer(a.selectedBoard);if(!h.check(l.content.length===1&&l.content[0].text==="hix"&&l.content[0].ink.hex==="#ff0000"&&a.undoStroke()&&a.selectedLayer(a.selectedBoard).content[0].text==="hi"&&a.redoStroke()&&a.selectedLayer(a.selectedBoard).content[0].text==="hix","exact update, original ink, Undo/Redo"))return;a.selectLayer("layer-1");if(h.click(h.get("soulPaneOneSection_4_button_4")))h.step++;return;}
    if(h.step===10){const editor=h.get("soulTextContentEditor");if(!h.check(view.textTool==="bubble"&&editor.text===""&&h.click(editor),"independent Bubble draft "+JSON.stringify([view.textTool,editor?.text,t.fields("bubble").text,editor?.activeFocus])))return;pointer.keyClick(Qt.Key_Y,Qt.NoModifier,0);pointer.keyClick(Qt.Key_O,Qt.NoModifier,0);h.step++;return;}
    if(h.step===11){if(!h.check(t.fields("bubble").text==="yo","actual Bubble text "+t.fields("bubble").text))return;h.point(view,board,140,140);h.step++;return;}
    if(h.step===12){const l=a.selectedLayer(a.selectedBoard);if(!h.check(l.content.length===1&&l.content[0].id==="text-2"&&l.content[0].tool==="bubble"&&l.content[0].text==="yo"&&l.content[0].ink.hex==="#0000ff"&&l.content[0].fill.hex==="#00ff00"&&a.layerType(l)==="Text","actual bubble record, two-color ink and layer type"))return;console.warn("SOUL_TEXT_RECORDS",JSON.stringify(a.selectedBoard.layers.flatMap(v=>v.content).sort((x,y)=>x.id.localeCompare(y.id))));for(let i=0;i<11;i++)view.rotateView();if(!h.check(view.viewRotation===0,"view reset without editing artwork"))return;h.step=120;return;}
    if(h.step===120){if(!art.sampleReady)return;h.capture(art,"soul-text-artwork",13);return;}
    if(h.step===13){if(!h.check(archive.saveSelected(false),"explicit save"))return;h.step++;return;}
    if(h.step===14){if(archive.busy)return;if(!h.check(a.selectedBoard.archiveRef,"saved editable text"))return;h.capture(h.get("soulWidgetFrame"),"soul-text-tool-ui",15);return;}
    if(h.step===15){console.warn("SOUL_TEXT_WRITE_PASS");Qt.quit();}
    if(h.step===20){if(archive.busy)return;if(!h.check(archive.entries.length===1&&archive.open(archive.entries[0].ref),"cold open"))return;h.step++;return;}
    if(h.step===21){if(archive.busy)return;const marks=a.selectedBoard.layers.flatMap(v=>v.content).sort((x,y)=>x.id.localeCompare(y.id));if(!h.check(a.selectedBoard.layers.length===2&&marks.length===2&&marks[0].id==="text-1"&&marks[0].text==="hix"&&marks[1].id==="text-2"&&marks[1].text==="yo"&&a.selectedBoard.nextTextId===3,"exact editable cold records/counter"))return;console.warn("SOUL_TEXT_RECORDS",JSON.stringify(a.selectedBoard.layers.flatMap(v=>v.content).sort((x,y)=>x.id.localeCompare(y.id))));view.centerSelected();h.step++;return;}
    if(h.step===22){if(!art.sampleReady)return;h.capture(art,"soul-text-reopened",23);return;}
    if(h.step===23){console.warn("SOUL_TEXT_READ_PASS");Qt.quit();}
 }}
}
