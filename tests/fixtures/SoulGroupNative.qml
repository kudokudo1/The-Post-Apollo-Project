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
 PanelWindow{screen:Quickshell.screens[0];anchors{bottom:true;right:true}
    implicitWidth:70;implicitHeight:70;color:"transparent"
    SoulDock{id:dock;menuOpen:window.menuOpen;onToggleRequested:window.toggle()}}
 SoulW{id:window;screen:Quickshell.screens[0]}
 function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const q=find(c,n);if(q)return q;}return null;}
 function get(n){return find(window.contentItem,n);}
 function check(ok,label){if(!ok){console.error("SOUL_GROUP_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i){return i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function capture(i,name,next){busy=true;i.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;busy=false;step=next;});}
 function mark(a,x,y,xx,yy,color){return a.beginStroke(x,y,color,28,100,"pen")&&a.appendStroke(xx,yy)&&a.commitStroke();}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
    if(h.busy)return;if(++h.ticks>200){h.check(false,"timeout "+h.step);return;}
    if(h.step===0){if(dock.buttonItem.alternateArtworkReady&&h.click(dock.buttonItem))h.step++;return;}
    const a=window.artboardDraft,d=window.layoutDraft,archive=window.canvasArchive,view=h.get("soulWorkspaceViewport"),art=h.get("soulSceneArtworkComposite_"+a.selectedId),pane=h.get("soulPane6ModeOne"),list=h.get("soulPane6List");
    if(!view||!art||!pane||!list)return;
    if(h.step===1){if(Quickshell.env("SOUL_GROUP_PHASE")==="read"){if(!archive.busy&&archive.refresh())h.step=20;return;}
        a.resizeSelected(120);a.setGuideOpacity(0);window.requestWindowSize("fullscreen");d.setExtent("right-inner",220);d.setExtent("left-outer",100);d.setPaneExtent(5,150);d.setPaneExtent(6,380);view.centerSelected();
        if(!h.check(a.addLayer()&&h.mark(a,25,60,95,60,"#ff0000")&&a.addLayer()&&h.mark(a,60,25,60,95,"#0000ff")&&a.createFolderForSelectedLayer(),"two real children and folder"))return;h.step++;return;}
    if(h.step===2){const from=h.get("soulLayerEntry_layer-2"),to=h.get("soulFolderEntry_folder-1");if(!from||!to)return;const p=from.mapToItem(list,from.width/2,from.height/2),q=to.mapToItem(list,to.width/2,to.height/2);mouse.mousePress(list,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);mouse.mouseMove(list,p.x,p.y+10,40,Qt.LeftButton);mouse.mouseMove(list,q.x,q.y,40,Qt.LeftButton);if(!h.check(pane.dragLayer?.id==="layer-2"&&pane.dropLayer?.folderId==="folder-1"&&h.get("soulLayerDropPreview").visible,"actual held layer drag and folder preview "+JSON.stringify([p,q,list.height,list.contentY,pane.dragLayer,pane.dropLayer])))return;mouse.mouseRelease(list,q.x,q.y,Qt.LeftButton,Qt.NoModifier,0);h.step++;return;}
    if(h.step===3){if(!h.check(a.layerList(a.selectedBoard).filter(l=>l.id!=="layer-1").every(l=>l.folderId==="folder-1")&&!pane.dragLayer,"actual drop membership"))return;if(!h.check(a.undoStroke()&&a.layerList(a.selectedBoard).find(l=>l.id==="layer-2").folderId===""&&a.redoStroke()&&a.layerList(a.selectedBoard).filter(l=>l.id!=="layer-1").every(l=>l.folderId==="folder-1"),"exact move undo redo"))return;if(!h.check(h.click(h.get("soulFolderActive_folder-1"))&&a.selectedFolder(a.selectedBoard).id==="folder-1","actual folder active control"))return;h.step++;return;}
    if(h.step===4){if(!h.check(a.renameFolder("folder-1","Ink group")&&a.setFolderOpacity("folder-1",50)&&a.selectedFolder(a.selectedBoard).opacity===50&&pane.currentOpacity===50&&a.selectedBoard.guideOpacity===0&&a.layerList(a.selectedBoard).every(l=>l.opacity===100),"folder opacity independent of guide and children"))return;h.step++;return;}
    if(h.step===5){if(!art.sampleReady||!art.blending)return;h.capture(art,"soul-group-half",6);return;}
    if(h.step===6){const nav=h.get("soulNavigatorLayerContent");if(!nav?.sampleReady)return;h.capture(nav,"soul-group-navigator",7);return;}
    if(h.step===7){if(!h.check(h.click(h.get("soulFolderVisibility_folder-1"))&&a.selectedFolder(a.selectedBoard).visible===false&&a.layerList(a.selectedBoard).every(l=>l.visible),"actual folder hide preserves child flags"))return;h.step++;return;}
    if(h.step===8){if(!art.sampleReady)return;h.capture(art,"soul-group-hidden",9);return;}
    if(h.step===9){if(!h.check(h.click(h.get("soulFolderVisibility_folder-1")),"show folder"))return;const row=h.get("soulFolderEntry_folder-1");pointer.mouseClick(row,row.width/2,row.height/2,Qt.RightButton,Qt.NoModifier,0);h.step=90;return;}
    if(h.step===90){const menu=h.get("soulFolderEntry_folder-1").contextMenu;if(!h.check(menu.visible&&h.click(menu.itemAt(1))&&a.selectedFolder(a.selectedBoard).locked,"actual folder context Lock"))return;h.step=91;return;}
    if(h.step===91){if(!h.check(a.selectLayer("layer-2")&&!a.beginStroke(5,5,"#ffffff",4,100,"pen")&&!a.setLayerOpacity("layer-2",25)&&!a.deleteLayer("layer-2",true),"ancestor lock blocks stroke, opacity and deletion"))return;const row=h.get("soulFolderEntry_folder-1");pointer.mouseClick(row,row.width/2,row.height/2,Qt.RightButton,Qt.NoModifier,0);h.step=92;return;}
    if(h.step===92){const menu=h.get("soulFolderEntry_folder-1").contextMenu;if(!h.check(menu.visible&&h.click(menu.itemAt(1))&&!a.folders(a.selectedBoard)[0].locked,"actual folder context Unlock"))return;
        if(!h.check(a.selectLayer("layer-1")&&h.mark(a,25,60,95,60,"#00ff00")&&h.click(h.get("soulFolderActive_folder-1"))&&h.click(h.get("soulPane6Choice_2")),"actual selected folder blend menu"))return;h.step=93;return;}
    if(h.step===93){const combo=h.get("soulPane6Choice_2"),option=h.find(combo.popup.contentItem,"soulBlendOption_multiply");if(!h.check(option&&h.click(option)&&a.selectedFolder(a.selectedBoard).blendMode==="multiply","native group Multiply dropdown"))return;h.step=10;return;}
    if(h.step===10){if(!art.sampleReady)return;h.capture(art,"soul-group-multiply",101);return;}
    if(h.step===101){if(!h.check(h.click(h.get("soulPaneOneSection_4_button_8"))&&view.eyedropperActive,"actual Eyedropper for group composite"))return;const board=h.get("soulWorkspaceSquare"),p=board.mapToItem(view,60,60);pointer.mouseClick(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);h.step=102;return;}
    if(h.step===102){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedHex==="#008000"&&h.click(h.get("soulPaneOneSection_4_button_8")),"actual Eyedropper group composite "+d.colorDraft.selectedHex))return;if(!h.check(archive.saveSelected(false),"save real group"))return;h.step=11;return;}
    if(h.step===11){if(archive.busy)return;if(!h.check(a.selectedBoard.archiveRef,"saved group"))return;h.capture(h.get("soulWidgetFrame"),"soul-group-ui",12);return;}
    if(h.step===12){console.warn("SOUL_GROUP_WRITE_PASS");Qt.quit();}
    if(h.step===20){if(archive.busy)return;if(!h.check(archive.entries.length===1&&archive.open(archive.entries[0].ref),"cold group open"))return;h.step++;return;}
    if(h.step===21){if(archive.busy)return;const f=a.selectedFolder(a.selectedBoard);if(!h.check(f?.name==="Ink group"&&f.opacity===50&&f.blendMode==="multiply"&&f.visible&&!f.locked&&a.layerList(a.selectedBoard).filter(l=>l.id!=="layer-1").every(l=>l.folderId==="folder-1"&&l.opacity===100&&l.visible),"exact durable group"))return;view.centerSelected();h.step++;return;}
    if(h.step===22){if(!art.sampleReady||!art.blending)return;h.capture(art,"soul-group-reopened",23);return;}
    if(h.step===23){console.warn("SOUL_GROUP_READ_PASS");Qt.quit();}
 }}
}
