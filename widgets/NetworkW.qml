import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Bluetooth as Blue
import "../components"
import "../modules/NetworkReadPolicy.js" as ReadPolicy
import "FinanceChassisPolicy.js" as FinanceChassisPolicy
import "../services/tesseract/ResizeCurve.js" as ResizeCurve

// Canonical Network window. All Wi-Fi/Ethernet observations and network
// actions belong to the existing dock; this is their visible instrument.
// BlueZ is observed only in its selected mode. Opening/switching/closing
// never enables a radio, requests discovery, connects or disconnects.
PanelWindow {
    id: root
    required property var networkSource
    property var bluetoothSource:null // injected only for isolated fixtures
    property bool menuOpen:false
    property var geometryStore:null
    property var launcherOutput:null
    property rect launcherFace:Qt.rect(0,0,0,0)
    property real dockTopReservation:0
    readonly property bool sameLauncherOutput:!!screen&&!!launcherOutput&&!!screen.name&&screen.name===launcherOutput.name
    // The compositor already reserves the dock. Our top margin is relative
    // to that usable origin, not another copy of the bar height.
    readonly property real respectedTopReservation:sameLauncherOutput&&exclusionMode!==ExclusionMode.Ignore?Math.max(0,Math.min(screen.height-1,dockTopReservation)):0
    readonly property real availableHeight:Math.max(1,(screen?.height??1080)-respectedTopReservation)
    readonly property alias placementOwner:placement
    property string selectedMode:"wifi"
    property bool savedProfilesMode:false
    property var profileContext:null
    property var profileTransport:null // isolated fixture
    NetworkSavedProfileOwner{id:profiles;transport:root.profileTransport}
    
    readonly property var wifiActions:networkSource.wifiActions??null
    property string actionNotice:""
    property int viewEpoch:0
    property int editorRequestEpoch:-1
    property string editorRequestMode:""
    onMenuOpenChanged:{viewEpoch++;if(!menuOpen){editorRequestEpoch=-1;savedProfilesMode=false;profileContext=null;}}
    Connections{
        target:root.networkSource;ignoreUnknownSignals:true
        function onConnectionEditorSettled(ok,notice){
            if(!root.menuOpen||root.editorRequestEpoch!==root.viewEpoch||root.selectedMode!==root.editorRequestMode)return;
            root.editorRequestEpoch=-1;root.actionNotice=notice;
            // The confirmed external process gets the desktop, not an
            // opaque Network overlay over the editor it just opened.
            if(ok)root.menuOpen=false;
        }
    }
    readonly property var modes:[
        {id:"bluetooth",label:"Bluetooth"},
        {id:"wifi",label:"Wi-Fi"},
        {id:"ethernet",label:"Ethernet"}
    ]
    readonly property var bluetoothOwner:menuOpen&&selectedMode==="bluetooth"?(bluetoothSource??Blue.Bluetooth):null
    readonly property var adapter:bluetoothOwner?.defaultAdapter??null
    readonly property var bluetoothAdapters:ReadPolicy.bluetoothAdapters(bluetoothOwner)
    readonly property var bluetoothRows:ReadPolicy.bluetoothDevices(bluetoothAdapters)
    function adapterFor(row){return ReadPolicy.bluetoothAdapterFor(bluetoothAdapters,row)}
    readonly property var rows:!menuOpen?[]:selectedMode==="wifi"?(networkSource.wifiObservedNetworks??[]):selectedMode==="ethernet"?(networkSource.wiredObservedDevices??[]):bluetoothRows
    readonly property var wifiListRows:wifiActions?.displayRows??rows
    readonly property string currentLabel:selectedMode==="bluetooth"?"BLUETOOTH":selectedMode==="ethernet"?"ETHERNET":"WI-FI"
    function selectMode(mode){
        if(!modes.some(entry=>entry.id===mode))return false;
        savedProfilesMode=false;profileContext=null;selectedMode=mode;actionNotice=mode==="bluetooth"?"":networkSource.connectionEditorNotice??"";return true;
    }
    function toggleForMode(mode){
        if(menuOpen){menuOpen=false;return;}
        selectMode(mode);menuOpen=true;
    }
    function profileIds(row){
        const n=selectedMode==="ethernet"?row?.network:row;
        return [...new Set((n?.nmSettings??[]).map(p=>String(p?.uuid??"")).filter(id=>/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(id)))];
    }
    function canOpenProfile(row){return !!row&&(selectedMode==="bluetooth"?typeof row.address==="string"&&row.address.length>0:profileIds(row).length>0);}
    function openProfileContext(row){
        if(!menuOpen||profiles.busy||!canOpenProfile(row))return false;
        const ids=profileIds(row);
        profileContext=selectedMode==="bluetooth"?{address:String(row.address).toUpperCase(),title:ReadPolicy.safeObservedName(row.name)}:{ids:ids,title:ReadPolicy.safeObservedName(row.name)};
        if(wifiActions?.needsPassword)wifiActions.cancelPassword();
        savedProfilesMode=true;return true;
    }
    function manageConnections(){
        if(!menuOpen||selectedMode==="bluetooth")return false;
        editorRequestEpoch=viewEpoch;editorRequestMode=selectedMode;
        if(!networkSource.requestConnectionManager()){editorRequestEpoch=-1;actionNotice=networkSource.connectionEditorNotice??"CONNECTION EDITOR REQUEST REFUSED";return false;}
        actionNotice=networkSource.connectionEditorNotice??"CONNECTION EDITOR REQUESTED";return true;
    }
    function connectionAction(row){
        if(!menuOpen||!row||!(selectedMode==="wifi"&&wifiActions?wifiActions.validTarget(row):rows.includes(row)))return false;
        if(selectedMode==="wifi"){
            if(!networkSource.requestWifiNetwork(row))return false;
            if(wifiActions){actionNotice="";return true;}
        }else if(selectedMode==="bluetooth"){
            if(!adapterFor(row)?.enabled||row.paired!==true||row.blocked===true||row.pairing===true)return false;
            const method=row.connected===true?"disconnect":"connect";
            if(typeof row[method]!=="function")return false;
            row[method]();
        }else return false;
        actionNotice="REQUESTED // WAITING FOR DEVICE STATE";return true;
    }
    // Use Finance's actual presentation ladder and physical frame insets,
    // without importing its data, placement owner or keyboard authority.
    property string chassisLevel:"compact"
    property int customSizeTick:-1
    readonly property var sizeTicks:[0,25,50,75,100]
    readonly property int sizeTick:customSizeTick>=0?customSizeTick:sizeTicks[Math.max(0,FinanceChassisPolicy.financeLevels.indexOf(chassisLevel))]
    readonly property int gutter:12
    readonly property int frameTopInset:9
    readonly property int bottomScreenGap:8
    function chassisForLevel(level){
        return FinanceChassisPolicy.frame(level,screen?.width??456,availableHeight,gutter,frameTopInset,bottomScreenGap,"finance");
    }
    readonly property var sizeStops:["CMPCT","EXP","TALL","LARGE","FULL"].map((label,index)=>{
        const size=chassisForLevel(FinanceChassisPolicy.financeLevels[index]);
        return {tick:sizeTicks[index],label:label,width:size.width,height:size.height};
    })
    readonly property var chassisFrame:(customSizeTick>=0?ResizeCurve.sample(customSizeTick,sizeStops):null)||chassisForLevel(chassisLevel)
    readonly property int frameWidth:chassisFrame.width
    readonly property int frameHeight:chassisFrame.height
    function requestChassisLevel(level){
        if(!menuOpen||!placement.ready||placement.dimensionLocked||!FinanceChassisPolicy.financeLevels.includes(level)
                ||(level===chassisLevel&&customSizeTick<0))return false;
        chassisLevel=level;customSizeTick=-1;return true;
    }
    function requestSizeTick(tick){
        if(!menuOpen||!placement.ready||placement.dimensionLocked||!ResizeCurve.validTick(tick)||tick===sizeTick)return false;
        const index=sizeTicks.indexOf(tick);
        if(index>=0)return requestChassisLevel(FinanceChassisPolicy.financeLevels[index]);
        chassisLevel=tick>75?"large":tick>50?"tall":tick>25?"expanded":"compact";
        customSizeTick=tick;return true;
    }
    implicitWidth:Math.min(screen?.width??456,frameWidth+gutter*2)
    implicitHeight:Math.min(availableHeight,frameHeight+frameTopInset+bottomScreenGap)
    ManagedTopLeftPlacement {
        id:placement
        widgetId:"network";geometryStore:root.geometryStore;outputScreen:root.screen;open:root.menuOpen
        movable:root.chassisLevel!=="fullscreen"
        footprint:({width:root.implicitWidth,height:root.implicitHeight})
        usableArea:root.screen?({x:0,y:0,width:root.screen.width,height:root.availableHeight}):null
        useDockAnchor:root.chassisLevel!=="fullscreen";launcherOutput:root.launcherOutput;launcherFace:root.launcherFace
        defaultOrigin:Qt.point(root.chassisLevel==="fullscreen"?0:Math.max(0,(root.screen?.width??456)-root.implicitWidth-root.gutter),0)
        allowedLevels:FinanceChassisPolicy.financeLevels
        storedLevel:root.customSizeTick<0?root.chassisLevel:""
        // Earlier Network records used a fixed size. Retain their independent
        // requested position and locks; interpret their old fixed size as
        // Finance Compact until an explicit canonical preset save.
        restoreLevel:level=>{if(level!=="fixed"&&!FinanceChassisPolicy.financeLevels.includes(level))return false;root.chassisLevel=level==="fixed"?"compact":level;root.customSizeTick=-1;return true;}
    }
    anchors{top:true;right:true}
    margins {
        top:placement.top
        right:Math.max(0,(root.screen?.width??1920)-root.implicitWidth-placement.left)
    }
    exclusiveZone:0
    color:"transparent";surfaceFormat.opaque:false
    visible:true;focusable:menuOpen
    WlrLayershell.keyboardFocus:menuOpen?WlrKeyboardFocus.OnDemand:WlrKeyboardFocus.None
    mask:Region{x:frame.x;y:frame.y;width:menuOpen?frame.width:0;height:menuOpen?frame.height:0}
    WindowPanelFrame{
        id:frame;objectName:"networkWindowFrame"
        anchors.fill:parent;anchors.margins:root.gutter
        anchors.topMargin:root.frameTopInset;anchors.bottomMargin:root.bottomScreenGap
        visible:root.menuOpen;focus:root.menuOpen
        fillColor:Colors.black;fillOpacity:.96;borderColor:Colors.cyan
        managed:true;widgetName:"NETWORK";widgetHeading:"NETWORK // "+root.currentLabel
        managedHeadingColor:Colors.cyan;managedDividerColor:Colors.magenta
        soulExplanation:"Wi-Fi, Ethernet and Bluetooth local connection observations. Actions are explicit and scoped to the currently observed device."
        prismExplanation:"Cyan identifies connection information; green identifies actual connected state. A missing receipt is unavailable, not a verified disconnection."
        reloadSupported:false
        geometryReady:placement.ready
        positionSupported:placement.movable
        geometryOutputName:root.screen?root.screen.name:""
        geometryOutput:placement.output;geometryArea:placement.usableArea;geometryFootprint:placement.footprint
        managedTitlePosition:placement.titleMargins;managedTitleDragObjectName:"networkPositionDrag"
        managedTitleDragSubmit:(operation,args)=>placement.submit(operation,args)
        positionCustom:placement.custom;positionReadout:placement.custom?"CUSTOM":"DOCK DEFAULT"
        lockSupported:true;positionLocked:placement.positionLocked;dimensionLocked:placement.dimensionLocked
        onManagedPositionRequested:(output,x,y)=>placement.request(output,x,y)
        onManagedPositionResetRequested:placement.reset()
        onManagedLocksRequested:(position,dimensions)=>placement.locks(position,dimensions)
        persistenceSupported:!!root.geometryStore;persistenceAvailable:placement.saveAvailable
        persistenceDeferred:placement.deferred;persistenceReadout:placement.readout
        onManagedGeometrySaveRequested:replace=>placement.save(replace)
        currentSize:root.chassisLevel
        sizeOptions:FinanceChassisPolicy.financeLevels.map(level=>({id:level,label:level==="fullscreen"?"FULL":level.toUpperCase()}))
        tesseractResizeParent:true;tesseractResizeProgress:root.sizeTick;tesseractResizeStops:root.sizeStops
        onManagedResizeProgressRequested:tick=>root.requestSizeTick(tick)
        onManagedSizeRequested:level=>root.requestChassisLevel(level)
        onManagedCloseRequested:root.menuOpen=false
        Keys.onEscapePressed:event=>{if(root.wifiActions?.needsPassword)root.wifiActions.cancelPassword();else if(root.savedProfilesMode&&!profiles.busy)root.savedProfilesMode=false;else if(!frame.dismissMenus())root.menuOpen=false;event.accepted=true;}
        managedBody:Component{
            Row{
                anchors.fill:parent;spacing:7
                Column{
                    id:modeRail;objectName:"networkModeRail"
                    width:Math.max(72,Math.min(110,parent.width*.22));height:parent.height;spacing:4
                    Repeater{
                        model:root.modes
                        ModeButton{
                            required property var modelData
                            objectName:"networkMode_"+modelData.id
                            width:parent.width;height:36
                            textOnly:true;labelText:modelData.label;labelFontSize:10;bordered:true
                            selected:root.selectedMode===modelData.id
                            activeFocusOnTab:true;keyboardActive:activeFocus;keyboardSelected:activeFocus&&selected
                            Accessible.name:modelData.label
                            onTriggered:root.selectMode(modelData.id)
                            Keys.onReturnPressed:root.selectMode(modelData.id)
                            Keys.onSpacePressed:root.selectMode(modelData.id)
                        }
                    }
                }
                Rectangle{width:1;height:parent.height;color:Colors.rose}
                Item{
                    id:detail
                    width:Math.max(0,parent.width-modeRail.width-15);height:parent.height
                    Column{
                        id:summary;anchors.left:parent.left;anchors.right:parent.right;anchors.top:parent.top;spacing:4
                        GohuText{
                            objectName:"networkModeHeading";width:parent.width;font.pixelSize:15;color:Colors.cyan
                            text:root.currentLabel;elide:Text.ElideRight
                        }
                        GohuText{
                            objectName:"networkModeStatus";width:parent.width;font.pixelSize:11;color:Colors.white;textFormat:Text.PlainText
                            text:root.selectedMode==="wifi"?
                                (root.networkSource.networkObserverAvailable===false?"NETWORK OBSERVER UNAVAILABLE":!root.networkSource.wifiObservedDevice?"NO WI-FI ADAPTER OBSERVED":root.networkSource.wifiHardwareEnabled===false?"WI-FI HARDWARE BLOCKED":!root.networkSource.wifiObservedEnabled?"WI-FI DISABLED":root.networkSource.wifiObservedActive?"CONNECTED // "+ReadPolicy.safeObservedName(root.networkSource.wifiObservedActive.name,"UNKNOWN"):"NO ACTIVE WI-FI NETWORK"):
                                root.selectedMode==="ethernet"?
                                (root.networkSource.ethernetSampleKnown?(root.networkSource.ethernetObservedName?root.networkSource.ethernetObservedName+" // "+(root.networkSource.ethernetCarrierKnown===true?ReadPolicy.wiredStatus({hasLink:root.networkSource.ethernetObservedCarrier,connected:root.networkSource.ethernetObservedConnected}):(root.networkSource.ethernetObservedConnected?"LINK UP":"LINK DOWN")):"NO WIRED INTERFACE OBSERVED"):"WIRED LINK SAMPLE UNAVAILABLE"):
                                (!root.bluetoothAdapters.length?"NO BLUETOOTH ADAPTER OBSERVED":root.bluetoothAdapters.map(a=>ReadPolicy.safeObservedName(a.name,"BLUETOOTH")+" // "+(a.enabled?"ENABLED":"DISABLED")).join(" | "))
                            elide:Text.ElideRight
                        }
                        GohuText{
                            width:parent.width;font.pixelSize:10;color:Colors.cyan
                            text:root.selectedMode==="wifi"?"RX LINK "+ReadPolicy.speedLabel(root.networkSource.observedWifiLinkMbps,!!root.networkSource.wifiObservedActive):root.selectedMode==="ethernet"?"LINK "+ReadPolicy.speedLabel(root.networkSource.ethernetObservedMbps,root.networkSource.ethernetSampleKnown&&(root.networkSource.ethernetCarrierKnown===true?root.networkSource.ethernetObservedCarrier:root.networkSource.ethernetObservedConnected)):(root.bluetoothAdapters.some(a=>a.discovering===true)?"DISCOVERY ACTIVE // OBSERVING":"PASSIVE OBSERVATION // NO DISCOVERY REQUEST")
                            elide:Text.ElideRight
                        }
                        Row{
                            width:parent.width;height:visible?28:0;visible:!root.savedProfilesMode&&root.selectedMode==="wifi"&&!!root.wifiActions;spacing:4
                            ModeButton{
                                objectName:"networkWifiScan";width:Math.max(0,parent.width-90);height:parent.height;textOnly:true;bordered:true;labelFontSize:9
                                labelText:root.wifiActions?.scanActive?"STOP SCAN":"SCAN NETWORKS"
                                interactive:root.wifiActions?.scanActive||root.wifiActions?.scanAvailable===true
                                opacity:interactive?1:.45;selected:root.wifiActions?.scanActive===true
                                onTriggered:{root.actionNotice="";if(root.wifiActions.scanActive)root.wifiActions.stopScan();else root.wifiActions.requestScan()}
                            }
                            ModeButton{
                                objectName:"networkWifiRadio";width:86;height:parent.height;textOnly:true;bordered:true;labelFontSize:9
                                labelText:root.wifiActions?.hardwareEnabled?(root.wifiActions.radioEnabled?"⏻ OFF":"⏻ ON"):"BLOCKED"
                                Accessible.name:root.wifiActions?.radioEnabled?"Turn Wi-Fi off":"Turn Wi-Fi on"
                                interactive:root.wifiActions?.radioAvailable===true;opacity:interactive?1:.45
                                onTriggered:{root.actionNotice="";root.wifiActions.requestRadio(!root.wifiActions.radioEnabled)}
                            }
                        }
                        GohuText{width:parent.width;visible:!root.savedProfilesMode&&root.selectedMode==="wifi"&&!!root.wifiActions&&(!!root.wifiActions.scanNotice||!!root.wifiActions.radioNotice)
                            text:[root.wifiActions?.scanNotice,root.wifiActions?.radioNotice].filter(s=>!!s).join(" // ");font.pixelSize:9;color:Colors.cyan;wrapMode:Text.Wrap}
                        Rectangle{width:parent.width;height:1;color:Colors.cyan;opacity:.55}
                    }
                    Item{
                        id:listHost
                        anchors{left:parent.left;right:parent.right;top:summary.bottom;bottom:footer.top;topMargin:5;bottomMargin:5}
                        ListView{
                            id:devices;objectName:"networkDeviceList";anchors.fill:parent;anchors.rightMargin:rail.visible?rail.reservedExtent:0
                            clip:true;spacing:3;boundsBehavior:Flickable.StopAtBounds
                            model:root.selectedMode==="wifi"?root.wifiListRows:root.rows
                            visible:!root.savedProfilesMode
                            delegate:Rectangle{
                                id:entry
                                required property var modelData
                                required property int index
                                objectName:"networkDeviceRow_"+index
                                width:devices.width;height:42+(passwordLoader.active?(passwordLoader.item?.implicitHeight??100):0);color:Colors.dark;border.width:1;border.color:entry.observation?.connected===true?Colors.omnitrix:Colors.rose
                                readonly property bool wifi:root.selectedMode==="wifi"
                                readonly property bool bt:root.selectedMode==="bluetooth"
                                readonly property bool wrapped:wifi&&!!root.wifiActions?.displayRows
                                readonly property var target:wrapped?root.wifiActions.rowTarget(modelData):modelData
                                readonly property var observation:target??modelData
                                readonly property bool retained:wrapped&&modelData.retained===true
                                readonly property bool enteringPassword:wifi&&root.wifiActions?.needsPassword===true&&root.wifiActions.pendingTarget===target
                                function revealEditor(){if(enteringPassword)editorReveal.restart();}
                                Timer{id:editorReveal;interval:60;repeat:false;onTriggered:{
                                    if(!entry.enteringPassword)return;
                                    devices.forceLayout();
                                    const low=entry.mapToItem(devices,0,0).y,high=low+entry.height;
                                    if(high>devices.height)devices.contentY+=high-devices.height+3;
                                    else if(low<0)devices.contentY+=low;
                                }}
                                onEnteringPasswordChanged:revealEditor()
                                onHeightChanged:revealEditor()
                                readonly property bool actionAvailable:wifi?
                                    (root.wifiActions?root.wifiActions.canRequest(target):root.networkSource.wifiObservedEnabled&&(modelData.known===true||modelData.connected===true)&&modelData.stateChanging!==true):
                                    bt&&root.adapterFor(modelData)?.enabled&&modelData.paired===true&&modelData.blocked!==true&&modelData.pairing!==true
                                Column{
                                    anchors{left:parent.left;leftMargin:6;right:action.visible?action.left:gear.left;rightMargin:5;top:parent.top;topMargin:5}
                                    spacing:2
                                    GohuText{objectName:"networkDeviceName_"+entry.index;width:parent.width;font.pixelSize:11;color:entry.observation.connected===true?Colors.omnitrix:Colors.white;text:ReadPolicy.safeObservedName(entry.observation.name);textFormat:Text.PlainText;elide:Text.ElideRight}
                                    GohuText{
                                        width:parent.width;font.pixelSize:9;color:Colors.cyan
                                        text:(entry.observation.connected===true?"CONNECTED":entry.wifi?(entry.observation.known===true?"SAVED":"PROFILE NOT SAVED"):entry.bt?(entry.modelData.paired===true?"PAIRED":"NOT PAIRED"):ReadPolicy.wiredStatus(entry.modelData))
                                            +(entry.bt&&root.bluetoothAdapters.length>1?"  •  "+ReadPolicy.safeObservedName(root.adapterFor(entry.modelData)?.name,"ADAPTER"):"")
                                            +(entry.wifi&&root.wifiActions?"  •  "+root.wifiActions.securityLabel(entry.observation):"")
                                            +(entry.retained?"  •  LAST SEEN":"")
                                            +(entry.wifi?"  •  SIGNAL "+(ReadPolicy.signalPercent(entry.observation.signalStrength)>=0?ReadPolicy.signalPercent(entry.observation.signalStrength)+"%":"--"):"")
                                        elide:Text.ElideRight
                                    }
                                }
                                ModeButton{
                                    id:action;objectName:"networkDeviceAction_"+entry.index
                                    anchors{right:gear.left;rightMargin:3;top:parent.top;topMargin:7}
                                    width:Math.min(96,parent.width*.36);height:28
                                    visible:entry.wifi||entry.bt
                                    interactive:entry.enteringPassword||entry.actionAvailable
                                    opacity:interactive?1:.45
                                    textOnly:true;bordered:true;labelFontSize:9
                                    labelText:entry.enteringPassword?"CANCEL":entry.observation.connected===true?"DISCONNECT":entry.target?.stateChanging?"WORKING...":"CONNECT"
                                    activeFocusOnTab:visible&&interactive
                                    Accessible.name:labelText+" "+ReadPolicy.safeObservedName(entry.observation.name,"device")
                                    onTriggered:if(entry.enteringPassword)root.wifiActions.cancelPassword();else if(entry.target)root.connectionAction(entry.target)
                                    Keys.onReturnPressed:if(interactive)triggered()
                                    Keys.onSpacePressed:if(interactive)triggered()
                                }
                                ModeButton{
                                    id:gear;objectName:"networkDeviceGear_"+entry.index
                                    anchors{right:parent.right;rightMargin:4;top:parent.top;topMargin:7}
                                    width:28;height:28;textOnly:true;bordered:true;labelText:"⚙";labelFontSize:14
                                    idlePrimaryColor:Colors.yellow;selectedPrimaryColor:Colors.yellow
                                    interactive:root.canOpenProfile(entry.target)&&!profiles.busy
                                    opacity:interactive?1:.4
                                    Accessible.name:"Connection settings for "+ReadPolicy.safeObservedName(entry.observation?.name,"device")
                                    Accessible.description:interactive?"Open exact saved NetworkManager profile":"No supported saved profile identity observed"
                                    onTriggered:root.openProfileContext(entry.target)
                                }
                                Loader{id:passwordLoader;anchors{left:parent.left;right:parent.right;top:parent.top;topMargin:42;leftMargin:5;rightMargin:5}
                                    active:entry.enteringPassword;sourceComponent:NetworkWifiPasswordPane{actionOwner:root.wifiActions}}
                            }
                        }
                        Loader{
                            anchors.fill:parent;active:root.menuOpen&&root.savedProfilesMode
                            sourceComponent:NetworkSavedProfilePane{owner:profiles;profileType:root.selectedMode;context:root.profileContext;onLeave:{root.savedProfilesMode=false;root.profileContext=null;}}
                        }
                        NeonScrollBar{id:rail;flickable:devices;geometryHost:listHost;accountForContentOrigin:true;visible:devices.visible&&devices.contentHeight>devices.height}
                        GohuText{
                            anchors.fill:parent;visible:devices.visible&&devices.count===0;verticalAlignment:Text.AlignVCenter;horizontalAlignment:Text.AlignHCenter;wrapMode:Text.Wrap
                            text:root.selectedMode==="wifi"?"NO OBSERVED NETWORKS\nSCAN TO DISCOVER NEARBY WI-FI":root.selectedMode==="ethernet"?"NO WIRED DEVICES REPORTED":"NO BLUETOOTH DEVICES REPORTED"
                            font.pixelSize:10;color:Colors.white
                        }
                    }
                    Column{
                        id:footer;anchors{left:parent.left;right:parent.right;bottom:parent.bottom}
                                    spacing:3
                        GohuText{
                            objectName:"networkActionNotice"
                            width:parent.width;text:root.actionNotice||(root.selectedMode==="wifi"&&root.wifiActions?.status?root.wifiActions.status:"")|| (root.selectedMode==="bluetooth"?"ONLY ALREADY-PAIRED DEVICES CAN CONNECT HERE.":"PERSONAL / OPEN WI-FI JOIN HERE. SAVED PROFILES AND ADVANCED CONNECTIONS BELOW.")
                            font.pixelSize:9;color:Colors.cyan;wrapMode:Text.Wrap;elide:Text.ElideRight
                        }
                        ModeButton{
                            objectName:"networkSavedProfiles"
                            width:parent.width;height:30;visible:root.selectedMode!=="bluetooth"&&!root.savedProfilesMode
                            textOnly:true;bordered:true;labelText:"SAVED PROFILES";labelFontSize:10
                            interactive:!profiles.busy&&!root.wifiActions?.needsPassword
                            onTriggered:{root.profileContext=null;root.savedProfilesMode=true;}
                            Keys.onReturnPressed:if(interactive){root.profileContext=null;root.savedProfilesMode=true;}
                        }
                        ModeButton{
                            objectName:"networkManageConnections"
                            width:parent.width;height:30;visible:root.selectedMode!=="bluetooth"
                            textOnly:true;bordered:true;labelText:root.networkSource.connectionEditorBusy===true?"OPENING...":"ADVANCED CONNECTIONS";labelFontSize:10
                            interactive:root.networkSource.connectionEditorBusy!==true
                            activeFocusOnTab:visible
                            onTriggered:root.manageConnections()
                            Keys.onReturnPressed:root.manageConnections()
                            Keys.onSpacePressed:root.manageConnections()
                        }
                    }
                }
            }
        }
    }
}
