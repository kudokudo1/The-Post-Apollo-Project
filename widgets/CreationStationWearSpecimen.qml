import QtQuick
import "../components"
import "CreationStationTextureRecipe.js" as Recipe
import "CreationStationWearPolicy.js" as Wear

Item {
    id:specimen
    objectName:"creationStationWearSpecimen"
    required property var draft
    Component.onDestruction:if(draft)draft.endHistoryGesture?.()
    readonly property var plastic:Colors.forestPlastic("original-crt")
    readonly property var baseRecipe:Recipe.preset(draft.selectedMaterial,Recipe.layer("layer-1","grain",
        Math.round(plastic.grain.density*1000),Math.round(plastic.grain.strength*1000),Math.round(plastic.grain.mottle*1000),0,1000))
    SurfaceFrame {
        id:frame
        anchors.fill:parent
        fillColor:specimen.draft.selectedMaterial==="plastic"?specimen.plastic.base:Colors.dark
        borderColor:Colors.white;borderWidth:1;radius:4;clip:true
        CreationStationTextureRenderer {
            anchors.fill:parent;anchors.margins:1
            roundedRadius:3;recipe:specimen.baseRecipe
            wearMask:specimen.draft.selectedMaterial==="fur"?specimen.draft.wearMask:null
        }
        Canvas {
            id:plasticWear
            objectName:"creationStationWearPlasticOverlay"
            anchors.fill:parent;anchors.margins:1
            visible:specimen.draft.selectedMaterial==="plastic"
            antialiasing:false
            readonly property var mask:specimen.draft.wearMask
            readonly property string response:specimen.draft.recipe.response
            onMaskChanged:requestPaint()
            onResponseChanged:requestPaint()
            onVisibleChanged:if(visible)requestPaint()
            onWidthChanged:requestPaint()
            onHeightChanged:requestPaint()
            onAvailableChanged:if(available)requestPaint()
            function hash(i){const n=Math.sin(i*127.1+311.7)*43758.5453;return n-Math.floor(n);}
            onPaint:{
                const c=getContext("2d");c.reset();c.clearRect(0,0,width,height);
                if(!visible||!mask||mask.strength<=0)return;
                const cw=width/Wear.columns,ch=height/Wear.rows,light=response==="lighten";
                c.beginPath();c.roundedRect(0,0,width,height,3,3);c.clip();
                for(let y=0;y<Wear.rows;y++)for(let x=0;x<Wear.columns;x++){
                    const i=y*Wear.columns+x,a=mask.grid[i]*mask.strength;
                    if(a<=0)continue;
                    // Original block/pixel abrasion: the base PlasticGrain
                    // remains; local exposure alters color and cut highlights.
                    c.fillStyle=light?Qt.rgba(1,1,1,a*.36):Qt.rgba(0,0,0,a*.50);
                    c.fillRect(Math.floor(x*cw),Math.floor(y*ch),Math.ceil(cw),Math.ceil(ch));
                    for(let j=0;j<3;j++){
                        const n=i*19+j*5;
                        if(hash(n)>a)continue;
                        const px=Math.floor((x+.12+hash(n+1)*.57)*cw);
                        const py=Math.floor((y+.14+hash(n+2)*.58)*ch);
                        const step=Math.max(1,Math.floor(Math.min(cw,ch)*.12));
                        c.fillStyle=Qt.rgba(light?1:.05,light?1:.05,light?1:.05,a*.80);
                        const len=2+Math.floor(hash(n+3)*3);
                        for(let k=0;k<len;k++)c.fillRect(px+k*step,py+Math.floor(k*.5)*step,step,step);
                        c.fillStyle=Qt.rgba(light?0:1,light?0:1,light?0:1,a*.36);
                        for(let k=0;k<len;k++)c.fillRect(px+k*step,py+step+Math.floor(k*.5)*step,step,step);
                    }
                }
            }
        }
        MouseArea {
            id:touch
            objectName:"creationStationWearTouch"
            anchors.fill:parent;anchors.margins:1
            acceptedButtons:Qt.LeftButton
            preventStealing:true
            cursorShape:Qt.CrossCursor
            property real lastX:0
            property real lastY:0
            function nx(x){return Math.max(0,Math.min(1,x/Math.max(1,width)));}
            function ny(y){return Math.max(0,Math.min(1,y/Math.max(1,height)));}
            onPressed:mouse=>{
                forceActiveFocus();specimen.draft.beginHistoryGesture?.();lastX=nx(mouse.x);lastY=ny(mouse.y);
                specimen.draft.press(lastX,lastY);
            }
            onReleased:specimen.draft.endHistoryGesture?.()
            onCanceled:specimen.draft.endHistoryGesture?.()
            onPositionChanged:mouse=>{
                if(!pressed)return;
                const x=nx(mouse.x),y=ny(mouse.y);
                if(Math.hypot((x-lastX)*Wear.columns,(y-lastY)*Wear.rows)<.33)return;
                specimen.draft.rub(lastX,lastY,x,y);lastX=x;lastY=y;
            }
        }
    }
}
