import QtQuick
import "../../components"
import "../../services/input/TabletCalibrationPolicy.js" as Policy

// Full target-output logical surface. No device or output mutation.
// A normal-orientation output is the first admitted calibration case.
Item {
    id:root
    objectName:"tabletCalibrationSurface"
    required property var baselineMatrix
    required property string targetOutput
    property string expectedDeviceId:""
    property bool stable:true
    property var samples:[]
    property var result:null
    property string notice:"TOUCH THE FIRST TARGET WITH THE PEN"
    readonly property var points:Policy.targets()
    readonly property bool complete:!!result
    signal acceptRequested(var matrix)
    signal cancelRequested()
    function idFor(device){
        if(!device||device.type!==PointerDevice.Stylus&&device.type!==PointerDevice.Airbrush)return "";
        const id=Number(device.systemId);
        return Number.isSafeInteger(id)&&id>0?String(id):"";
    }
    function capture(device,x,y){
        const id=idFor(device);
        if(!stable||complete||!id||width<=0||height<=0)return false;
        // First actual pen contact identifies this local Qt device for the
        // session. Subsequent points must come from that same device.
        if(!expectedDeviceId)expectedDeviceId=id;
        if(id!==expectedDeviceId){notice="DIFFERENT PEN // POINT REFUSED";return false;}
        const p={x:x/width,y:y/height};
        if(!Policy.validPoint(p)||samples.length>=4)return false;
        const target=points[samples.length];
        if(Math.hypot(p.x-target.x,p.y-target.y)>.25){notice="CONTACT TOO FAR FROM TARGET // RETRY";return false;}
        samples=samples.concat([p]);
        if(samples.length===4){
            const solved=Policy.affine(samples,points);
            result=solved?Policy.compose(solved.matrix,baselineMatrix):null;
            notice=result?"CALIBRATION DRAFT READY // NOT APPLIED":"INVALID CALIBRATION // RESTART";
        }else notice="TOUCH NEXT TARGET";
        return true;
    }
    function reset(){samples=[];result=null;notice="TOUCH THE FIRST TARGET WITH THE PEN";}
    function invalidate(){stable=false;samples=[];result=null;notice="OUTPUT OR DEVICE CHANGED // CANCEL";}
    onWidthChanged:if(samples.length)invalidate()
    onHeightChanged:if(samples.length)invalidate()
    Rectangle{anchors.fill:parent;color:Colors.dark}
    Repeater{
        model:root.points
        delegate:Item{
            required property int index;required property var modelData
            x:modelData.x*root.width-width/2;y:modelData.y*root.height-height/2;width:50;height:50
            Rectangle{anchors.centerIn:parent;width:34;height:34;radius:17;color:"transparent";border.width:2;border.color:index===root.samples.length?Colors.orange:index<root.samples.length?Colors.omnitrix:Colors.cyan}
            Rectangle{anchors.centerIn:parent;width:42;height:1;color:Colors.white}
            Rectangle{anchors.centerIn:parent;width:1;height:42;color:Colors.white}
            GohuText{anchors.horizontalCenter:parent.horizontalCenter;anchors.top:parent.bottom;text:String(index+1);color:Colors.white;font.pixelSize:16}
        }
    }
    TapHandler{
        acceptedDevices:PointerDevice.Stylus|PointerDevice.Airbrush
        acceptedButtons:Qt.LeftButton;gesturePolicy:TapHandler.WithinBounds
        onTapped:(point,button)=>root.capture(point.device,point.position.x,point.position.y)
    }
    Column{
        anchors.centerIn:parent;width:Math.min(root.width-20,400);spacing:10
        GohuText{width:parent.width;text:"TABLET CALIBRATION // "+root.targetOutput;color:Colors.yellow;font.pixelSize:18;horizontalAlignment:Text.AlignHCenter;wrapMode:Text.Wrap}
        GohuText{objectName:"tabletCalibrationNotice";width:parent.width;text:root.notice;color:Colors.cyan;font.pixelSize:14;horizontalAlignment:Text.AlignHCenter;wrapMode:Text.Wrap}
        Row{anchors.horizontalCenter:parent.horizontalCenter;spacing:6
            ModeButton{resetArtwork:true;objectName:"tabletCalibrationRestart";width:100;height:34;labelText:"RESTART";textOnly:true;enabled:root.stable;onTriggered:root.reset()}
            ModeButton{objectName:"tabletCalibrationReview";width:100;height:34;labelText:"REVIEW";textOnly:true;enabled:root.stable&&root.complete;onTriggered:root.acceptRequested(root.result)}
            CancelButton{objectName:"tabletCalibrationCancel";width:100;height:34;label:"CANCEL";onTriggered:root.cancelRequested()}
        }
    }
    focus:true
    Keys.onEscapePressed:root.cancelRequested()
}
