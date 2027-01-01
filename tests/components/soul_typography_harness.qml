import QtQuick
import QtQuick.Window
import "../../widgets" as W
Window{
    id:root;width:1400;height:900;visible:true;color:"#14101f"
    W.SoulArtboardDraft{id:doc}
    W.SoulLayoutDraft{id:layout}
    W.SoulWorkspace{id:work;anchors.fill:parent;draft:layout;artboardDraft:doc;canvasArchive:null;editorOpen:false;artboardOpen:false;helpOpen:false}
    W.SoulArtworkSampler{id:sampler;onCompleted:(token,rgba,w,h)=>root.editorBytes=rgba;onRefused:(token,reason)=>root.error=reason}
    W.SoulCanvasExportCapture{id:exporter;onTileReady:tile=>root.exportTile=tile;onRefused:reason=>root.error=reason}
    property var editorBytes:null
    property var exportTile:null
    property string error:""
    function walk(i,n){if(i.objectName===n)return i;for(const c of i.children){const v=walk(c,n);if(v)return v;}return null;}
    function state(){const b=doc.selectedBoard;return JSON.stringify({layers:doc.layerList(b),rows:doc.layerRows(b).map(r=>r.id),selected:b.selectedLayerId,notice:doc.notice});}
    function point(x,y){const b=doc.selectedBoard,v=walk(work,"soulWorkspaceViewport"),p=v.screenAt(b.x+x,b.y+y);return v.mapToItem(root.contentItem,p.x,p.y);}
    function prepTypography(){layout.setExtent("right-inner",250);layout.setPaneExtent(6,640);layout.setExtent("left-outer",100);layout.setExtent("left-inner",180);layout.setPaneExtent(2,600);
        const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null};
        if(!doc.spawnCanvas(480,360,320,260,meta,"Typography"))return false;
        walk(work,"soulWorkspaceViewport").centerSelected();layout.colorDraft.sampleRgba(255,0,0,255);return true;}
    function typographyState(){return JSON.stringify(layout.textDraft.fields("text"));}
    function commit(){return walk(work,"soulWorkspaceViewport").commitInlineText();}
    function editor(){editorBytes=null;error="";let b=doc.selectedBoard;return sampler.start(1,b,doc.layerList(b),320,260,true);}
    function exportImage(){exportTile=null;error="";let b=doc.selectedBoard;return exporter.start(b,doc.layerList(b),320,260,null);}
    function visible(id,on){return doc.setLayerVisible(id,on);}
    function focusCanvas(){walk(work,"soulWorkspaceViewport").forceActiveFocus();}
    function snapshot(){return JSON.stringify(doc.exportSnapshot(doc.selectedId));}
    function reopen(v){return doc.openArchived(JSON.parse(v),{});}
}
