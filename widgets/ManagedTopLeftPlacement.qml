import QtQuick
import "WidgetPositionPolicy.js" as Position

// Mounted widget-local state only. The existing geometry store remains the
// sole writer; the consumer binds actual PanelWindow margins explicitly.
QtObject {
    id:placement
    required property string widgetId
    property var geometryStore:null
    property var outputScreen:null
    property bool open:false
    property bool movable:true
    // A temporary interaction hold can suppress new moves without dropping
    // an already committed pose (e.g. a physically seated Shelf carrier).
    property bool retainPlacement:movable
    property var usableArea:null
    property var footprint:null
    property point defaultOrigin:Qt.point(0,0)
    property bool useDockAnchor:false
    property var launcherOutput:null
    property rect launcherFace:Qt.rect(0,0,0,0)
    property var capturedLauncher:null
    readonly property bool sameLauncherOutput:!!outputScreen&&!!launcherOutput&&!!outputScreen.name&&outputScreen.name===launcherOutput.name
    readonly property var currentLauncher:sameLauncherOutput&&Position.validRect(launcherFace)?{output:outputScreen.name,face:{x:launcherFace.x,y:launcherFace.y,width:launcherFace.width,height:launcherFace.height}}:null
    readonly property var defaultLauncher:open?capturedLauncher:currentLauncher
    readonly property var dockDefault:useDockAnchor&&defaultLauncher&&outputScreen&&defaultLauncher.output===outputScreen.name
        ?Position.topDockOrigin(usableArea,footprint,defaultLauncher.face,true):null
    // Preserve each owner's established vertical safe-line/gutter and its
    // full-size/physical exceptions; only an admitted launcher changes x.
    readonly property point effectiveDefaultOrigin:dockDefault?.ok?Qt.point(dockDefault.x,defaultOrigin.y):defaultOrigin
    function captureLauncher(){capturedLauncher=currentLauncher;}
    onOpenChanged:if(open)captureLauncher();else capturedLauncher=null
    onCurrentLauncherChanged:if(open&&!capturedLauncher&&currentLauncher)captureLauncher()
    property string storedLevel:""
    property var allowedLevels:["compact","expanded","large"]
    property var restoreLevel:null
    property var requestedPosition:null
    property bool positionLocked:false
    property bool dimensionLocked:false
    property bool recovered:false
    readonly property bool ready:!geometryStore||recovered
    readonly property var output:outputScreen?({x:0,y:0,width:outputScreen.width,height:outputScreen.height}):null
    readonly property var resolved:retainPlacement&&requestedPosition&&outputScreen&&requestedPosition.output===outputScreen.name
        ?Position.leftBottomMargins(output,usableArea,footprint,requestedPosition):null
    readonly property bool custom:!!resolved&&resolved.ok
    readonly property real left:custom?resolved.left:effectiveDefaultOrigin.x
    readonly property real top:custom?resolved.y:effectiveDefaultOrigin.y
    readonly property var titleMargins:({left:left,bottom:output&&footprint?output.height-top-footprint.height:0})
    readonly property bool supported:ready&&movable&&!!outputScreen&&Position.preset(usableArea,footprint,0,0).ok
    readonly property string storageState:geometryStore?geometryStore.storageState:"unavailable"
    readonly property var saved:geometryStore&&outputScreen?geometryStore.recordForOutput(widgetId,outputScreen.name):null
    readonly property bool deferred:!!saved&&saved.positionDeferred===true
    readonly property bool saveAvailable:ready&&open&&!!geometryStore&&!!outputScreen
        &&allowedLevels.indexOf(storedLevel)>=0
        &&(!requestedPosition||requestedPosition.output===outputScreen.name)
        &&["ready","empty","saving"].indexOf(storageState)>=0
    readonly property string readout:!ready?"READING SAVED GEOMETRY":!geometryStore?"SESSION ONLY":
        deferred?"OTHER OUTPUT // REPLACE EXPLICITLY":(storageState==="error"||storageState==="unsupported")?"STORAGE "+storageState.toUpperCase()+" // "+geometryStore.errorCode:
        storageState==="saving"?"SAVING":!saveAvailable?"SESSION ONLY // SELECT A PRESET":
        ("EXPLICIT SAVE // "+(custom?"CUSTOM":"DEFAULT"))
    function recover(){
        if(recovered||!geometryStore||!outputScreen||storageState==="loading"||storageState==="saving")return false;
        if(storageState==="ready"&&saved){
            if(typeof restoreLevel!=="function"||restoreLevel(saved.level)!==true)return false;
            requestedPosition=saved.position;positionLocked=saved.positionLocked;dimensionLocked=saved.dimensionLocked;
        }
        recovered=true;return true;
    }
    function request(outputName,x,y){
        if(!open||!supported||positionLocked||outputName!==outputScreen.name)return false;
        const result=Position.resolve(usableArea,footprint,{x:x,y:y});
        if(!result.ok)return false;
        requestedPosition={output:outputName,x:Math.round(result.x),y:Math.round(result.y)};return true;
    }
    function reset(){
        if(!open||!supported||positionLocked)return false;captureLauncher();requestedPosition=null;return true;
    }
    function preset(horizontal,vertical){
        if(!open||!supported||positionLocked)return false;
        const target=Position.preset(usableArea,footprint,horizontal,vertical);
        return target.ok&&request(outputScreen.name,target.x,target.y);
    }
    function submit(operation,args){
        if(operation==="move")return request(args.output,args.x,args.y);
        if(operation==="reset")return reset();
        return false;
    }
    function locks(position,dimensions){
        if(!open||!ready||typeof position!=="boolean"||typeof dimensions!=="boolean")return false;
        if(position&&!positionLocked&&(!supported||!request(outputScreen.name,left,top)))return false;
        positionLocked=position;dimensionLocked=dimensions;return true;
    }
    function save(replaceOtherOutput){
        if(!saveAvailable||typeof replaceOtherOutput!=="boolean"||replaceOtherOutput!==deferred)return false;
        return geometryStore.save(widgetId,{level:storedLevel,position:requestedPosition,positionLocked:positionLocked,
            dimensionLocked:dimensionLocked,keepOpen:false,startupReopen:false});
    }
    property Connections storageEvents:Connections{
        target:placement.geometryStore
        function onStorageStateChanged(){Qt.callLater(placement.recover);}
    }
    onGeometryStoreChanged:Qt.callLater(recover)
    onOutputScreenChanged:{if(open)captureLauncher();Qt.callLater(recover); }
    Component.onCompleted:{if(open)captureLauncher();Qt.callLater(recover); }
}
