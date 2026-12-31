import QtQuick
import "../components"

// Contextual brush recipes from the actual drawing owner. No independent
// preset store, no ink/size/opacity edits, and no document writes here.
Column {
    id: root
    required property var draft
    required property var doc
    required property string toolKey
    readonly property var activeLayer: doc?.selectedLayer(doc.selectedBoard)??null
    readonly property string tool: ({"pixel":"pixel","1:0":"pen","1:1":"pencil","1:2":"brush","1:3":"eraser","1:4":"spray","1:5":"stamp"})[toolKey]??""
    readonly property var choices: {
        if(tool==="brush")return draft.brushHardnessLabels.map((label,i)=>({id:"hardness_"+i,label:label,hardness:i,soft:true})).concat([{id:"hard_edge",label:"Hard Edge",soft:false}]);
        if(tool==="stamp")return draft.stampShapes.map(v=>({id:v,label:v[0].toUpperCase()+v.slice(1),shape:v}));
        if(tool==="spray")return [{id:"smooth",label:"Smooth Spray",aa:true},{id:"pixel",label:"Pixel Spray",aa:false}];
        if(["pen","pencil","eraser","pixel"].includes(tool))return [{id:"hard",label:tool==="pixel"?"Square Pixel":"Hard Edge",soft:false},{id:"soft",label:tool==="pixel"?"Soft Pixel":"Soft Edge",soft:true}];
        return [];
    }
    function available(choice) {
        if(!choice || doc?.pendingStroke || doc?.deferredStroke || doc?.transformActive)return false;
        if(choice.soft!==undefined)return draft.softEdgeAvailable(toolKey,activeLayer);
        if(choice.aa!==undefined)return draft.antiAliasAvailable(toolKey,activeLayer);
        return choice.shape!==undefined;
    }
    function selected(choice) {
        if(choice.shape!==undefined)return draft.stampShape===choice.shape;
        if(choice.aa!==undefined)return draft.antiAliasFor(toolKey)===choice.aa;
        if(draft.softEdgeFor(toolKey)!==choice.soft)return false;
        return choice.hardness===undefined || draft.brushHardness===choice.hardness;
    }
    function choose(choice) {
        if(!available(choice))return false;
        if(choice.shape!==undefined){draft.stampShape=choice.shape;return true;}
        if(choice.aa!==undefined)return draft.setAntiAlias(toolKey,choice.aa,layer);
        if(!draft.setSoftEdge(toolKey,choice.soft,layer))return false;
        return choice.hardness===undefined || draft.setBrushHardness(choice.hardness);
    }
    // These small reference swatches use the actual artwork renderer, with
    // fixed illustrative diameter/opacity, not the artwork or user's ink.
    function sample(choice,w,h,color) {
        if(w<8||h<8)return [];
        const pixel=tool==="pixel",stamp=tool==="stamp",eraser=tool==="eraser";
        const width=pixel?3:Math.max(1,Math.floor(Math.min(h-4,stamp?12:tool==="spray"?20:12)));
        let points=[];
        if(stamp)points=[[Math.round(w/2),Math.round(h/2)]];
        else for(let i=0;i<=12;i++){
            const x=width/2+2+(Math.max(0,w-width-4))*i/12,y=h/2+Math.sin(i*Math.PI/6)*Math.min(2,(h-width)/2);
            points.push(pixel?[Math.round(x),Math.round(y)]:[x,y]);
        }
        const m={kind:"stroke",tool:tool,color:String(color),width:width,opacity:100,points:points};
        if(choice.soft!==undefined)m.softEdge=choice.soft;
        if(tool==="brush")m.brush={hardness:choice.hardness??4,density:100};
        if(choice.aa!==undefined)m.antialias=choice.aa;
        if(stamp)m.stamp={shape:choice.shape,spacing:100,density:1,scatter:0,rotation:0,jitter:0,followPath:false,seed:21404,inkAlpha:255};
        if(eraser)return [{kind:"stroke",tool:"pen",color:String(color),width:h,opacity:100,points:[[0,h/2],[w,h/2]]},m];
        return [m];
    }
    spacing:2
    Repeater {
        model:root.choices
        delegate:ModeButton {
            id:button
            required property var modelData
            objectName:"soulBrushChoice_"+root.toolKey.replace(":","_")+"_"+modelData.id
            width:root.width;height:28
            selected:root.selected(modelData);interactive:root.available(modelData);opacity:interactive?1:.42
            bordered:true;customArtwork:true
            labelText:modelData.label
            Accessible.name:modelData.label
            onTriggered:root.choose(modelData)
            activeFocusOnTab:interactive
            Keys.onReturnPressed:if(interactive)root.choose(modelData)
            Keys.onSpacePressed:if(interactive)root.choose(modelData)
            // The canonical ModeButton continues to own all idle/hover/
            // selected/pressed colors; the miniature ink follows its role.
            customPrimaryGlowSource:swatch
            customLabelGlowSource:caption
            SoulArtworkPaintCanvas {
                id:swatch
                anchors.left:parent.left;anchors.leftMargin:4
                anchors.top:parent.top;anchors.bottom:parent.bottom;anchors.margins:3
                width:Math.max(0,Math.floor(parent.width*.46)-5)
                marks:root.sample(button.modelData,width,height,button.primaryColor)
            }
            GohuText {
                id:caption
                anchors.left:swatch.right;anchors.leftMargin:3
                anchors.right:parent.right;anchors.rightMargin:3
                anchors.verticalCenter:parent.verticalCenter
                color:button.primaryColor;text:button.modelData.label
                font.pixelSize:9;elide:Text.ElideRight
                documentSelectionRole:"action"
            }
        }
    }
}
