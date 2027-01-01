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
    property bool waiting:false
    property string before:""
    property string maskBefore:""
    property point zoomAnchor:Qt.point(0,0)
    property point zoomPixel:Qt.point(0,0)
    property real zoomBefore:0
    property var layerBefore:null
    TestEvent{id:p}
    PanelWindow{screen:Quickshell.screens[0];anchors{bottom:true;right:true}
        implicitWidth:70;implicitHeight:70;color:"transparent"
        SoulDock{id:dock;menuOpen:window.menuOpen;onToggleRequested:window.toggle()}}
    SoulW{id:window;screen:Quickshell.screens[0]}
    function find(i,name){if(!i)return null;if(i.objectName===name)return i;for(const c of i.children||[]){const p=find(c,name);if(p)return p;}return null;}
    function get(name){return find(window.contentItem,name);}
    function check(ok,label){if(!ok){console.error("SOUL_LASSO_ZOOM_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(item){return item&&p.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    function world(view,board,x,y){return view.screenAt(board.x+x,board.y+y);}
    function near(a,b,t=.75){return Math.hypot(a.x-b.x,a.y-b.y)<=t;}
    function capture(view,doc,name,next){
        const b=doc.selectedBoard,red=world(view,b,34,34),green=world(view,b,75,60),corner=world(view,b,11,11);
        console.warn("SOUL_LASSO_ZOOM_PIXELS",name,JSON.stringify({red:[red.x,red.y],green:[green.x,green.y],corner:[corner.x,corner.y],zoom:view.zoom,angle:view.viewRotation}));
        h.waiting=true;view.grabToImage(img=>{const dir=Quickshell.env("PA_MANIFEST_OUT");if(dir&&!h.check(img.saveToFile(dir+"/"+name+".png"),"capture "+name))return;h.waiting=false;h.step=next;});
    }
    function wheel(view,dir){
        h.zoomPixel=Qt.point(view.width*.50,view.height*.50);h.zoomAnchor=view.logicalAt(h.zoomPixel.x,h.zoomPixel.y);h.zoomBefore=view.zoom;
        p.mouseWheel(view,h.zoomPixel.x,h.zoomPixel.y,Qt.NoButton,Qt.NoModifier,0,dir*120,0);
        h.check((dir>0?view.zoom>h.zoomBefore:view.zoom<h.zoomBefore)&&h.near(view.logicalAt(h.zoomPixel.x,h.zoomPixel.y),h.zoomAnchor),"actual native pointer anchor "+view.viewRotation);
    }
    Timer{interval:170;repeat:true;running:true;onTriggered:{
        if(h.waiting)return;if(++h.ticks>180){h.check(false,"timeout "+h.step);return;}
        if(h.step===0){if(dock.buttonItem.alternateArtworkReady&&h.click(dock.buttonItem))h.step++;return;}
        const a=window.artboardDraft,d=window.layoutDraft,v=h.get("soulWorkspaceViewport"),root=h.get("soulSceneArtworkComposite_"+a.selectedId);
        if(!v)return;
        if(h.step===1){
            a.setDocumentExtent("width",8000);a.setDocumentExtent("height",8000);
            const rec={kind:"image",sha256:"9c34d5e3dd8d9bc47c7bc83a6ba6f76c3c35dcee958b0811f4f5551e92c9166d",width:120,height:120};
            if(!h.check(a.importImage(rec,Qt.resolvedUrl("tests/fixtures/soul-lasso-zoom-marker.png").toString(),3800,3800,"Zoom Marker")&&a.addLayer(),"synthetic actual image owner and separate vector layer"))return;
            if(!h.check(a.beginStroke(65,60,"#00ff00",16,100,"pen")&&a.appendStroke(85,60)&&a.commitStroke(),"actual green vector mark"))return;
            a.setGuideOpacity(0);v.zoomCenter(2.5);v.centerSelected();h.step++;return;
        }
        if(h.step===2){if(!root||!root.sampleReady)return;if(!h.check(h.click(h.get("soulPaneOneSection_3_button_1"))&&v.lassoActive,"actual Lasso tool selected"))return;h.step++;return;}
        if(h.step===3){
            const b=a.selectedBoard,pts=[[11,11],[100,11],[100,100],[11,100],[11,11]].map(q=>world(v,b,q[0],q[1]));
            p.mousePress(v,pts[0].x,pts[0].y,Qt.LeftButton,Qt.NoModifier,10);
            for(let i=1;i<pts.length;i++)p.mouseMove(v,pts[i].x,pts[i].y,20,Qt.LeftButton,Qt.NoModifier);
            p.mouseRelease(v,pts[4].x,pts[4].y,Qt.LeftButton,Qt.NoModifier,20);h.step++;return;
        }
        if(h.step===4){
            if(!h.check(a.activeRegion?.runs?.length>0,"actual lasso mask committed"))return;
            h.before=JSON.stringify(a.boards);h.maskBefore=JSON.stringify(a.activeRegion);h.layerBefore=root;
            h.capture(v,a,"lasso-normal-before",5);return;
        }
        if(h.step===5){h.wheel(v,1);h.capture(v,a,"lasso-normal-in-immediate",6);return;}
        if(h.step===6){
            if(!h.check(v.zoom>h.zoomBefore&&h.near(v.logicalAt(h.zoomPixel.x,h.zoomPixel.y),h.zoomAnchor)&&JSON.stringify(a.boards)===h.before&&JSON.stringify(a.activeRegion)===h.maskBefore&&root===h.layerBefore,"normal pointer anchor, retained source and unchanged mask/artwork"))return;
            h.capture(v,a,"lasso-normal-in-settled",7);return;
        }
        if(h.step===7){h.wheel(v,-1);h.capture(v,a,"lasso-normal-out",8);return;}
        if(h.step===8){
            if(!h.check(a.setLayerBlend(a.selectedLayer(a.selectedBoard).id,"multiply"),"actual compositor path"))return;
            h.before=JSON.stringify(a.boards);h.step++;return;
        }
        if(h.step===9){if(!root?.sampleReady||!root.blending)return;h.capture(v,a,"lasso-blend-before",10);return;}
        if(h.step===10){h.wheel(v,1);h.capture(v,a,"lasso-blend-in-immediate",11);return;}
        if(h.step===11){if(!root?.sampleReady)return;h.capture(v,a,"lasso-blend-in-settled",12);return;}
        if(h.step===12){h.wheel(v,-1);h.capture(v,a,"lasso-blend-out-immediate",13);return;}
        if(h.step===13){
            if(!root?.sampleReady)return;
            if(!h.check(v.rotateView()&&v.viewRotation===30,"nonzero rotation with persistent mask"))return;h.step++;return;
        }
        if(h.step===14){if(!root?.sampleReady)return;h.capture(v,a,"lasso-rotated-before",15);return;}
        if(h.step===15){h.wheel(v,1);h.capture(v,a,"lasso-rotated-in-immediate",16);return;}
        if(h.step===16){if(!root?.sampleReady)return;h.capture(v,a,"lasso-rotated-in-settled",17);return;}
        if(h.step===17){
            h.wheel(v,-1);h.capture(v,a,"lasso-rotated-out-immediate",18);return;
        }
        if(h.step===18){
            if(!root?.sampleReady)return;
            if(!h.check(JSON.stringify(a.boards)===h.before&&JSON.stringify(a.activeRegion)===h.maskBefore,"rotation and camera zoom do not alter image/vector/mask"))return;
            d.setExtent("left-outer",140);h.step++;return;
        }
        if(h.step===19){
            if(!root?.sampleReady)return;
            if(!h.check(JSON.stringify(a.boards)===h.before&&JSON.stringify(a.activeRegion)===h.maskBefore,"resize retains artwork and logical mask"))return;
            h.capture(v,a,"lasso-rotated-resize",20);return;
        }
        if(h.step===20){
            console.info("SOUL_LASSO_ZOOM_NATIVE_PASS actual_lasso=1 normal=1 blended=1 rotated=1 resize=1");Qt.quit();
        }
    }}
}
