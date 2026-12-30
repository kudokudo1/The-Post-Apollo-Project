import QtQuick
import Quickshell
import Quickshell.Wayland
import "widgets"
ShellRoot{
    id:h
    SoulW{id:w;screen:Quickshell.screens[0];menuOpen:true}
    property int step:0
    property int ticks:0
    property bool waiting:false
    function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const child of item.children||[]){const v=find(child,name);if(v)return v;}return null;}
    function get(name){return find(w.contentItem,name);}
    function require(v,msg){if(!v){console.error("SOUL_P6_POPUP_FAIL",msg);Qt.callLater(()=>Qt.exit(1));}return v;}
    function ready(item,name,next,fx=.5,fy=.5,action="click"){
        if(!item||!item.visible||item.width<=0||item.height<=0){require(false,"missing visible target "+name);return;}
        const p=item.mapToItem(w.contentItem,item.width*fx,item.height*fy);
        const x=w.positionLeft+p.x,y=w.outputHeight-w.positionBottom-w.implicitHeight+p.y;
        console.info("SOUL_P6_POINTER",JSON.stringify({step:next,x:x,y:y,name:name,w:item.width,h:item.height,action:action}));step=next;ticks=0;
    }
    function popupCheck(c,name){
        const q=c.popup.contentItem.mapToItem(w.contentItem,0,0);
        console.info("SOUL_P6_POPUP_RECT",JSON.stringify({name:name,x:w.positionLeft+q.x,y:w.outputHeight-w.positionBottom-w.implicitHeight+q.y,width:c.popup.contentItem.width,height:c.popup.contentItem.height}));
        return require(String(c.popup.background.color)==="#16051f","canonical dark popup "+name);
    }
    Timer{interval:220;repeat:true;running:true;onTriggered:{
        if(h.waiting)return;
        if(++h.ticks>50){h.require(false,"timeout stage "+h.step);return;}
        const a=w.artboardDraft,d=w.layoutDraft,v=h.get("soulWorkspaceViewport"),tag=h.get("soulPane6Choice_1"),blend=h.get("soulPane6Choice_2");
        if(!v||h.step<18&&(!tag||!blend))return;
        if(h.step===0){
            if(!w.visible)return;
            d.setExtent("right-inner",106);d.setPaneExtent(6,260);
            const red=Array.from({length:42},(_,i)=>({x:40,y:40+i,w:42}));
            if(!h.require(a.commitRegion(red,{kind:"solid",color:"#ff0000",opacity:100})&&a.addLayer()&&a.commitRegion(red,{kind:"solid",color:"#00ff00",opacity:100}),"prepare real red and green layers"))return;
            v.centerSelected();h.step=1;h.ticks=0;return;
        }
        if(h.step===1){if(h.ticks<4)return;h.ready(tag,"compact tag",2);return;}
        if(h.step===2){if(h.ticks<3)return;if(!h.require(tag.popup.visible,"compact tag popup did not open")||!h.popupCheck(tag,"tag"))return;h.step=3;h.ticks=0;return;}
        if(h.step===3){const opt=h.find(tag.popup.contentItem,"soulLayerTagOption_red");if(!opt)return;h.ready(opt,"red tag",4);return;}
        if(h.step===4){if(h.ticks<3)return;if(!h.require(a.selectedLayer(a.selectedBoard).tagId==="red","physical tag selection"))return;h.step=5;h.ticks=0;return;}
        if(h.step===5){h.ready(blend,"compact blend",6);return;}
        if(h.step===6){if(h.ticks<3)return;if(!h.require(blend.popup.visible,"compact blend popup inaccessible")||!h.popupCheck(blend,"blend"))return;h.step=7;h.ticks=0;return;}
        if(h.step===7){const opt=h.find(blend.popup.contentItem,"soulBlendOption_multiply");if(!opt)return;h.ready(opt,"multiply",8);return;}
        if(h.step===8){if(h.ticks<5)return;if(!h.require(a.selectedLayer(a.selectedBoard).blendMode==="multiply","physical Multiply not selected"))return;const b=a.selectedBoard,p=v.screenAt(b.x+60,b.y+60),q=v.mapToItem(w.contentItem,p.x,p.y);console.info("SOUL_P6_SAMPLE",JSON.stringify({x:w.positionLeft+q.x,y:w.outputHeight-w.positionBottom-w.implicitHeight+q.y}));h.step=9;h.ticks=0;return;}
        if(h.step===9){if(h.ticks<5)return;d.setExtent("right-inner",220);d.setPaneExtent(6,420);h.step=10;h.ticks=0;return;}
        if(h.step===10){if(h.ticks<4)return;h.ready(blend,"tall blend",11);return;}
        if(h.step===11){if(h.ticks<3)return;if(!h.require(blend.popup.visible,"tall blend popup inaccessible"))return;h.step=12;h.ticks=0;return;}
        if(h.step===12){const rail=h.find(blend.popup.contentItem,"soulPane6Choice_2Scrollbar");if(!rail)return;h.ready(rail,"scroll to normal",13,.5,.025);return;}
        if(h.step===13){if(h.ticks<3)return;const opt=h.find(blend.popup.contentItem,"soulBlendOption_normal"),list=h.find(blend.popup.contentItem,"soulPane6Choice_2Options");if(!opt||!list)return;const q=opt.mapToItem(list,0,opt.height/2);if(!h.require(q.y>=0&&q.y<=list.height,"normal row fully revealed by scrollbar: "+q.y))return;h.ready(opt,"normal",14);return;}
        if(h.step===14){if(h.ticks<3)return;if(!h.require(a.selectedLayer(a.selectedBoard).blendMode==="normal","physical Normal not selected"))return;
            if(!h.require(a.createFolderForSelectedLayer()&&a.selectFolder("folder-1")&&a.selectedFolder(a.selectedBoard),"actual selected folder"))return;h.step=15;h.ticks=0;return;}
        if(h.step===15){if(h.ticks<3)return;h.ready(blend,"folder blend arrow",16,.9,.5);return;}
        if(h.step===16){if(h.ticks<3)return;if(!h.require(blend.popup.visible,"folder blend popup inaccessible"))return;const opt=h.find(blend.popup.contentItem,"soulBlendOption_multiply");if(!opt)return;h.ready(opt,"folder multiply",17);return;}
        if(h.step===17){if(h.ticks<3)return;if(!h.require(a.selectedFolder(a.selectedBoard).blendMode==="multiply","actual folder Multiply"))return;
            h.step=171;h.ticks=0;return;}
        if(h.step===171){h.ready(h.get("soulPane6Choice_5"),"lower independent P6 choice",172);return;}
        if(h.step===172){if(h.ticks<3)return;const c=h.get("soulPane6Choice_5");if(!h.require(c.popup.visible,"lower shared popup opens"))return;const opt=h.find(c.popup.contentItem,"soulPane6Choice_5Option_3");if(!opt)return;h.ready(opt,"lower choice 3",173);return;}
        if(h.step===173){if(h.ticks<3)return;if(!h.require(d.pane6Choices[4]===3&&a.selectedFolder(a.selectedBoard).blendMode==="multiply","independent lower choice remains scoped"))return;w.artboardOpen=true;h.step=18;h.ticks=0;return;}
        if(h.step===18){const manager=h.get("soulArtboardControls");if(!manager)return;manager.newDialogOpen=true;h.step=19;h.ticks=0;return;}
        if(h.step===36){if(h.ticks<3)return;if(!h.require(a.selectedBoard.metadata.paperColor==="#4676a7"&&a.selectedBoard.metadata.colorExpression==="CMYK","created exact paper and expression metadata"))return;console.info("SOUL_P6_POPUP_PHYSICAL_PASS");Qt.quit();}
        if(h.step>=19){
            const n=h.get("soulCanvasNewDialog"),c=h.get("soulNewColorExpression"),form=h.get("soulNewCanvasViewport");if(!n||!c||!form)return;
            if(h.step===19){const p=c.mapToItem(form.contentItem,0,0);form.contentY=Math.max(0,Math.min(form.contentHeight-form.height,p.y-40));h.step=20;h.ticks=0;return;}
            if(h.step===20){if(h.ticks<3)return;h.ready(c,"expression star",21,.15);return;}
            if(h.step===21){if(h.ticks<3)return;if(!h.require(c.popup.visible,"star opens expression"))return;h.ready(c,"same star closes",22,.15);return;}
            if(h.step===22){if(h.ticks<3)return;if(!h.require(!c.popup.visible,"repeated star closes"))return;h.ready(c,"expression label",23,.56);return;}
            if(h.step===23){if(h.ticks<3)return;if(!h.require(c.popup.visible,"label opens expression"))return;h.ready(c,"same label closes",24,.56);return;}
            if(h.step===24){if(h.ticks<3)return;if(!h.require(!c.popup.visible,"repeated label closes"))return;h.ready(c,"expression arrow",25,.94);return;}
            if(h.step===25){if(h.ticks<3)return;if(!h.require(c.popup.visible,"arrow opens expression"))return;const opt=h.find(c.popup.contentItem,"soulNewColorExpressionOption_1");if(!opt)return;h.ready(opt,"CMYK",26);return;}
            if(h.step===26){if(h.ticks<3)return;if(!h.require(n.colorExpression==="CMYK"&&!n.paperEnabled,"expression selection and default paper off"))return;
                const chip=h.get("soulNewPaperColorChip"),p=chip.mapToItem(form.contentItem,0,0);form.contentY=Math.max(0,Math.min(form.contentHeight-form.height,p.y-40));h.step=27;h.ticks=0;return;}
            if(h.step===27){if(h.ticks<3)return;h.ready(h.get("soulNewPaperColorChip"),"paper chip OFF",28);return;}
            if(h.step===28){if(h.ticks<3)return;if(!h.require(n.paperPopup.visible&&!n.paperEnabled,"paper chip opens while off"))return;h.ready(h.find(n.paperPopup.contentItem,"soulNewPaperPreset_4676a7"),"blue paper preset",29);return;}
            if(h.step===29){if(h.ticks<3)return;h.ready(h.find(n.paperPopup.contentItem,"soulNewPaperApply"),"save paper color while off",30);return;}
            if(h.step===30){if(h.ticks<3)return;if(!h.require(n.paperColor==="#4676a7"&&!n.paperEnabled&&h.get("soulNewCanvasPreviewGuide").visible&&!h.get("soulNewCanvasPreviewPaper").visible,"paper color changes but stays off and retains guide"))return;h.ready(h.get("soulNewPaperSwatch"),"paper hex OFF",31);return;}
            if(h.step===31){if(h.ticks<3)return;if(!h.require(n.paperPopup.visible&&!n.paperEnabled,"hex button opens while off"))return;h.ready(h.find(n.paperPopup.contentItem,"soulNewPaperApply"),"retain exact color",32);return;}
            if(h.step===32){if(h.ticks<3)return;h.ready(h.get("soulNewPaperEnabled"),"paper checkbox label edge",33,.90);return;}
            if(h.step===33){if(h.ticks<3)return;if(!h.require(n.paperEnabled&&n.paperColor==="#4676a7"&&h.get("soulNewCanvasPreviewPaper").visible&&!h.get("soulNewCanvasPreviewGuide").visible,"label edge turns paper on and preview follows"))return;h.ready(h.get("soulNewPaperEnabled"),"paper checkbox indicator edge",34,.07);return;}
            if(h.step===34){if(h.ticks<3)return;if(!h.require(!n.paperEnabled&&n.paperColor==="#4676a7","indicator edge turns paper off"))return;h.ready(h.get("soulNewPaperEnabled"),"paper checkbox center",35,.50);return;}
            if(h.step===35){if(h.ticks<3)return;if(!h.require(n.paperEnabled,"center turns paper on"))return;h.ready(h.get("soulNewOkay"),"create actual colored canvas",36);return;}

        }
    }}
}
