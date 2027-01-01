import QtQuick
import "../components"
import "SoulAdjustmentPolicy.js" as Adjustment

// Shared non-destructive editor for both contextual correction entry points.
// Local draft only; owner receives a complete validated recipe on Apply.
Column {
    id: root
    required property string inputPrefix
    property bool editable:true
    property string mode:"basic"
    property var raw:({})
    property var modes:Adjustment.kinds()
    property string channelDescription:"RGB master"
    readonly property var value:recipe()
    readonly property bool valid:Adjustment.valid(value)
    spacing:3
    function descriptors(k){
        if(k==="levels")return [
            {key:"inputBlack",caption:"Input black",low:0,high:255},
            {key:"inputWhite",caption:"Input white",low:0,high:255},
            {key:"gamma",caption:"Gamma ×100",low:10,high:300},
            {key:"outputBlack",caption:"Output black",low:0,high:255},
            {key:"outputWhite",caption:"Output white",low:0,high:255}];
        if(k==="curves")return [0,64,128,192,255].map((x,i)=>({key:"point"+i,caption:"Input "+x+" →",low:0,high:255}));
        if(k==="black-white")return ["red","green","blue"].map(k=>({key:k,caption:k[0].toUpperCase()+k.slice(1)+" weight",low:0,high:200}));
        return [{key:"brightness",caption:"Brightness %",low:-100,high:100},{key:"contrast",caption:"Contrast %",low:-100,high:100},{key:"hue",caption:"Hue °",low:-180,high:180},{key:"saturation",caption:"Saturation %",low:-100,high:100}];
    }
    function load(recipe){
        const v=Adjustment.valid(recipe)?recipe:Adjustment.defaults();
        const k=Adjustment.kind(v),values={};
        for(const d of descriptors(k))values[d.key]=String(k==="curves"?v.points[Number(d.key.slice(5))]:v[d.key]);
        raw=values;mode=k;
    }
    function setRaw(key,value){raw=Object.assign({},raw,{[key]:value});}
    function recipe(){
        const k=mode,v=Adjustment.defaultsFor(k);
        for(const d of descriptors(k)){
            const str=raw[d.key];if(typeof str!=="string"||! /^-?\d+$/.test(str))return null;
            const n=Number(str);if(!Number.isInteger(n)||n<d.low||n>d.high)return null;
            if(k==="curves")v.points[Number(d.key.slice(5))]=n;else v[d.key]=n;
        }
        return v;
    }
    Component.onCompleted:load(Adjustment.defaultsFor(modes[0]))
    GohuText{width:parent.width;height:15;text:"CORRECTION TYPE";color:Colors.yellow;font.pixelSize:10}
    SoulCanvasCombo{
        objectName:root.inputPrefix+"Kind"
        width:root.width;height:24;model:root.modes.map(k=>({"basic":"Brightness / Hue","levels":"Levels","curves":"Curves","black-white":"Black & White"})[k])
        currentIndex:root.modes.indexOf(root.mode);enabled:root.editable
        onActivated:i=>{if(root.modes[i]!==root.mode)root.load(Adjustment.defaultsFor(root.modes[i]));}
    }
    GohuText{visible:root.mode==="levels";width:root.width;height:14;text:root.channelDescription+" · gamma 100 = neutral";color:Colors.white;font.pixelSize:9;elide:Text.ElideRight}
    GohuText{visible:root.mode==="curves";width:root.width;height:14;text:root.channelDescription+" · five linear points";color:Colors.white;font.pixelSize:9;elide:Text.ElideRight}
    Rectangle{
        visible:root.mode==="curves";width:root.width;height:80;color:Colors.dark;border.width:1;border.color:Colors.rose
        Canvas{
            id:graph;anchors.fill:parent;anchors.margins:4
            onWidthChanged:requestPaint();onHeightChanged:requestPaint()
            Connections{target:root;function onRawChanged(){graph.requestPaint();}function onModeChanged(){graph.requestPaint();}}
            onPaint:{
                const c=getContext("2d");c.clearRect(0,0,width,height);
                c.strokeStyle="#555267";c.lineWidth=1;c.beginPath();c.moveTo(0,height);c.lineTo(width,0);c.stroke();
                const v=root.value;if(!v||v.kind!=="curves")return;
                const xs=[0,64,128,192,255];c.strokeStyle=Colors.cyan;c.lineWidth=1.5;c.beginPath();
                for(let i=0;i<5;i++){const x=xs[i]*width/255,y=height-v.points[i]*height/255;if(i===0)c.moveTo(x,y);else c.lineTo(x,y);}c.stroke();
                c.fillStyle=Colors.white;for(let i=0;i<5;i++){c.beginPath();c.arc(xs[i]*width/255,height-v.points[i]*height/255,2,0,Math.PI*2);c.fill();}
            }
        }
    }
    GohuText{visible:root.mode==="black-white";width:root.width;height:14;text:"Weighted RGB → grayscale · alpha retained";color:Colors.white;font.pixelSize:9;elide:Text.ElideRight}
    Repeater {
        model:root.descriptors(root.mode)
        delegate:Row{
            required property var modelData
            width:root.width;height:24;spacing:3
            GohuText{width:Math.max(0,parent.width-73);height:parent.height;text:modelData.caption;color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter;elide:Text.ElideRight}
            Rectangle{width:70;height:24;color:Colors.dark;border.width:1;border.color:input.activeFocus?Colors.yellow:Colors.rose
                ApolloTextInput{
                    id:input;objectName:root.inputPrefix+modelData.key[0].toUpperCase()+modelData.key.slice(1)
                    anchors.fill:parent;anchors.margins:3;color:Colors.white;font.pixelSize:11;selectByMouse:true;verticalAlignment:Text.AlignVCenter;enabled:root.editable;maximumLength:4
                    Accessible.name:modelData.caption
                    validator:IntValidator{bottom:modelData.low;top:modelData.high}
                    Binding{target:input;property:"text";value:root.raw[modelData.key]??"";when:!input.activeFocus;restoreMode:Binding.RestoreNone}
                    onTextEdited:root.setRaw(modelData.key,text)
                }
            }
        }
    }
    GohuText{visible:!root.valid;width:root.width;height:15;text:"CHECK CORRECTION VALUES";color:Colors.yellow;font.pixelSize:9}
}
