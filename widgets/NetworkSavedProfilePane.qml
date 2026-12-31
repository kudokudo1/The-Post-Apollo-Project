import QtQuick
import "../components"
import "../modules/NetworkReadPolicy.js" as ReadPolicy

Item {
    id:pane
    required property var owner
    required property string profileType
    property var context:null
    property string currentTab:"general"
    property var extraDraft:({})
    property bool vpnWanted:false
    readonly property var tabRows:[{id:"general",label:"General"},{id:"link",label:profileType==="wifi"?"Wi-Fi":profileType==="ethernet"?"Ethernet":"Bluetooth"},{id:"security",label:"Security"},{id:"dcb",label:"DCB"},{id:"proxy",label:"Proxy"},{id:"ipv4",label:"IPv4"},{id:"ipv6",label:"IPv6"}]
    function filteredProfiles(){return ReadPolicy.profileContextMatches(owner.profiles,profileType,context);}
    function option(group,key,fallback){return extraDraft[group]?.[key]??selected?.[group]?.[key]??fallback;}
    function patch(group,key,value){const next=Object.assign({},extraDraft), block=Object.assign({},next[group]??{});block[key]=value;next[group]=block;extraDraft=next;dirty=true;}
    function numeric(text,min,max){return /^-?\d+$/.test(String(text))&&Number.isSafeInteger(Number(text))&&Number(text)>=min&&Number(text)<=max?Number(text):null;}
    function extraValid(){return Object.values(extraDraft).every(group=>Object.values(group).every(v=>v!==null))&&(!vpnWanted||selected?.general?.vpnEditable===false||!!option("general","vpnId",""));}
    function choices(current,rows){return rows.some(r=>r.id===current)?rows:rows.concat([{id:current,label:String(current)}]);}
    readonly property var vpnChoices:choices(option("general","vpnId",""),[{id:"",label:"Select saved VPN"}].concat((owner.vpnProfiles??[]).map(r=>({id:r.id,label:r.name}))))
    readonly property var zoneChoices:choices(option("general","zone",""),[{id:"",label:"Default"}].concat((owner.firewallZones??[]).map(z=>({id:z,label:z}))))
    property var selected:null
    property bool autoconnect:true
    property bool confirmDelete:false
    property bool creatingHidden:false
    property string selectedDevice:""
    property bool confirmActivate:false
    property bool confirmDisconnect:false
    property bool changingPassword:false
    readonly property var readyDevices:owner.devices.filter(d=>d.ready)
    readonly property var activeTarget:readyDevices.find(d=>d.path===selectedDevice)??null
    property bool dirty:false
    property var touchedIp:({ipv4:false,ipv6:false})
    signal leave()
    function select(row,resetTab=true){
        selected=row;if(resetTab)currentTab="general";extraDraft={};vpnWanted=row.general?.vpnEnabled===true;profileName.text=row.name;autoconnect=row.autoconnect;priority.text=String(row.priority);
        ip4.load(row.ipv4);ip6.load(row.ipv6)
        confirmDelete=false;confirmActivate=false;confirmDisconnect=false;changingPassword=false;selectedDevice=readyDevices.length===1?readyDevices[0].path:"";dirty=false;touchedIp={ipv4:false,ipv6:false};editScroll.contentY=0
    }
    function refresh(){
        if(owner.busy)return
        selected=null;extraDraft={};dirty=false;confirmDelete=false;creatingHidden=false;owner.read(profileType)
    }
    function draft(){
        if(!extraValid())return null;
        const n=Number(priority.text)
        if(!/^-?\d{1,3}$/.test(priority.text)||!Number.isInteger(n)||n< -999||n>999)return null
        let d={autoconnect:autoconnect,priority:n};if(profileName.text!==selected?.name)d.name=profileName.text
        if(touchedIp.ipv4)d.ipv4=ip4.draft()
        if(touchedIp.ipv6)d.ipv6=ip6.draft()
        for(const key of Object.keys(extraDraft))d[key]=extraDraft[key];
        return d
    }
    function save(){const d=draft();if(selected&&d&&!owner.busy&&!owner.outcomeUnknown)owner.edit(selected,d)}
    Component.onCompleted:refresh()
    Connections{
        target:pane.owner
        function onSettled(ok,result,action){
            if(!ok)return
            if(action==="list"&&pane.context){const rows=pane.filteredProfiles();const active=rows.filter(r=>r.active);if(rows.length===1)pane.select(rows[0]);else if(active.length===1)pane.select(active[0]);}
            else if(action==="create-hidden"&&result.profile){pane.creatingHidden=false;pane.select(result.profile)}
            else if(["edit","activate","disconnect","password"].includes(action)&&result.profile?.id===pane.selected?.id)pane.select(result.profile,false)
            else if(action==="delete"&&result.id===pane.selected?.id){pane.selected=null;pane.confirmDelete=false;pane.dirty=false}
        }
    }
    Rectangle{anchors.fill:parent;color:Colors.dark;border.width:1;border.color:Colors.cyan}
    Column{
        id:header
        anchors{left:parent.left;right:parent.right;top:parent.top;margins:5} spacing:4
        Row{
            width:parent.width;height:27;spacing:4
            ModeButton{objectName:"networkProfilesBack";width:(parent.width-8)/2;height:parent.height;textOnly:true;bordered:true;
                labelText:pane.creatingHidden?"CANCEL HIDDEN NETWORK":pane.dirty?"BACK / DISCARD DRAFT":"BACK";interactive:!pane.owner.busy;onTriggered:{
                    if(pane.creatingHidden){pane.creatingHidden=false}else if(pane.selected&&!pane.context){pane.selected=null;pane.dirty=false;pane.confirmDelete=false}else pane.leave()
                }}
            ModeButton{objectName:"networkProfilesRefresh";width:(parent.width-8)/2;height:parent.height;textOnly:true;bordered:true;
                labelText:pane.dirty?"DISCARD / REFRESH":"REFRESH";interactive:!pane.owner.busy;onTriggered:pane.refresh()}
        }
        ModeButton{
            objectName:"networkNewHiddenProfile";visible:pane.profileType==="wifi"&&!pane.context&&!pane.selected&&!pane.creatingHidden
            width:parent.width;height:30;textOnly:true;bordered:true;labelText:"ADD HIDDEN WI-FI";interactive:!pane.owner.busy&&!pane.owner.outcomeUnknown&&!!pane.owner.ownerToken
            onTriggered:pane.creatingHidden=true
        }
        GohuText{width:parent.width;text:pane.owner.notice;font.pixelSize:10;color:Colors.cyan;wrapMode:Text.Wrap;textFormat:Text.PlainText}
        GohuText{visible:!!pane.context;width:parent.width;text:"CONNECTION // "+(pane.context?.title??"");textFormat:Text.PlainText;font.pixelSize:11;color:Colors.white;elide:Text.ElideRight}
        Row{
            id:profileModeStrip;objectName:"networkProfileModeStrip"
            width:parent.width;spacing:2;visible:!!pane.selected&&!pane.creatingHidden
            readonly property real room:Math.max(0,width-spacing*(pane.tabRows.length-1))
            readonly property real totalWeight:pane.tabRows.reduce((n,r)=>n+r.label.length+3,0)
            function widthFor(index){const sum=pane.tabRows.slice(0,index).reduce((n,r)=>n+r.label.length+3,0),next=sum+pane.tabRows[index].label.length+3;return Math.floor(room*next/totalWeight)-Math.floor(room*sum/totalWeight);}
            Repeater{model:pane.tabRows
                ModeButton{required property var modelData;required property int index;objectName:"networkProfileTab_"+modelData.id;width:profileModeStrip.widthFor(index);height:27;textOnly:true;bordered:true;labelText:modelData.label;labelFontSize:Math.max(6,Math.min(10,Math.floor((width-6)/Math.max(1,modelData.label.length)*1.55)));selected:pane.currentTab===modelData.id;onTriggered:{pane.currentTab=modelData.id;editScroll.contentY=0;}}
            }
        }
    }
    Item{
        id:body
        anchors{top:header.bottom;topMargin:4;left:parent.left;right:parent.right;bottom:parent.bottom;margins:5}
        ListView{
            id:list;objectName:"networkSavedProfileList";anchors.fill:parent;anchors.rightMargin:listBar.reservedExtent
            visible:!pane.selected&&!pane.creatingHidden;clip:true;spacing:4;model:pane.filteredProfiles()
            delegate:ModeButton{
                required property var modelData
                required property int index
                objectName:"networkSavedProfile_"+index
                width:list.width;height:32;textOnly:true;bordered:true
                labelText:modelData.name+"  //  "+(modelData.active?"ACTIVE":modelData.security)
                interactive:!pane.owner.busy&&!pane.owner.outcomeUnknown
                onTriggered:pane.select(modelData)
            }
        }
        NeonScrollBar{id:listBar;flickable:list;geometryHost:body;visible:list.visible&&list.contentHeight>list.height}
        GohuText{anchors.centerIn:parent;visible:list.visible&&list.count===0&&!pane.owner.busy;text:pane.context?"NO MATCHING SAVED NETWORK PROFILE":"NO SAVED PROFILES";color:Colors.white;font.pixelSize:11}
        Flickable{
            id:editScroll;objectName:"networkProfileEditor";anchors.fill:parent;anchors.rightMargin:editBar.reservedExtent
            visible:!!pane.selected&&!pane.creatingHidden;clip:true;contentWidth:width;contentHeight:editBody.implicitHeight;boundsBehavior:Flickable.StopAtBounds
            Column{
                id:editBody;width:editScroll.width;spacing:5
                GohuText{width:parent.width;text:pane.selected?.name??"";textFormat:Text.PlainText;elide:Text.ElideRight;font.pixelSize:13;color:Colors.white}
                GohuText{visible:pane.selected?.type==="wifi";width:parent.width;text:"SSID // "+(pane.selected?.ssid??"");textFormat:Text.PlainText;font.pixelSize:10;color:Colors.cyan;elide:Text.ElideRight}
                Column{
                    width:parent.width;spacing:5;visible:pane.currentTab==="general"
                    ProfileField{id:profileName;objectName:"networkProfileName";width:parent.width;caption:"PROFILE NAME";maximumLength:128;onEdited:pane.dirty=true}
                    GohuText{width:parent.width;text:(pane.selected?.active?"ACTIVE • CHANGES APPLY NEXT CONNECTION":"SAVED PROFILE")+(pane.selected?.hidden?" • HIDDEN SSID":"");font.pixelSize:10;color:Colors.cyan;wrapMode:Text.Wrap}
                    ProfileToggle{objectName:"networkProfileAutoconnect";width:parent.width;caption:"Connect automatically";checked:pane.autoconnect;enabled:!pane.owner.busy;onToggled:{pane.autoconnect=!pane.autoconnect;pane.dirty=true}}
                    Row{
                        width:parent.width;spacing:3
                        ProfileField{id:priority;objectName:"networkProfilePriority";width:Math.max(40,parent.width-68);caption:"AUTOCONNECT PRIORITY (-999 … 999)";maximumLength:4;onEdited:pane.dirty=true}
                        ModeButton{objectName:"networkPriorityDown";width:30;height:27;y:priority.height-height;textOnly:true;bordered:true;labelText:"−";onTriggered:{priority.text=String(Math.max(-999,(Number(priority.text)||0)-1));pane.dirty=true}}
                        ModeButton{objectName:"networkPriorityUp";width:30;height:27;y:priority.height-height;textOnly:true;bordered:true;labelText:"+";onTriggered:{priority.text=String(Math.min(999,(Number(priority.text)||0)+1));pane.dirty=true}}
                    }
                    ProfileToggle{objectName:"networkProfileAllUsers";width:parent.width;caption:"All users may connect";checked:pane.option("general","allUsers",false);enabled:pane.selected?.general?.allUsersEditable===true;onToggled:{pane.patch("general","allUsers",!checked);pane.patch("general","confirmAllUsers",true)}}
                    ProfileToggle{objectName:"networkProfileAutoVpn";width:parent.width;caption:"Automatically connect to VPN";checked:pane.vpnWanted;enabled:pane.selected?.general?.vpnEditable===true&&(pane.vpnChoices.length>1||checked);onToggled:{pane.vpnWanted=!pane.vpnWanted;if(!pane.vpnWanted){pane.patch("general","vpnId","");pane.patch("general","confirmVpn",true)}else pane.dirty=true;}}
                    ProfileChoice{objectName:"networkProfileVpn";width:parent.width;caption:"SAVED VPN";enabled:pane.vpnWanted&&pane.selected?.general?.vpnEditable===true;choices:pane.vpnChoices;value:pane.option("general","vpnId","");onChosen:v=>{pane.patch("general","vpnId",v);pane.patch("general","confirmVpn",true)}}
                    ProfileChoice{objectName:"networkProfileFirewall";width:parent.width;caption:"FIREWALL ZONE";choices:pane.zoneChoices;value:pane.option("general","zone","");enabled:!!pane.selected?.general;onChosen:v=>{pane.patch("general","zone",v);pane.patch("general","confirmZone",true)}}
                    ProfileChoice{objectName:"networkProfileMetered";width:parent.width;caption:"METERED CONNECTION";choices:[{id:0,label:"Auto"},{id:1,label:"Yes"},{id:2,label:"No"}];value:pane.option("general","metered",0);enabled:!!pane.selected?.general;onChosen:v=>pane.patch("general","metered",v)}
                }
                Column{
                    width:parent.width;spacing:5;visible:pane.currentTab==="link"
                    GohuText{width:parent.width;text:"INTERFACE // "+(pane.selected?.link?.interfaceName||"ANY COMPATIBLE");font.pixelSize:10;color:Colors.cyan;textFormat:Text.PlainText;wrapMode:Text.Wrap}
                    GohuText{width:parent.width;visible:pane.profileType==="wifi";text:"SSID // "+(pane.selected?.ssid??"")+"\nMODE // "+(pane.selected?.link?.mode??"")+"\nBAND // "+(pane.selected?.link?.band||"AUTO")+"   CHANNEL // "+(pane.selected?.link?.channel||"AUTO")+"\nBSSID // "+(pane.selected?.link?.bssid||"ANY")+"\nMAC // "+(pane.selected?.link?.macAddress||"ANY");font.pixelSize:10;color:Colors.white;textFormat:Text.PlainText;wrapMode:Text.Wrap}
                    ProfileToggle{visible:pane.profileType==="wifi";objectName:"networkProfileHidden";width:parent.width;caption:"Hidden network";checked:pane.option("link","hidden",false);enabled:pane.selected?.link?.editableFields?.includes("hidden")===true;onToggled:pane.patch("link","hidden",!checked)}
                    ProfileNumber{visible:pane.profileType!=="bluetooth";objectName:"networkProfileMtu";width:parent.width;caption:"MTU (0 = automatic)";value:pane.option("link","mtu",0);max:65535;enabled:pane.selected?.link?.editableFields?.includes("mtu")===true;onEditedNumber:v=>pane.patch("link","mtu",v)}
                    ProfileToggle{visible:pane.profileType==="ethernet";objectName:"networkProfileAutoNegotiate";width:parent.width;caption:"Auto negotiate";checked:pane.option("link","autoNegotiate",false);enabled:pane.selected?.link?.editableFields?.includes("autoNegotiate")===true;onToggled:pane.patch("link","autoNegotiate",!checked)}
                    ProfileNumber{visible:pane.profileType==="ethernet";objectName:"networkProfileSpeed";width:parent.width;caption:"LINK SPEED (Mb/s; 0 = automatic)";value:pane.option("link","speed",0);max:1000000;enabled:pane.selected?.link?.editableFields?.includes("speed")===true;onEditedNumber:v=>pane.patch("link","speed",v)}
                    ProfileChoice{visible:pane.profileType==="ethernet";objectName:"networkProfileDuplex";width:parent.width;caption:"DUPLEX";choices:[{id:"",label:"Automatic"},{id:"half",label:"Half"},{id:"full",label:"Full"}];value:pane.option("link","duplex","");enabled:pane.selected?.link?.editableFields?.includes("duplex")===true;onChosen:v=>pane.patch("link","duplex",v)}
                    GohuText{visible:pane.profileType==="bluetooth";width:parent.width;text:"DEVICE // "+(pane.selected?.link?.deviceAddress??"")+"\nNETWORK TYPE // "+(pane.selected?.link?.networkType??"")+"\nProfile identity is read-only here.";font.pixelSize:10;color:Colors.white;textFormat:Text.PlainText;wrapMode:Text.Wrap}
                    GohuText{width:parent.width;text:"Link identity, band, channel and advanced hardware settings require the advanced connection editor.";font.pixelSize:9;color:Colors.cyan;wrapMode:Text.Wrap}
                }
                Column{
                    width:parent.width;spacing:5;visible:pane.currentTab==="security"
                    GohuText{width:parent.width;text:"SECURITY // "+(pane.selected?.securityDetails?.keyManagement??pane.selected?.security??"UNAVAILABLE");font.pixelSize:11;color:Colors.white;textFormat:Text.PlainText;wrapMode:Text.Wrap}
                    GohuText{width:parent.width;text:pane.selected?.securityDetails?.enterpriseConfigured?"802.1X CONFIGURED // ADVANCED EDITOR":"Security method and enterprise credentials use the advanced editor. No existing password is displayed.";font.pixelSize:10;color:Colors.cyan;wrapMode:Text.Wrap}
                    ModeButton{objectName:"networkProfilePassword";visible:pane.selected?.passwordEditable===true;width:parent.width;height:30;textOnly:true;bordered:true;
                        labelText:pane.changingPassword?"CANCEL PASSWORD CHANGE":"REPLACE SAVED PASSWORD";interactive:!pane.owner.busy&&!pane.owner.outcomeUnknown&&!pane.dirty;onTriggered:pane.changingPassword=!pane.changingPassword}
                    Loader{width:parent.width;height:item?.implicitHeight??0;active:pane.changingPassword&&pane.selected?.passwordEditable===true&&parent.visible
                        sourceComponent:NetworkSavedPasswordPane{owner:pane.owner;profile:pane.selected;onSubmitRequested:secret=>pane.owner.replacePassword(pane.selected,secret)}
                    }
                }
                Column{
                    width:parent.width;spacing:5;visible:pane.currentTab==="dcb"
                    GohuText{width:parent.width;text:pane.selected?.dcb?.applicable?"DATA CENTER BRIDGING // ETHERNET":"DCB DOES NOT APPLY TO THIS LINK TYPE";font.pixelSize:10;color:Colors.cyan;wrapMode:Text.Wrap}
                    Repeater{model:pane.selected?.dcb?.editable?["app-fcoe-flags","app-fip-flags","app-iscsi-flags","app-fcoe-priority","app-fip-priority","app-iscsi-priority","priority-flow-control-flags","priority-group-flags"]:[]
                        ProfileNumber{required property string modelData;width:parent.width;caption:modelData.toUpperCase();min:modelData.endsWith("priority")?-1:0;max:7;value:pane.extraDraft.dcb?.[modelData]??pane.selected.dcb.fields[modelData];onEditedNumber:v=>pane.patch("dcb",modelData,v)}
                    }
                    Repeater{model:pane.selected?.dcb?.editable?["priority-bandwidth","priority-flow-control","priority-group-bandwidth","priority-group-id","priority-strict-bandwidth","priority-traffic-class"]:[]
                        ProfileField{required property string modelData;width:parent.width;caption:modelData.toUpperCase()+" (8 comma-separated values)";maximumLength:63;initialValue:(pane.extraDraft.dcb?.[modelData]??pane.selected.dcb.fields[modelData]??[]).join(", ");onEdited:{const values=text.split(",").map(x=>x.trim());const max=modelData.endsWith("bandwidth")&&!modelData.includes("strict")?100:modelData==="priority-group-id"?15:modelData==="priority-traffic-class"?7:1;const parsed=values.map(v=>pane.numeric(v,0,max));pane.patch("dcb",modelData,parsed.length===8&&parsed.every(v=>v!==null)&&(modelData!=="priority-group-id"||parsed.every(v=>v<=7||v===15))?parsed:null)}}
                    }
                    ProfileChoice{visible:pane.selected?.dcb?.editable===true;width:parent.width;caption:"FCOE MODE";choices:[{id:"fabric",label:"Fabric"},{id:"vn2vn",label:"VN2VN"}];value:pane.extraDraft.dcb?.["app-fcoe-mode"]??pane.selected?.dcb?.fields?.["app-fcoe-mode"]??"fabric";onChosen:v=>pane.patch("dcb","app-fcoe-mode",v)}
                }
                Column{
                    width:parent.width;spacing:5;visible:pane.currentTab==="proxy"
                    GohuText{width:parent.width;visible:pane.selected?.proxy?.editable!==true;text:"Advanced/PAC script configuration is preserved. Use advanced editor.";font.pixelSize:10;color:Colors.cyan;wrapMode:Text.Wrap}
                    ProfileChoice{objectName:"networkProfileProxyMethod";width:parent.width;caption:"PROXY METHOD";choices:[{id:0,label:"None"},{id:1,label:"Automatic (PAC)"}];value:pane.option("proxy","method",0);enabled:pane.selected?.proxy?.editable===true;onChosen:v=>{pane.patch("proxy","method",v);if(v===0)pane.patch("proxy","pacUrl","");}}
                    ProfileToggle{objectName:"networkProfileProxyBrowser";width:parent.width;caption:"Browser only";checked:pane.option("proxy","browserOnly",false);enabled:pane.selected?.proxy?.editable===true;onToggled:pane.patch("proxy","browserOnly",!checked)}
                    ProfileField{objectName:"networkProfilePacUrl";width:parent.width;caption:"PAC URL (HTTP / HTTPS)";maximumLength:1024;enabled:pane.selected?.proxy?.editable===true&&pane.option("proxy","method",0)===1;initialValue:pane.option("proxy","pacUrl","");onEdited:pane.patch("proxy","pacUrl",text)}
                }
                Column{
                    width:parent.width;spacing:5;visible:pane.currentTab==="ipv4"
                    IpEditor{id:ip4;objectName:"networkProfileIpv4";width:parent.width;family:4;onEdited:{pane.touchedIp=Object.assign({},pane.touchedIp,{ipv4:true});pane.dirty=true}}
                    IpOptions{width:parent.width;group:"ipv4Options"}
                }
                Column{
                    width:parent.width;spacing:5;visible:pane.currentTab==="ipv6"
                    IpEditor{id:ip6;objectName:"networkProfileIpv6";width:parent.width;family:6;onEdited:{pane.touchedIp=Object.assign({},pane.touchedIp,{ipv6:true});pane.dirty=true}}
                    IpOptions{width:parent.width;group:"ipv6Options"}
                }
                ModeButton{objectName:"networkProfileSave";width:parent.width;height:30;textOnly:true;bordered:true;labelText:"SAVE PROFILE";
                    interactive:pane.dirty&&!pane.owner.busy&&!pane.owner.outcomeUnknown&&pane.draft()!==null;opacity:interactive?1:.45;onTriggered:pane.save()}
                GohuText{visible:pane.selected?.type==="wifi"&&!pane.selected?.active;width:parent.width;text:"CONNECT ON ADAPTER";font.pixelSize:9;color:Colors.cyan}
                Repeater{
                    model:pane.selected?.type==="wifi"&&!pane.selected?.active?pane.readyDevices:[]
                    ModeButton{required property var modelData;width:parent.width;height:27;textOnly:true;bordered:true;labelText:modelData.name+(modelData.active?" // CURRENTLY CONNECTED":"")
                        selected:pane.selectedDevice===modelData.path;onTriggered:{pane.selectedDevice=modelData.path;pane.confirmActivate=false}}
                }
                ModeButton{objectName:"networkProfileConnect";visible:pane.selected?.type==="wifi"&&!pane.selected?.active;width:parent.width;height:30;textOnly:true;bordered:true;
                    labelText:pane.confirmActivate?"CONFIRM SWITCH TO THIS PROFILE":pane.activeTarget?.active?"SWITCH CONNECTION":"CONNECT SAVED PROFILE"
                    interactive:!!pane.activeTarget&&!pane.owner.busy&&!pane.owner.outcomeUnknown&&!pane.dirty;opacity:interactive?1:.45
                    onTriggered:if(pane.activeTarget.active&&!pane.confirmActivate)pane.confirmActivate=true;else pane.owner.activate(pane.selected,pane.selectedDevice)}
                ModeButton{objectName:"networkProfileDisconnect";visible:pane.selected?.type==="wifi"&&pane.selected?.active===true;width:parent.width;height:30;textOnly:true;bordered:true;
                    labelText:pane.confirmDisconnect?"CONFIRM DISCONNECT THIS PROFILE":"DISCONNECT SAVED PROFILE";
                    interactive:!pane.owner.busy&&!pane.owner.outcomeUnknown&&!pane.dirty;opacity:interactive?1:.45
                    onTriggered:if(pane.confirmDisconnect)pane.owner.disconnect(pane.selected);else pane.confirmDisconnect=true}
                ModeButton{objectName:"networkProfileDelete";width:parent.width;height:30;textOnly:true;bordered:true;
                    labelText:pane.selected?.active?"DISCONNECT BEFORE DELETE":pane.confirmDelete?"CONFIRM DELETE EXACT PROFILE":"DELETE SAVED PROFILE";
                    interactive:!!pane.selected&&!pane.selected.active&&!pane.owner.busy&&!pane.owner.outcomeUnknown;opacity:interactive?1:.45;
                    onTriggered:if(pane.confirmDelete)pane.owner.remove(pane.selected);else pane.confirmDelete=true}
                ModeButton{visible:pane.confirmDelete;width:parent.width;height:28;textOnly:true;bordered:true;labelText:"CANCEL DELETE";onTriggered:pane.confirmDelete=false}
            }
        }
        Loader{anchors.fill:parent;active:pane.creatingHidden
            sourceComponent:NetworkHiddenProfilePane{owner:pane.owner;onCancel:pane.creatingHidden=false}
        }
        NeonScrollBar{id:editBar;flickable:editScroll;geometryHost:body;visible:editScroll.visible&&editScroll.contentHeight>editScroll.height}
    }
    component ProfileToggle: ModeButton{
        property string caption:""
        property bool checked:false
        signal toggled()
        height:28;textOnly:true;bordered:true;selected:checked;labelText:(checked?"[✓] ":"[ ] ")+caption;labelFontSize:10;interactive:enabled;opacity:enabled?1:.45
        onTriggered:toggled()
    }
    component ProfileChoice: Column{
        id:choice
        property string caption:""
        property var choices:[]
        property var value:null
        signal chosen(var value)
        spacing:2
        GohuText{width:parent.width;text:choice.caption;font.pixelSize:9;color:Colors.cyan;wrapMode:Text.Wrap}
        SoulCanvasCombo{width:parent.width;height:27;implicitWidth:Math.max(1,choice.width);implicitHeight:27;objectName:choice.objectName+"Combo";model:choice.choices;textRole:"label";currentIndex:choice.choices.findIndex(x=>x.id===choice.value);enabled:choice.enabled;onActivated:i=>choice.chosen(choice.choices[i].id)}
    }
    component ProfileNumber: ProfileField{
        id:number
        property int min:0
        property real max:65535
        property var value:0
        signal editedNumber(var value)
        initialValue:value===null?"":String(value);maximumLength:12
        onEdited:editedNumber(pane.numeric(text,min,max))
    }
    component IpOptions: Column{
        id:options
        required property string group
        spacing:4
        Repeater{model:[{id:"neverDefault",label:"Never use as default route"},{id:"mayFail",label:"May fail"},{id:"ignoreAutoRoutes",label:"Ignore automatically supplied routes"}]
            ProfileToggle{required property var modelData;width:parent.width;caption:modelData.label;checked:pane.option(options.group,modelData.id,false);enabled:pane.selected?.[options.group]?.editable===true;onToggled:pane.patch(options.group,modelData.id,!checked)}
        }
        ProfileNumber{width:parent.width;caption:"ROUTE METRIC (-1 = automatic)";min:-1;max:4294967295;value:pane.option(options.group,"routeMetric",-1);enabled:pane.selected?.[options.group]?.editable===true;onEditedNumber:v=>pane.patch(options.group,"routeMetric",v)}
    }
    component ProfileField: Column{
        id:field
        property string caption:""
        property alias text:input.text
        property alias maximumLength:input.maximumLength
        property string initialValue:""
        onInitialValueChanged:if(!input.activeFocus)input.text=initialValue
        signal edited()
        spacing:2
        GohuText{width:parent.width;text:field.caption;color:Colors.cyan;font.pixelSize:9;wrapMode:Text.Wrap}
        Rectangle{
            width:parent.width;height:27;color:Colors.black;border.width:1;border.color:input.activeFocus?Colors.magenta:Colors.cyan
            TextInput{id:input;objectName:field.objectName+"Input";anchors.fill:parent;anchors.margins:4;color:Colors.white;font.pixelSize:11;clip:true;selectByMouse:true;maximumLength:1024;Accessible.name:field.caption;onTextEdited:field.edited()}
        }
    }
    component IpEditor: Column{
        id:ip
        required property int family
        property bool supported:false
        property string method:""
        property bool ignoreAutoDns:false
        property bool expanded:false
        readonly property var choices:family===4?["auto","manual","disabled"]:["auto","manual","disabled","link-local"]
        signal edited()
        function load(row){supported=row.editable;method=row.method;ignoreAutoDns=row.ignoreAutoDns;addresses.text=row.addresses.join(", ");gateway.text=row.gateway;dns.text=row.dns.join(", ");expanded=false}
        function draft(){return {method:method,addresses:addresses.text.split(",").map(s=>s.trim()).filter(s=>s.length),gateway:gateway.text.trim(),dns:dns.text.split(",").map(s=>s.trim()).filter(s=>s.length),ignoreAutoDns:ignoreAutoDns}}
        spacing:3
        ModeButton{width:parent.width;height:28;textOnly:true;bordered:true;selected:ip.expanded;labelText:"IPv"+ip.family+" // "+ip.method.toUpperCase()+(ip.supported?"":" (ADVANCED EDITOR)");interactive:ip.supported;onTriggered:ip.expanded=!ip.expanded}
        Row{
            width:parent.width;height:visible?27:0;visible:ip.expanded;spacing:3
            Repeater{model:ip.choices;ModeButton{required property string modelData;width:(parent.width-3*(ip.choices.length-1))/ip.choices.length;height:parent.height;textOnly:true;bordered:true;labelText:modelData==="auto"?"AUTO":modelData==="manual"?"STATIC":modelData.toUpperCase();labelFontSize:9;selected:ip.method===modelData;
                onTriggered:{ip.method=modelData;if(modelData==="disabled"||modelData==="link-local"){addresses.text="";gateway.text="";dns.text="";ip.ignoreAutoDns=false}ip.edited()}}}
        }
        ProfileField{id:addresses;visible:ip.expanded;width:parent.width;caption:"ADDRESSES / PREFIX (COMMA-SEPARATED)";onEdited:ip.edited()}
        ProfileField{id:gateway;visible:ip.expanded;width:parent.width;caption:"GATEWAY (OPTIONAL)";onEdited:ip.edited()}
        ProfileField{id:dns;visible:ip.expanded;width:parent.width;caption:"DNS SERVERS (COMMA-SEPARATED)";onEdited:ip.edited()}
        ModeButton{visible:ip.expanded;width:parent.width;height:27;textOnly:true;bordered:true;selected:ip.ignoreAutoDns;labelText:ip.ignoreAutoDns?"MANUAL DNS ONLY":"ALLOW AUTOMATIC DNS";onTriggered:{ip.ignoreAutoDns=!ip.ignoreAutoDns;ip.edited()}}
    }
}
