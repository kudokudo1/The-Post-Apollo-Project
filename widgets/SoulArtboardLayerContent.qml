import "SoulCoverageLayerPolicy.js" as Coverage
import "SoulAdjustmentPolicy.js" as Adjustment
import "SoulLayerStylePolicy.js" as Style
import "SoulLayerOutlinePolicy.js" as Outline
import QtQuick
import "SoulFolderPolicy.js" as Folders
import "SoulTextPolicy.js" as TextPolicy
import "SoulStampBrushPolicy.js" as Stamp
import "SoulPixelBrushPolicy.js" as Pixel
import "SoulBrushDabPolicy.js" as Brush
// Paint actual ordered document layers. This is reused by the artboard and
// miniature; the owner supplies exact content and admitted local asset sources.
Item{
    id:root
    objectName:objectPrefix+"LayerContent"
    required property var board
    required property var layers
    // Full artwork uses a single ICC proof of the native separated
    // composite, never composited per-layer display RGB. Isolated or
    // synthetic coverage layers retain their own source.
    readonly property var renderLayers:!isolatedLayer&&board?.printComposite&&layers.length===board.layers?.length&&layers.every((l,i)=>l.id===board.layers[i].id)?[{id:"print-composite",visible:true,opacity:100,content:[board.printComposite]}]:layers
    required property real zoom
    property real offsetX:0
    property real offsetY:0
    property int sourceLimit:8192
    property string objectPrefix:"soulArtboard"
    property var pendingStroke:null
    property var queuedStrokes:[]
    property var pendingGradient:null
    // Only the visible editor supplies this ephemeral transform preview.
    property var fileObjectPreview:null
    clip:true
    property bool isolatedLayer:false
    // Raw sampling for edits/clipboard intentionally excludes presentation.
    // A thumbnail is isolated but may explicitly display the layer style.
    property bool renderLayerStyles:!isolatedLayer
    property bool renderLayerFill:!isolatedLayer
    // A document commit replaces layer records, not layer identity. Repeating
    // the entire object array destroyed every texture (including unchanged
    // image decoders) on a stroke release. Keep delegates keyed by board/layer
    // and reconcile only actual structure; never retain another board's pixels.
    property string layerScope:""
    property var anonymousBoard:null
    property bool rawCoverage:false
    property int boardScopeRevision:0
    property bool layerModelReady:false
    property int layerStructureRevision:0
    ListModel{id:layerIds}
    function syncLayerIds(){
        if(!layerModelReady)return;
        const scope=board?.id??"";
        let changed=false;
        if(scope!==layerScope||!scope&&board!==anonymousBoard){layerIds.clear();layerScope=scope;anonymousBoard=scope?null:board;boardScopeRevision++;changed=true;}
        const ids=renderLayers.map(l=>l.id);
        for(let i=layerIds.count-1;i>=0;i--)if(!ids.includes(layerIds.get(i).layerId)){layerIds.remove(i);changed=true;}
        for(let i=0;i<ids.length;i++){
            let j=i;while(j<layerIds.count&&layerIds.get(j).layerId!==ids[i])j++;
            if(j===layerIds.count){layerIds.insert(i,{layerId:ids[i]});changed=true;}
            else if(j!==i){layerIds.move(j,i,1);changed=true;}
        }
        if(changed)layerStructureRevision++;
    }
    Component.onCompleted:{layerModelReady=true;syncLayerIds();}
    onRenderLayersChanged:syncLayerIds()
    onBoardChanged:syncLayerIds()
    readonly property var compositionBoard:isolatedLayer?null:board
    readonly property bool blending:renderLayers.some(l=>(isolatedLayer?l.visible:Folders.visible(compositionBoard,l))&&l.opacity>0&&(!isolatedLayer&&Adjustment.isLayer(l)||(l.blendMode??"normal")!=="normal"||!isolatedLayer&&!!l.folderId||!isolatedLayer&&!!l.clipBaseId||!isolatedLayer&&!!l.mask?.enabled&&(l.mask.version===2||l.mask.content.length>0||pendingStroke?.maskTarget&&pendingStroke.layerId===l.id)))
    readonly property var folderMaskIds:isolatedLayer?[]:(compositionBoard?.layerFolders??[]).filter(f=>f.mask?.enabled&&(f.mask.version===2||f.mask.content.length||pendingStroke?.maskTarget&&pendingStroke.layerId===f.id)&&Folders.folderPath(compositionBoard,f.id)?.every(v=>v.visible!==false&&v.opacity!==0)).map(f=>f.id)
    Repeater{
        id:folderMaskRepeater;model:root.folderMaskIds
        onItemAdded:root.layerStructureRevision++
        onItemRemoved:root.layerStructureRevision++
        SoulArtworkPaintCanvas{
            required property string modelData
            readonly property var folder:(root.compositionBoard?.layerFolders??[]).find(f=>f.id===modelData)
            objectName:root.objectPrefix+"FolderMaskPaint_"+modelData
            x:-width-2;width:root.width;height:root.height
            maskMode:true;maskBasis:folder?.mask;marks:folder?.mask?.content??[]
            preview:root.pendingStroke?.maskTarget&&root.pendingStroke.boardId===root.board?.id&&root.pendingStroke.layerId===modelData?root.pendingStroke.mark:null
            scale:root.zoom;panX:root.offsetX;panY:root.offsetY
        }
    }
    readonly property bool rawReady:{
        const revision=layerStructureRevision;
        if(!layerModelReady||layerRepeater.count!==renderLayers.length||folderMaskRepeater.count!==folderMaskIds.length)return false;
        for(let i=0;i<folderMaskRepeater.count;i++){const item=folderMaskRepeater.itemAt(i);if(!item||item.modelData!==folderMaskIds[i]||!item.paintReady)return false;}
        for(let i=0;i<layerRepeater.count;i++){const item=layerRepeater.itemAt(i);if(!item||item.layerId!==renderLayers[i].id||!item.renderReady)return false;}return true;
    }
    readonly property string styleFailure:{
        const revision=layerStructureRevision;
        for(let i=0;i<layerRepeater.count;i++){const error=layerRepeater.itemAt(i)?.styleFailure;if(error)return error;}
        return "";
    }
    Text{anchors.centerIn:parent;z:3;visible:root.styleFailure!=="";text:root.styleFailure;color:"#f2be4e";font.pixelSize:10}
    readonly property bool sampleReady:styleFailure===""&&(blending?blendLoader.item?.ready===true:rawReady)
    readonly property var blendSources:{const revision=layerStructureRevision;const list=[];for(let i=0;i<layerRepeater.count;i++){const item=layerRepeater.itemAt(i) ,l=renderLayers[i];if(item&&item.layerId===l?.id&&l.visible&&l.opacity>0&&(!isolatedLayer&&Adjustment.isLayer(l)||l.content.length>0||pendingStroke?.layerId===l.id||pendingGradient?.layerId===l.id))list.push({item:item,maskItem:!isolatedLayer?item.maskSource:null,layer:isolatedLayer?Object.assign({},l,{folderId:""}):l});}const masks={};for(let i=0;i<folderMaskRepeater.count;i++){const item=folderMaskRepeater.itemAt(i);if(item&&item.modelData===folderMaskIds[i])masks[item.modelData]=item;}return Folders.build(compositionBoard,list,masks)??[];}
    readonly property string blendSignature:blending?JSON.stringify([width,height,zoom,offsetX,offsetY,board?.assetSources,compositionBoard?.layerFolders,renderLayers.map(l=>[l.id,l.visible,l.opacity,l.fill??100,l.blendMode??"normal",l.folderId,l.clipBaseId,l.mask,l.layerStyle,l.adjustment,l.storageType,l.coverageTint,l.halftoneRecipe,l.content]),pendingStroke,pendingGradient,fileObjectPreview]):""
    Loader{id:blendLoader;anchors.fill:parent;active:root.blending;z:2;sourceComponent:SoulLayerBlendCompositor{sources:root.blendSources;sourcesReady:root.rawReady;signature:root.blendSignature;objectPrefix:root.objectPrefix;sourceZoom:root.zoom;sourceOffsetX:root.offsetX;sourceOffsetY:root.offsetY;sourceScope:root.boardScopeRevision}}
    Repeater{
        id:layerRepeater
        model:layerIds
        onItemAdded:root.layerStructureRevision++
        onItemRemoved:root.layerStructureRevision++
        Item{
            id:layerHost
            required property string layerId
            required property int index
            readonly property var modelData:root.renderLayers.find(l=>l.id===layerId)??{id:layerId,visible:false,opacity:0,content:[]}
            z:index
            objectName:root.objectPrefix+"Layer_"+modelData.id
            x:root.blending?-width-2:0;y:0;width:parent.width;height:parent.height
            visible:(root.isolatedLayer?modelData.visible:Folders.visible(root.compositionBoard,modelData))&&(!root.blending||modelData.opacity>0)
            opacity:root.blending?1:modelData.opacity/100
            // Keep decoded image mounts across ordinary vector/raster
            // edits. Only changed image record lists replace image delegates.
            property var imageMarks:[]
            property string imageSignature:""
            function syncImages(){
                let marks=[];for(const mark of modelData.content){if(mark.kind==="rgba-tiled")marks=marks.concat(mark.tiles);else if(mark.kind==="image")marks=marks.concat(mark.cmyk?.version===3?mark.cmyk.tileProofs:[mark.object?{kind:mark.kind,sha256:mark.sha256,width:mark.width,height:mark.height}:mark]);}
                const signature=JSON.stringify(marks);
                if(signature!==imageSignature){imageSignature=signature;imageMarks=marks;}
            }
            Component.onCompleted:syncImages()
            onModelDataChanged:syncImages()
            readonly property var fileGeometry:modelData.storageType==="file-object"?(root.fileObjectPreview?.layerId===layerId&&root.fileObjectPreview.sha256===modelData.content[0]?.sha256?root.fileObjectPreview.geometry:modelData.content[0]?.object):null
            readonly property bool rasterPixels:Coverage.active(modelData.storageType)||modelData.storageType==="raster"||modelData.content.length>0&&modelData.content.every(m=>["raster-patch","raster-cut","raster-keep"].includes(m.kind))
            // The actual Raster backing store is sampled in canonical integer
            // board pixels, not repainted as a zoom-dependent vector at release.
            readonly property var rasterView:{
                if(!rasterPixels||!Number.isFinite(root.zoom)||root.zoom<=0)return null;
                const bw=root.board?.width??root.board?.size??0,bh=root.board?.height??root.board?.size??0;
                const x=Math.max(0,Math.floor(root.offsetX/root.zoom)),y=Math.max(0,Math.floor(root.offsetY/root.zoom));
                const right=Math.min(bw,Math.ceil((root.offsetX+width)/root.zoom)),bottom=Math.min(bh,Math.ceil((root.offsetY+height)/root.zoom));
                const w=right-x,h=bottom-y;
                return w>0&&h>0&&w<=8192&&h<=8192&&w*h<=4194304?{x:x,y:y,w:w,h:h}:null;
            }
            readonly property bool imagesReady:{if(images.count!==imageMarks.length)return false;for(let i=0;i<images.count;i++){const item=images.itemAt(i);if(!item||item.status!==Image.Ready)return false;}return true;}
            readonly property alias maskSource:maskPaint.item
            readonly property string styleFailure:strokePaint.active&&strokePaint.geometryRefused?"LAYER STYLE RENDER LIMIT":strokePaint.item?.styleFailure??""
            readonly property bool renderReady:!visible||opacity===0||imagesReady&&!imageSettled.running&&(!strokePaint.active||strokePaint.item?.paintReady===true)&&(!maskPaint.active||maskPaint.item?.paintReady===true)
            // Qt can announce asynchronous Image.Ready before the Canvas
            // drawImage image source is usable in the next scene-graph turn.
            // One component-owned settle repaint, only on a real decode.
            Timer{id:imageSettled;interval:16;onTriggered:strokePaint.item?.invalidatePaint()}
            onImagesReadyChanged:{strokePaint.item?.invalidatePaint();if(imagesReady&&imageMarks.length)imageSettled.restart();}
            Repeater{
                id:images
                model:layerHost.imageMarks
                Image{
                    required property var modelData
                    objectName:root.objectPrefix+"Image_"+modelData.sha256
                    source:layerHost.visible&&layerHost.opacity>0?(root.board?.assetSources?.[modelData.sha256]??""):""
                    asynchronous:true;cache:false;smooth:true
                    x:(modelData.x??0)*root.zoom-root.offsetX;y:(modelData.y??0)*root.zoom-root.offsetY
                    width:modelData.width*root.zoom;height:modelData.height*root.zoom
                    // Full source at 1:1; bounded mip-like source size below that.
                    readonly property real decodeScale:Math.min(1,root.sourceLimit/Math.max(modelData.sourceWidth??modelData.width,modelData.sourceHeight??modelData.height),Math.pow(2,Math.ceil(Math.log2(Math.max(root.zoom,root.zoom*(layerHost.modelData.storageType==="file-object"&&layerHost.modelData.content[0]?.object?Math.max(layerHost.modelData.content[0].object.width/modelData.width,layerHost.modelData.content[0].object.height/modelData.height):1),1/128)))))
                    sourceSize.width:Math.max(1,Math.ceil((modelData.sourceWidth??modelData.width)*decodeScale));sourceSize.height:Math.max(1,Math.ceil((modelData.sourceHeight??modelData.height)*decodeScale))
                    fillMode:Image.Stretch;visible:false
                    onStatusChanged:{strokePaint.item?.invalidatePaint();if(status===Image.Ready)imageSettled.restart();}
                    onSourceChanged:strokePaint.item?.invalidatePaint()
                }
            }
            Loader{
                id:maskPaint;x:-width-2;y:0;width:layerHost.width;height:layerHost.height
                readonly property var pending:root.pendingStroke?.maskTarget&&root.pendingStroke.boardId===root.board?.id&&root.pendingStroke.layerId===layerHost.modelData.id?root.pendingStroke.mark:null
                active:!root.isolatedLayer&&layerHost.visible&&layerHost.opacity>0&&!!layerHost.modelData.mask?.enabled&&(layerHost.modelData.mask.version===2||layerHost.modelData.mask.content.length>0||pending!==null)
                sourceComponent:SoulArtworkPaintCanvas{
                    objectName:root.objectPrefix+"MaskPaint_"+layerHost.modelData.id;anchors.fill:parent
                    maskMode:true;maskBasis:layerHost.modelData.mask;marks:layerHost.modelData.mask?.content??[];preview:maskPaint.pending
                    scale:root.zoom;panX:root.offsetX;panY:root.offsetY
                }
            }
            Item{
                anchors.fill:parent;clip:true
            Loader{
                id:strokePaint
                // Scene scale is separate from Canvas paint scale; the native
                // source is exact 1:1 and the same texture is used while held
                // and after the atomic raster tile commit.
                readonly property real paintScale:layerHost.rasterView?1:root.zoom
                readonly property var resolvedStyle:root.renderLayerStyles?layerHost.modelData.layerStyle??null:null
                readonly property int requestedMargin:Style.spatialPadding(resolvedStyle,paintScale)
                readonly property real baseWidth:layerHost.rasterView?.w??layerHost.width
                readonly property real baseHeight:layerHost.rasterView?.h??layerHost.height
                readonly property bool geometryRefused:requestedMargin>0&&(Math.ceil(baseWidth+2*requestedMargin)*Math.ceil(baseHeight+2*requestedMargin)>Outline.MAX_PIXELS||paintScale>16)
                readonly property int margin:geometryRefused?0:requestedMargin
                readonly property real baseX:layerHost.rasterView?layerHost.rasterView.x*root.zoom-root.offsetX:0
                readonly property real baseY:layerHost.rasterView?layerHost.rasterView.y*root.zoom-root.offsetY:0
                x:baseX-margin*(layerHost.rasterView?root.zoom:1)
                y:baseY-margin*(layerHost.rasterView?root.zoom:1)
                width:baseWidth+2*margin;height:baseHeight+2*margin
                scale:layerHost.rasterView?root.zoom:1;transformOrigin:Item.TopLeft
                readonly property var marks:layerHost.modelData.content.filter(mark=>mark.kind==="fill-layer"||mark.kind==="stroke"||mark.kind==="region-fill"||mark.kind==="text"||mark.kind==="raster-patch"||mark.kind==="raster-cut"||mark.kind==="raster-keep")
                readonly property var pending:!root.pendingStroke?.printTarget&&!root.pendingStroke?.maskTarget&&root.pendingStroke?.boardId===root.board?.id&&root.pendingStroke?.layerId===layerHost.modelData.id?root.pendingStroke.mark:null
                readonly property var queued:root.queuedStrokes.filter(q=>q.boardId===root.board?.id&&q.layerId===layerHost.modelData.id).map(q=>q.mark)
                readonly property var gradient:root.pendingGradient?.boardId===root.board?.id&&root.pendingGradient?.layerId===layerHost.modelData.id&&Math.hypot(root.pendingGradient.end[0]-root.pendingGradient.start[0],root.pendingGradient.end[1]-root.pendingGradient.start[1])>=1?{kind:"region-fill",protectAlpha:root.pendingGradient.protectAlpha===true,runs:root.pendingGradient.runs,paint:{kind:"gradient",colorA:root.pendingGradient.colorA,colorB:root.pendingGradient.colorB,opacity:root.pendingGradient.opacity,start:root.pendingGradient.start,end:root.pendingGradient.end}}:null
                active:layerHost.visible&&layerHost.opacity>0&&(images.count>0||marks.length>0||pending!==null||queued.length>0||gradient!==null)
                sourceComponent:SoulArtworkPaintCanvas{
                    objectName:root.objectPrefix+"StrokePaint_"+layerHost.modelData.id;anchors.fill:parent
                    marks:strokePaint.marks;preview:strokePaint.pending;queuedPreview:strokePaint.queued;gradientPreview:strokePaint.gradient
                    coverageType:Coverage.active(layerHost.modelData.storageType)?layerHost.modelData.storageType:"";coverageTint:layerHost.modelData.coverageTint??"#000000";halftoneRecipe:layerHost.modelData.halftoneRecipe??null;rawCoverage:root.rawCoverage
                    layerStyle:strokePaint.geometryRefused?null:strokePaint.resolvedStyle
                    layerFill:root.renderLayerFill?(layerHost.modelData.fill??100):100
                    styleBoardWidth:root.board?.width??root.board?.size??0;styleBoardHeight:root.board?.height??root.board?.size??0
                    scale:strokePaint.paintScale;panX:(layerHost.rasterView?.x??root.offsetX)-strokePaint.margin;panY:(layerHost.rasterView?.y??root.offsetY)-strokePaint.margin;smooth:layerHost.modelData.storageType==="halftone"||!layerHost.rasterView;imagesReady:layerHost.imagesReady;imageRepeater:images;fileObjectGeometry:layerHost.fileGeometry
                }
            }
            }
        }
    }
}
