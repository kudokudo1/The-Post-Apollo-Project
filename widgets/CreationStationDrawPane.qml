import QtQuick
import "../components"
import "CreationStationDrawRecipe.js" as Draw

Item {
    id:root
    objectName:"creationStationDrawPane"
    required property var draft
    property var raw:[]
    property bool capturing:false
    property bool correction:true
    property int amount:50
    property bool closed:false
    property int strokeWidth:32
    property string ink:"#55CFCA"
    property bool exceeded:false
    property string capturedForm:""
    property string notice:"DRAW ONE STROKE // COMMIT OR CANCEL"
    readonly property var result:exceeded?null:Draw.materialize(raw,correction,amount,closed,ink,strokeWidth)
    function point(p){
        return {x:Math.max(-300,Math.min(300,(p.x-pad.width/2)/stage.scale)),
                y:Math.max(-190,Math.min(190,(p.y-pad.height/2)/stage.scale))};
    }
    function sample(p){
        if(exceeded)return;
        const q=point(p);
        if(raw.length&&Draw.distance(raw[raw.length-1],q)<.6)return;
        if(raw.length>=Draw.maxSamples){exceeded=true;notice="SAMPLE LIMIT // CANCEL AND DRAW SHORTER";return;}
        raw=raw.concat([q]);
    }
    function start(p){
        if(!enabled||raw.length)return false;
        capturedForm=JSON.stringify(draft.rawFormDocument?.assembly);capturing=true;exceeded=false;sample(p);return true;
    }
    function finish(){if(capturing){capturing=false;notice="REVIEW CORRECTION // COMMIT OR CANCEL";}}
    function cancel(){
        capturing=false;raw=[];exceeded=false;capturedForm="";notice="DRAW ONE STROKE // COMMIT OR CANCEL";
    }
    function commit(){
        if(capturedForm!==JSON.stringify(draft.rawFormDocument?.assembly)){notice="FORM CHANGED // CANCEL SKETCH";return false;}
        if(capturing||!result||!draft.commitDraw(result)){notice="DRAW REFUSED // LIMIT OR INVALID OUTLINE";return false;}
        cancel();notice="COMMITTED // EDIT IN SHAPE OR SAVE FORM";return true;
    }
    Column {
        anchors.fill:parent;spacing:6
        Row {
            width:parent.width;height:26;spacing:5
            ModeButton {objectName:"creationStationDrawCorrect";width:Math.max(80,parent.width*.23);height:26;labelText:"CORRECT "+(root.correction?"ON":"OFF");selected:root.correction;onTriggered:root.correction=!root.correction}
            ModeButton {objectName:"creationStationDrawOpen";width:Math.max(65,parent.width*.17);height:26;labelText:"STROKE";selected:!root.closed;onTriggered:root.closed=false}
            ModeButton {objectName:"creationStationDrawOutline";width:Math.max(65,parent.width*.17);height:26;labelText:"OUTLINE";selected:root.closed;onTriggered:root.closed=true}
            ModeButton {objectName:"creationStationDrawCancel";width:Math.max(64,parent.width*.17);height:26;labelText:"CANCEL";enabled:root.raw.length>0;onTriggered:root.cancel()}
            ModeButton {objectName:"creationStationDrawCommit";width:Math.max(64,parent.width*.19);height:26;labelText:"COMMIT";enabled:!!root.result&&!root.capturing;onTriggered:root.commit()}
        }
        Row {
            width:parent.width;height:30;spacing:8
            GohuText {width:112;height:parent.height;verticalAlignment:Text.AlignVCenter;font.pixelSize:10;text:"CORRECTION "+root.amount+"%";color:Colors.white}
            SelectorSlider {objectName:"creationStationDrawAmount";width:Math.max(90,parent.width-120);height:parent.height
                selectorProfile:"step";horizontalLayout:true;minimumValue:0;maximumValue:100;valueStep:1;currentValue:root.amount;enabledSlider:root.correction;onValueRequested:value=>root.amount=Math.round(value)}
        }
        Rectangle {
            id:pad
            objectName:"creationStationDrawPad"
            width:parent.width;height:Math.max(60,parent.height-86)
            color:Colors.black;border.color:Colors.white;border.width:1;clip:true
            Item {
                id:stage
                readonly property real scale:Math.max(.001,Math.min((pad.width-8)/640,(pad.height-8)/420))
                width:640*scale;height:420*scale;anchors.centerIn:parent
                Rectangle {anchors.fill:parent;color:"transparent";border.color:Colors.dark;border.width:1}
                Repeater {
                    model:root.draft.shapes
                    delegate:Loader {
                        required property var modelData
                        active:!!modelData.vectorContour
                        x:stage.width/2+(modelData.centerX-modelData.logicalWidth/2)*stage.scale
                        y:stage.height/2+(modelData.centerY-modelData.logicalHeight/2)*stage.scale
                        width:modelData.logicalWidth*stage.scale;height:modelData.logicalHeight*stage.scale
                        opacity:.45
                        sourceComponent:CreationStationVectorContour {recipe:modelData.vectorContour}
                    }
                }
                Canvas {
                    id:rawPaint
                    anchors.fill:parent
                    onPaint:{
                        const c=getContext("2d");c.clearRect(0,0,width,height);
                        const a=root.raw;if(a.length<2)return;
                        c.strokeStyle=root.correction?"#808080":root.ink;c.lineWidth=1.5;c.beginPath();
                        c.moveTo(width/2+a[0].x*stage.scale,height/2+a[0].y*stage.scale);
                        for(let i=1;i<a.length;i++)c.lineTo(width/2+a[i].x*stage.scale,height/2+a[i].y*stage.scale);
                        c.stroke();
                    }
                    Connections {target:root;function onRawChanged(){rawPaint.requestPaint()} function onCorrectionChanged(){rawPaint.requestPaint()}}
                }
                Loader {
                    active:!!root.result&& !root.capturing
                    x:stage.width/2+((root.result?.centerX??0)-(root.result?.logicalWidth??0)/2)*stage.scale
                    y:stage.height/2+((root.result?.centerY??0)-(root.result?.logicalHeight??0)/2)*stage.scale
                    width:(root.result?.logicalWidth??0)*stage.scale;height:(root.result?.logicalHeight??0)*stage.scale
                    sourceComponent:CreationStationVectorContour {recipe:root.result?.vectorContour??null}
                }
            }
            PointHandler {
                id:pen
                acceptedDevices:PointerDevice.Mouse|PointerDevice.Stylus|PointerDevice.Airbrush
                acceptedButtons:Qt.LeftButton
                onActiveChanged:if(active)root.start(point.position);else root.finish()
                onPointChanged:if(active&&root.capturing)root.sample(point.position)
            }
        }
        GohuText {width:parent.width;height:18;font.pixelSize:10;elide:Text.ElideRight;color:Colors.white;text:root.notice+(root.raw.length?" // "+root.raw.length+" SAMPLES"+(!root.result&&!root.capturing?" // CLOSE OUTLINE OR REDUCE COMPLEXITY":""):" // OTHER PARTS IN SHAPE")}
    }
}
