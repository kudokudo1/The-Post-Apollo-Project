import QtQuick
import QtQuick.Controls as Controls
import "../components"
import "../modules/NetworkReadPolicy.js" as ReadPolicy
import "NetworkFavoritePolicy.js" as FavoritePolicy
import qs.services.favorites

Item {
    id:pane
    objectName:"networkSavedProfilePane"
    required property var owner
    property var favoriteStore:FavoritesDefaultStore
    required property string profileType
    property var context:null
    property bool creatingProfile:false
    property bool pendingCreation:false
    signal created(var row)
    property var observedWifiNetwork:null
    property var observedBluetoothDevices:[]
    readonly property string bluetoothAddress:String(selected?.link?.deviceAddress??"").toUpperCase()
    readonly property string bluetoothName:ReadPolicy.savedBluetoothDeviceName(bluetoothAddress,observedBluetoothDevices)
    readonly property var selectedWifiSignal:!!selected&&selected.type==="wifi"&&selected.active===true&&observedWifiNetwork?.connected===true&&(observedWifiNetwork.nmSettings??[]).some(p=>String(p.uuid??"")===selected.id)?observedWifiNetwork.signalStrength:undefined
    property string currentTab:"general"
    readonly property bool navigationTabs:!!selected&&!creatingHidden&&!trashMode
    readonly property bool navigationList:list.visible
    readonly property bool navigationSelection:navigationList&&navigationIndex>=0
    property int navigationIndex:-1
    function cycleNavigationTab(delta){
        if(!navigationTabs||!tabRows.length)return;
        const i=tabRows.findIndex(row=>row.id===currentTab);
        currentTab=tabRows[(Math.max(0,i)+delta+tabRows.length)%tabRows.length].id;editScroll.contentY=0;
    }
    function moveNavigationList(delta){
        if(!navigationList||!list.count)return;
        navigationIndex=Math.max(0,Math.min(list.count-1,navigationIndex<0?(delta<0?list.count-1:0):navigationIndex+delta));
        list.currentIndex=navigationIndex;list.positionViewAtIndex(navigationIndex,ListView.Contain);
    }
    function activateNavigationList(){
        if(!navigationSelection||owner.busy||owner.outcomeUnknown)return;
        const row=filteredProfiles()[navigationIndex];if(row)select(row);
    }
    onNavigationListChanged:navigationIndex=-1
    property var extraDraft:({})
    property bool vpnWanted:false
    property bool macsecUseEap:false
    readonly property var tabRows:profileType==="dsl"?[{id:"general",label:"General"},{id:"dsl",label:"DSL"},{id:"ppp",label:"PPP Settings"},{id:"proxy",label:"Proxy"},{id:"ipv4",label:"IPv4"}]:[{id:"general",label:"General"},{id:"link",label:profileType==="wifi"?"Wi-Fi":profileType==="ethernet"?"Ethernet":profileType==="infiniband"?"InfiniBand":profileType==="bridge"?"Bridge":profileType==="bond"?"Bond":profileType==="ip-tunnel"?"IP Tunnel":profileType==="vlan"?"VLAN":profileType==="macsec"?"MACsec":profileType==="mobile"?"Mobile Bb":profileType==="team"?"Team":profileType==="wireguard"?"WireGuard":"Bluetooth"},{id:"security",label:profileType==="ethernet"||profileType==="macsec"?"802.1X":"Security"},{id:"dcb",label:"DCB"},{id:"proxy",label:"Proxy"},{id:"ipv4",label:"IPv4"},{id:"ipv6",label:"IPv6"}].filter(row=>(profileType==="ethernet"||row.id!=="dcb")&&((profileType==="wifi"||profileType==="ethernet"||profileType==="macsec")||row.id!=="security"))
    function filteredProfiles(){return ReadPolicy.profileContextMatches(owner.profiles,profileType,context);}
    function option(group,key,fallback){return extraDraft[group]?.[key]??selected?.[group]?.[key]??fallback;}
    function patch(group,key,value){const next=Object.assign({},extraDraft), block=Object.assign({},next[group]??{});block[key]=value;next[group]=block;extraDraft=next;dirty=true;}
    function numeric(text,min,max){return /^-?\d+$/.test(String(text))&&Number.isSafeInteger(Number(text))&&Number(text)>=min&&Number(text)<=max?Number(text):null;}
    function extraValid(){return (profileType!=="mobile"||mobileSettings.valid)&&(profileType!=="macsec"||macsecSettings.valid)&&(!["ip-tunnel","vlan"].includes(profileType)||virtualSettings.valid)&&(profileType!=="dsl"||dslSettings.valid&&pppSettings.valid)&&(profileType!=="wifi"||wifiLink.valid)&&(profileType!=="ethernet"||ethernetSettings.valid)&&(profileType!=="ethernet"||dcbSettings.valid)&&(profileType!=="infiniband"||ibSettings.valid)&&(profileType!=="bond"||bondSettings.valid)&&(profileType!=="bridge"||bridgeSettings.valid)&&(profileType!=="team"||teamSettings.valid)&&(profileType!=="wireguard"||wgSettings.valid)&&proxySettings.valid&&Object.values(extraDraft).every(group=>Object.values(group).every(v=>v!==null))&&(!vpnWanted||selected?.general?.vpnEditable===false||!!option("general","vpnId",""));}
    function choices(current,rows){return rows.some(r=>r.id===current)?rows:rows.concat([{id:current,label:String(current)}]);}
    readonly property var observedVpns:(owner.vpnProfiles??[])
    readonly property string savedVpnId:selected?.general?.vpnId??""
    readonly property bool savedVpnObserved:!savedVpnId||observedVpns.some(r=>r.id===savedVpnId)
    readonly property bool vpnEditable:selected?.general?.vpnEditable===true&&savedVpnObserved
    readonly property bool vpnAvailable:vpnEditable&&observedVpns.length>0&&!owner.busy&&!owner.outcomeUnknown
    readonly property var vpnChoices:choices(option("general","vpnId",""),[{id:"",label:"Select saved VPN"}].concat(observedVpns.map(r=>({id:r.id,label:r.name+(observedVpns.filter(v=>v.name===r.name).length>1?" // "+r.id.slice(-8):"")}))))
    readonly property var zoneChoices:choices(option("general","zone",""),[{id:"",label:"Default"}].concat((owner.firewallZones??[]).map(z=>({id:z,label:z}))))
    readonly property bool securityDirty:enterpriseSettings.dirty||wifiSecurity.dirty
    property var selected:null
    readonly property var profileName:profileType==="wifi"?wifiProfileName:otherProfileName
    property bool autoconnect:true
    readonly property bool priorityAvailable:!!selected&&autoconnect&&!owner.busy&&!owner.outcomeUnknown&&!pendingDelete
    property var pendingDelete:null
    property var pendingSave:null
    property string savedReceiptKey:""
    onDirtyChanged:if(dirty)savedReceiptKey=""
    readonly property bool confirmDelete:gearBurn.burnArmedState
    function deleteKey(row){return row?JSON.stringify([row.owner,row.path,row.id,row.version]):""}
    function clearDelete(){gearBurn.cancelBurn()}
    function deleteClick(key,token){
        const row=selected;
        if(!row||deleteKey(row)!==key||row.active||["bridge","bond","team"].includes(row.type)||owner.busy||owner.outcomeUnknown||dirty||pane.securityDirty||pendingDelete){gearBurn.finishBurn(key,token,false,"PROFILE RECEIPT CHANGED // REVIEW");return false;}
        pendingDelete={row:row,key:key,token:token};
        if(!owner.remove(row)){pendingDelete=null;gearBurn.finishBurn(key,token,false,"BURN REFUSED");return false;}
        return true;
    }
    function finishDeleteDisplay(){if(!pendingDelete)return;const row=pendingDelete.row;pendingDelete=null;if(selected?.id===row.id){selected=null;dirty=false}}
    property bool creatingHidden:false
    property bool trashMode:false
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
        selected=row;macsecUseEap=false;savedReceiptKey="";if(resetTab)currentTab="general";extraDraft={};vpnWanted=row.general?.vpnEnabled===true;profileName.text=row.name;autoconnect=row.autoconnect;priority.text=String(row.priority);
        ip4.load(row.ipv4,row.ipv4Options);ip6.load(row.ipv6,row.ipv6Options)
        clearDelete();confirmActivate=false;confirmDisconnect=false;changingPassword=false;selectedDevice=readyDevices.length===1?readyDevices[0].path:"";dirty=false;touchedIp={ipv4:false,ipv6:false};editScroll.contentY=0
    }
    function refresh(){
        if(owner.busy)return
        selected=null;macsecUseEap=false;savedReceiptKey="";extraDraft={};dirty=false;clearDelete();creatingHidden=false;if(creatingProfile)owner.prepareCreate(profileType);else owner.read(profileType)
    }
    function clearDraftSecrets(){dslSettings.clearSecret();macsecSettings.clearSecret();mobileSettings.clearSecret();wgSettings.clearSecrets();enterpriseSettings.clearSecrets()}
    function draft(){
        if(!extraValid()||ip4.routesOpen||ip6.routesOpen)return null;
        if(creatingProfile&&profileType==="macsec"&&macsecUseEap&&enterpriseSettings.request()===null)return null;
        const n=Number(priority.text)
        if(!/^-?\d{1,3}$/.test(priority.text)||!Number.isInteger(n)||n< -999||n>999)return null
        let d={autoconnect:autoconnect,priority:n};if(creatingProfile||profileName.text!==selected?.name)d.name=profileName.text
        if(touchedIp.ipv4)d.ipv4=ip4.draft()
        if(touchedIp.ipv6)d.ipv6=ip6.draft()
        for(const key of Object.keys(extraDraft))d[key]=extraDraft[key];
        if(creatingProfile){d.autoconnect=false;if(["bond","bridge","team","ip-tunnel","vlan","wireguard"].includes(profileType))d.link=Object.assign({interfaceName:selected?.link?.interfaceName??""},d.link??{});
            if(profileType==="macsec"){d.macsec=Object.assign({interfaceName:selected?.macsec?.interfaceName??""},d.macsec??{});if(macsecUseEap){delete d.macsec.mode;delete d.macsec.ckn;delete d.macsec.cak;d.enterprise=enterpriseSettings.request();}}
            if(profileType==="mobile")d.mobile=Object.assign({technology:mobileSettings.technology},d.mobile??{});}
        if(profileType==="ethernet"&&ethernetSettings.passwordTouched)d.link=Object.assign({},d.link??{},ethernetSettings.passwordDraft());
        if(profileType==="dsl"&&dslSettings.passwordTouched)d.dsl=Object.assign({},d.dsl??{},dslSettings.passwordDraft());
        if(profileType==="macsec"&&!macsecUseEap&&macsecSettings.passwordTouched)d.macsec=Object.assign({},d.macsec??{},macsecSettings.passwordDraft());
        if(profileType==="mobile"&&mobileSettings.secretTouched)d.mobile=Object.assign({},d.mobile??{},mobileSettings.passwordDraft());
        if(profileType==="wireguard"&&wgSettings.touched)d.link=Object.assign({},d.link??{},wgSettings.linkDraft());
        return d
    }
    function save(){const d=draft();if(!selected||!dirty||!d||owner.busy||owner.outcomeUnknown||(!creatingProfile&&pane.securityDirty)||pendingSave)return;const row=selected;savedReceiptKey="";if(creatingProfile){if(pendingCreation)return;pendingCreation=true;if(!owner.createProfile(profileType,d))pendingCreation=false;else clearDraftSecrets();return;}pendingSave={key:deleteKey(row),id:row.id,owner:row.owner,path:row.path,version:row.version};if(!owner.edit(row,d))pendingSave=null;else if(profileType==="ethernet")ethernetSettings.clearSecret();else if(profileType==="dsl")dslSettings.clearSecret();else if(profileType==="macsec")macsecSettings.clearSecret();else if(profileType==="mobile")mobileSettings.clearSecret();else if(profileType==="wireguard")wgSettings.clearSecrets();}
    Component.onCompleted:refresh()
    Connections{
        target:pane.owner
        function onSettled(ok,result,action){
            if(action==="prepare-create"&&pane.creatingProfile){if(ok&&result?.template){pane.select(result.template);pane.dirty=true;}return;}
            if(action==="create-profile"&&pane.pendingCreation){pane.pendingCreation=false;if(ok&&result?.profile){pane.select(result.profile,false);pane.savedReceiptKey=pane.deleteKey(result.profile);pane.created(result.profile);}return;}
            if(action==="delete"&&pane.pendingDelete){
                const q=pane.pendingDelete,exact=ok&&result?.id===q.row.id;
                const presentation=exact?gearReceipt.capture(gearBurn):null;
                if(gearBurn.finishBurn(q.key,q.token,exact,pane.owner.notice)&&exact)gearReceipt.showReceipt(presentation);
                if(exact)pane.finishDeleteDisplay();else pane.pendingDelete=null;
                return;
            }
            if(action==="edit"&&pane.pendingSave){
                const q=pane.pendingSave,p=result?.profile;pane.pendingSave=null;
                if(ok&&pane.deleteKey(pane.selected)===q.key&&p?.id===q.id&&p.owner===q.owner&&p.path===q.path&&typeof p.version==="string"&&p.version!==q.version){pane.select(p,false);pane.savedReceiptKey=pane.deleteKey(p);}
                return;
            }
            if(!ok)return
            if(action==="list"&&pane.context&&!pane.trashMode){const rows=pane.filteredProfiles();const active=rows.filter(r=>r.active);if(rows.length===1)pane.select(rows[0]);else if(active.length===1)pane.select(active[0]);}
            else if(action==="create-hidden"&&result.profile){pane.creatingHidden=false;pane.select(result.profile)}
            else if(["edit","activate","disconnect","password","enterprise","wifi-security","controller-member"].includes(action)&&result.profile?.id===pane.selected?.id)pane.select(result.profile,false)
            else if((action==="delete"&&result.id===pane.selected?.id)||(action==="trash"&&result.profile?.id===pane.selected?.id)){pane.selected=null;pane.clearDelete();pane.dirty=false}
        }
    }
    Rectangle{anchors.fill:parent;color:Colors.dark;border.width:1;border.color:Colors.cyan}
    BurnReceiptLayer{id:gearReceipt;anchors.fill:parent;z:100}
    Column{
        id:header
        anchors{left:parent.left;right:parent.right;top:parent.top;margins:5} spacing:4
        Row{
            width:parent.width;height:27;spacing:4
            BackDaggerButton{objectName:"networkProfilesBack";width:Math.max(0,(parent.width-8-34)/2);height:parent.height;elideBackCaption:true;
                Controls.ToolTip.visible:hovered&&backCaption.length>0;Controls.ToolTip.text:backCaption;Controls.ToolTip.delay:500;
                backCaption:pane.creatingProfile?"CANCEL NEW PROFILE":pane.creatingHidden?"CANCEL HIDDEN NETWORK":(pane.dirty||pane.securityDirty)?"BACK / DISCARD DRAFT":"";available:!pane.owner.busy&&!pane.pendingDelete;onBackRequested:{
                    if(pane.creatingProfile){pane.leave();}else if(pane.trashMode){pane.trashMode=false;pane.refresh()}else if(pane.creatingHidden){pane.creatingHidden=false}else if(pane.selected&&!pane.context){pane.selected=null;pane.dirty=false;pane.clearDelete()}else pane.leave()
                }}
            ActionButton{objectName:"networkProfilesRefresh";width:Math.max(0,(parent.width-8-34)/2);height:parent.height;labelPixelSize:10;labelFontSizeMode:Text.HorizontalFit;accentColor:Colors.yellow;Accessible.name:label;Controls.ToolTip.visible:hovered&&labelItem.truncated;Controls.ToolTip.text:label;Controls.ToolTip.delay:500;
                label:(pane.dirty||pane.securityDirty)?"DISCARD / REFRESH":"REFRESH";available:!pane.owner.busy&&!pane.pendingDelete;onTriggered:pane.refresh()}
            NetworkProfileTrashButton{objectName:"networkSavedProfileTrashMenu";width:34;height:parent.height;selected:pane.trashMode;visible:!pane.creatingProfile;available:!pane.owner.busy&&!pane.pendingDelete&&!pane.dirty&&!pane.securityDirty&&!pane.creatingHidden;Accessible.name:"Open recoverable network profile Trash";onClicked:{pane.trashMode=!pane.trashMode;pane.refresh()}}
        }
        NetworkSettingsModeButton{
            objectName:"networkNewHiddenProfile";visible:pane.profileType==="wifi"&&!pane.context&&!pane.selected&&!pane.creatingHidden
            width:parent.width;height:30;textOnly:true;bordered:true;labelText:"ADD HIDDEN WI-FI";interactive:!pane.owner.busy&&!pane.owner.outcomeUnknown&&!!pane.owner.ownerToken
            onTriggered:pane.creatingHidden=true
        }
        NetworkHashText{width:parent.width;text:pane.owner.notice;font.pixelSize:10;color:Colors.cyan;wrapMode:Text.Wrap;textFormat:Text.PlainText}
        NetworkHashText{visible:!!pane.context;width:parent.width;literalValues:[pane.context?.title??""];text:"CONNECTION // "+(pane.context?.title??"");textFormat:Text.PlainText;font.pixelSize:11;color:Colors.white;elide:Text.ElideRight}
        Row{
            id:profileModeStrip;objectName:"networkProfileModeStrip"
            width:parent.width;spacing:2;visible:!!pane.selected&&!pane.creatingHidden
            readonly property real room:Math.max(0,width-spacing*(pane.tabRows.length-1))
            readonly property real totalWeight:pane.tabRows.reduce((n,r)=>n+r.label.length+3,0)
            function widthFor(index){const sum=pane.tabRows.slice(0,index).reduce((n,r)=>n+r.label.length+3,0),next=sum+pane.tabRows[index].label.length+3;return Math.floor(room*next/totalWeight)-Math.floor(room*sum/totalWeight);}
            Repeater{model:pane.tabRows
                NetworkSettingsModeButton{required property var modelData;required property int index;objectName:"networkProfileTab_"+modelData.id;width:profileModeStrip.widthFor(index);height:27;textOnly:true;bordered:true;settingsArtwork:modelData.id==="ppp";settingsArtworkSize:Math.max(1,Math.min(12,width-4));labelText:modelData.label;preferredLabelFontSize:10;minimumLabelFontSize:6;labelSidePadding:3;selected:pane.currentTab===modelData.id;onTriggered:{pane.currentTab=modelData.id;editScroll.contentY=0;}}
            }
        }
    }
    Item{
        id:body
        anchors{top:header.bottom;topMargin:4;left:parent.left;right:parent.right;bottom:parent.bottom;margins:5}
        ListView{
            id:list;objectName:"networkSavedProfileList";anchors.fill:parent;anchors.rightMargin:listBar.reservedExtent
            visible:!pane.creatingProfile&&!pane.trashMode&&!pane.selected&&!pane.creatingHidden;clip:true;spacing:4;model:pane.filteredProfiles()
            delegate:Row{
                id:savedRow;required property var modelData;required property int index
                width:list.width;height:32;spacing:2
                NetworkFavoriteButton{id:savedFavorite;objectName:"networkSavedFavorite_"+savedRow.index;favoriteStore:pane.favoriteStore;favoriteKey:pane.owner.profiles.filter(r=>r.id===savedRow.modelData.id).length===1?FavoritePolicy.profileKey(savedRow.modelData.id):"";motionActive:list.visible&&savedRow.y+savedRow.height>list.contentY&&savedRow.y<list.contentY+list.height}
                NetworkSettingsModeButton{objectName:"networkSavedProfile_"+savedRow.index;width:Math.max(0,parent.width-savedFavorite.width-parent.spacing-12);height:32;textOnly:true;bordered:true
                    keyboardActive:pane.navigationIndex===savedRow.index;keyboardSelected:keyboardActive
                    labelText:savedRow.modelData.name+"  //  "+(savedRow.modelData.accessPoint?"HOTSPOT / ":"")+(savedRow.modelData.active?"ACTIVE":savedRow.modelData.security)
                    interactive:!pane.owner.busy&&!pane.owner.outcomeUnknown;onTriggered:pane.select(savedRow.modelData)}
            }
        }
        NeonScrollBar{id:listBar;flickable:list;geometryHost:body;visible:list.visible&&list.contentHeight>list.height}
        NetworkHashText{anchors.centerIn:parent;visible:list.visible&&list.count===0&&!pane.owner.busy;text:pane.context?"NO MATCHING SAVED NETWORK PROFILE":"NO SAVED PROFILES";color:Colors.white;font.pixelSize:11}
        Flickable{
            id:editScroll;objectName:"networkProfileEditor";anchors.fill:parent;anchors.rightMargin:editBar.reservedExtent
            visible:!pane.trashMode&&!!pane.selected&&!pane.creatingHidden;clip:true;contentWidth:width;contentHeight:editBody.implicitHeight;boundsBehavior:Flickable.StopAtBounds
            Column{
                id:editBody;width:editScroll.width;spacing:5;enabled:!pane.pendingDelete&&!pane.pendingSave&&!pane.pendingCreation
                NetworkHashText{visible:pane.profileType!=="wifi";width:parent.width;literalText:true;text:pane.selected?.name??"";textFormat:Text.PlainText;elide:Text.ElideRight;font.pixelSize:13;color:Colors.white}
                ProfileField{id:wifiProfileName;objectName:"networkWifiProfileHeaderName";visible:pane.profileType==="wifi";width:parent.width;caption:"Profile name";maximumLength:128;headerStyle:true;onEdited:pane.dirty=true}
                NetworkHashText{objectName:"networkProfileSsidCaption";visible:pane.selected?.type==="wifi";width:parent.width;literalValues:[pane.selected?.ssid??""];text:"SSID // "+(pane.selected?.ssid??"");textFormat:Text.PlainText;font.pixelSize:10;color:Colors.cyan;elide:Text.ElideRight}
                Column{
                    width:parent.width;spacing:5;visible:pane.currentTab==="general"
                    ProfileField{id:otherProfileName;objectName:"networkProfileName";visible:pane.profileType!=="wifi";width:parent.width;caption:"PROFILE NAME";maximumLength:128;onEdited:pane.dirty=true}
                    NetworkHashText{width:parent.width;telemetry:true;text:(pane.selected?.active?"ACTIVE • CHANGES APPLY NEXT CONNECTION":"SAVED PROFILE")+(pane.selected?.hidden?" • HIDDEN SSID":"");font.pixelSize:10;color:Colors.cyan;wrapMode:Text.Wrap}
                    ProfileToggle{objectName:"networkProfileAutoconnect";width:parent.width;caption:"Connect automatically";checked:pane.autoconnect;enabled:!pane.owner.busy&&!pane.creatingProfile;onToggled:{pane.autoconnect=!pane.autoconnect;pane.dirty=true}}
                    NetworkHashText{visible:pane.creatingProfile;width:parent.width;text:"NEW PROFILE SAVES INACTIVE // AUTOCONNECT CAN BE SET AFTER CREATION";color:Colors.cyan;font.pixelSize:9;wrapMode:Text.Wrap}
                    Row{
                        id:priorityRow
                        width:parent.width;spacing:3;enabled:pane.priorityAvailable;opacity:enabled?1:.45
                        ProfileField{id:priority;objectName:"networkProfilePriority";width:Math.max(40,parent.width-68);caption:"AUTOCONNECT PRIORITY (-999 … 999)";maximumLength:4;onEdited:pane.dirty=true}
                        ResizeButton{objectName:"networkPriorityDown";available:pane.priorityAvailable;width:30;height:27;y:priority.height-height;direction:"down";decreaseAccentColor:Colors.yellow;increaseAccentColor:Colors.magenta;contentPadding:3;washSafePerimeter:true;perimeterGlowEnabled:true;wideGlowEnabled:false;acceptedButtons:Qt.LeftButton;Accessible.name:"Decrease autoconnect priority";hoverForegroundColor:Colors.orange;hoverBorderColor:Colors.orange;selectedForegroundColor:Colors.orange;selectedBorderColor:Colors.orange;keyboardSelectedForegroundColor:Colors.orange;keyboardSelectedBorderColor:Colors.orange;onResizeRequested:{if(!pane.priorityAvailable)return;priority.text=String(Math.max(-999,(Number(priority.text)||0)-1));pane.dirty=true}}
                        ResizeButton{objectName:"networkPriorityUp";available:pane.priorityAvailable;width:30;height:27;y:priority.height-height;direction:"up";decreaseAccentColor:Colors.yellow;increaseAccentColor:Colors.magenta;contentPadding:3;washSafePerimeter:true;perimeterGlowEnabled:true;wideGlowEnabled:false;acceptedButtons:Qt.LeftButton;Accessible.name:"Increase autoconnect priority";onResizeRequested:{if(!pane.priorityAvailable)return;priority.text=String(Math.min(999,(Number(priority.text)||0)+1));pane.dirty=true}}
                    }
                    ProfileToggle{objectName:"networkProfileAllUsers";width:parent.width;caption:"All users may connect";checked:pane.option("general","allUsers",false);enabled:pane.selected?.general?.allUsersEditable===true;onToggled:{pane.patch("general","allUsers",!checked);pane.patch("general","confirmAllUsers",true)}}
                    ProfileToggle{objectName:"networkProfileAutoVpn";width:parent.width;caption:"Automatically connect to VPN";checked:pane.vpnWanted;enabled:pane.vpnAvailable;onToggled:{pane.vpnWanted=!pane.vpnWanted;if(!pane.vpnWanted){pane.patch("general","vpnId","");pane.patch("general","confirmVpn",true)}else pane.dirty=true;}}
                    ProfileChoice{objectName:"networkProfileVpn";width:parent.width;caption:"SAVED VPN";enabled:pane.vpnWanted&&pane.vpnAvailable;choices:pane.vpnChoices;value:pane.option("general","vpnId","");onChosen:v=>{pane.patch("general","vpnId",v);pane.patch("general","confirmVpn",true)}}
                    NetworkHashText{objectName:"networkVpnAvailabilityNotice";width:parent.width;visible:!!pane.selected&&(!pane.savedVpnObserved||pane.selected?.general?.vpnEditable===false||pane.observedVpns.length===0);text:!pane.savedVpnObserved?"EXISTING VPN SECONDARY UNAVAILABLE // PRESERVED":pane.selected?.general?.vpnEditable===false?"EXISTING MULTIPLE VPN SECONDARIES // USE ADVANCED EDITOR":pane.observedVpns.length===0?"NO SAVED NETWORKMANAGER VPN PROFILES // ADD ONE AND REFRESH":"";color:Colors.cyan;font.pixelSize:9;wrapMode:Text.Wrap}
                    ProfileChoice{objectName:"networkProfileFirewall";width:parent.width;caption:"FIREWALL ZONE";choices:pane.zoneChoices;value:pane.option("general","zone","");enabled:!!pane.selected?.general;onChosen:v=>{pane.patch("general","zone",v);pane.patch("general","confirmZone",true)}}
                    ProfileChoice{objectName:"networkProfileMetered";width:parent.width;caption:"METERED CONNECTION";choices:[{id:0,label:"Auto"},{id:1,label:"Yes"},{id:2,label:"No"}];value:pane.option("general","metered",0);enabled:!!pane.selected?.general;onChosen:v=>pane.patch("general","metered",v)}
                }
                Column{
                    width:parent.width;spacing:5;visible:pane.currentTab==="link"
                    NetworkEthernetSettings{id:ethernetSettings;objectName:"networkEthernetSettings";visible:pane.profileType==="ethernet";width:parent.width;profile:pane.profileType==="ethernet"?pane.selected:null;draft:pane.extraDraft.link??{};devices:pane.owner.devices;onChanged:patch=>{for(const key in patch)pane.patch("link",key,patch[key])};onPasswordModified:pane.dirty=true}
                    NetworkWifiLinkSettings{id:wifiLink;objectName:"networkWifiLinkSettings";width:parent.width;visible:pane.profileType==="wifi"
                        profile:pane.selected;draft:pane.extraDraft.link??{};devices:pane.owner.devices;admitted:!pane.owner.busy&&!pane.owner.outcomeUnknown
                        onEdited:(key,value)=>pane.patch("link",key,value)}
                    NetworkWireGuardSettings{id:wgSettings;objectName:"networkWireGuardSettings";visible:pane.profileType==="wireguard";width:parent.width;profile:pane.profileType==="wireguard"?pane.selected:null;draft:pane.extraDraft.link??{};creating:pane.creatingProfile;admitted:!pane.owner.busy&&!pane.owner.outcomeUnknown;onChanged:changes=>{for(const key in changes)pane.patch("link",key,changes[key])};onDraftModified:pane.dirty=true}
                    NetworkInfinibandSettings{id:ibSettings;objectName:"networkInfinibandSettings";visible:pane.profileType==="infiniband";width:parent.width;profile:visible?pane.selected:null;draft:pane.extraDraft.link??{};devices:pane.owner.devices;admitted:!pane.owner.busy&&!pane.owner.outcomeUnknown;onChanged:patch=>{for(const key in patch)pane.patch("link",key,patch[key])}}
                    NetworkBridgeSettings{id:bridgeSettings;objectName:"networkBridgeSettings";visible:pane.profileType==="bridge";width:parent.width;profile:visible?pane.selected:null;owner:pane.owner;draft:pane.extraDraft.link??{};devices:pane.owner.devices;admitted:!pane.owner.busy&&!pane.owner.outcomeUnknown;parentDirty:pane.dirty;onChanged:patch=>{for(const key in patch)pane.patch("link",key,patch[key])}}
                    NetworkBondSettings{id:bondSettings;objectName:"networkBondSettings";visible:pane.profileType==="bond";width:parent.width;profile:pane.profileType==="bond"?pane.selected:null;owner:pane.owner;draft:pane.extraDraft.link??{};devices:pane.owner.devices;admitted:!pane.owner.busy&&!pane.owner.outcomeUnknown;parentDirty:pane.dirty;onChanged:patch=>{for(const key in patch)pane.patch("link",key,patch[key])}}
                    NetworkVirtualLinkSettings{id:virtualSettings;objectName:"networkVirtualLinkSettings";visible:["ip-tunnel","vlan"].includes(pane.profileType);width:parent.width;profile:visible?pane.selected:null;draft:pane.extraDraft.link??{};parentChoices:pane.owner.parentChoices;creating:pane.creatingProfile;admitted:!pane.owner.busy&&!pane.owner.outcomeUnknown;onChanged:patch=>{for(const key in patch)pane.patch("link",key,patch[key])}}
                    NetworkMacsecSettings{id:macsecSettings;objectName:"networkMacsecSettings";visible:pane.profileType==="macsec";width:parent.width;profile:pane.profileType==="macsec"?pane.selected:null;draft:pane.extraDraft.macsec??{};parentChoices:pane.owner.parentChoices??[];creating:pane.creatingProfile;newEap:pane.creatingProfile&&pane.macsecUseEap;otherDraftDirty:!pane.creatingProfile&&(pane.dirty||pane.securityDirty)
                        onChanged:patch=>{if(pane.creatingProfile&&patch.mode===0){pane.macsecUseEap=false;delete patch.confirmReplaceSecurity;}for(const key in patch)pane.patch("macsec",key,patch[key])};onPasswordModified:pane.dirty=true
                        onChooseEap:{macsecSettings.clearSecret();pane.macsecUseEap=true;pane.currentTab="security";editScroll.contentY=0}}
                    NetworkMobileSettings{id:mobileSettings;objectName:"networkMobileSettings";width:parent.width;visible:pane.profileType==="mobile";profile:pane.profileType==="mobile"?pane.selected:null;draft:pane.extraDraft.mobile??{};creating:pane.creatingProfile;providers:pane.owner.mobileProviders;devices:pane.owner.devices;admitted:!pane.owner.busy&&!pane.owner.outcomeUnknown
                        onChanged:changes=>{for(const key in changes)pane.patch("mobile",key,changes[key])};onReplaced:replacement=>{pane.extraDraft=Object.assign({},pane.extraDraft,{mobile:replacement});pane.dirty=true};onPasswordModified:pane.dirty=true
                    }
                    NetworkTeamSettings{id:teamSettings;objectName:"networkTeamSettings";visible:pane.profileType==="team";width:parent.width;profile:visible?pane.selected:null;owner:pane.owner;draft:pane.extraDraft.link??{};devices:pane.owner.devices;admitted:!pane.owner.busy&&!pane.owner.outcomeUnknown;parentDirty:pane.dirty;onChanged:patch=>{for(const key in patch)pane.patch("link",key,patch[key])}}
                    Column{visible:pane.profileType==="bluetooth";width:parent.width;spacing:4
                        NetworkHashText{width:parent.width;text:"DEVICE";font.pixelSize:9;color:Colors.cyan}
                        NetworkHashText{objectName:"networkBluetoothProfileDevice";width:parent.width;literalText:true;text:(pane.bluetoothName?pane.bluetoothName+" // ":"")+(pane.bluetoothAddress||"NO SAVED DEVICE IDENTIFIER");font.pixelSize:11;color:Colors.white;textFormat:Text.PlainText;wrapMode:Text.Wrap;Accessible.name:"Saved Bluetooth device (read only)"}
                    }
                    NetworkHashText{visible:pane.profileType==="ethernet";width:parent.width;text:"Advanced hardware settings require the advanced connection editor.";font.pixelSize:9;color:Colors.cyan;wrapMode:Text.Wrap}
                }
                Column{
                    width:parent.width;spacing:5;visible:(pane.profileType==="wifi"||pane.profileType==="ethernet"||pane.profileType==="macsec")&&pane.currentTab==="security"
                    NetworkHashText{width:parent.width;text:"SECURITY // "+(pane.selected?.securityDetails?.keyManagement??pane.selected?.security??"UNAVAILABLE");font.pixelSize:11;color:Colors.white;textFormat:Text.PlainText;wrapMode:Text.Wrap}
                    NetworkWifiSecuritySettings{id:wifiSecurity;objectName:"networkWifiSecuritySettings";width:parent.width;visible:pane.profileType==="wifi";profile:pane.selected;owner:pane.owner;otherDraftDirty:pane.dirty}
                    NetworkEnterpriseSettings{id:enterpriseSettings;objectName:"networkEnterpriseSettings";width:parent.width;visible:pane.profileType!=="wifi"||wifiSecurity.eap;profile:pane.selected;owner:pane.owner;creating:pane.creatingProfile;otherDraftDirty:!pane.creatingProfile&&pane.dirty;macsecUseEap:pane.macsecUseEap;onCancelMacsecMode:{pane.macsecUseEap=false;pane.currentTab="link";} wifiSecurityTarget:pane.profileType==="wifi"?(wifiSecurity.mode||"none"):""}
                }
                NetworkDslSettings{id:dslSettings;objectName:"networkDslSettings";width:parent.width;visible:pane.currentTab==="dsl";profile:pane.profileType==="dsl"?pane.selected:null;draft:pane.extraDraft.dsl??{};devices:pane.owner.devices
                    onChanged:changes=>{for(const k of Object.keys(changes))pane.patch("dsl",k,changes[k])};onPasswordModified:pane.dirty=true
                }
                NetworkPppSettings{id:pppSettings;objectName:"networkPppSettings";width:parent.width;visible:pane.currentTab==="ppp";profile:pane.profileType==="dsl"?pane.selected:null;draft:pane.extraDraft.ppp??{}
                    onChanged:changes=>{for(const k of Object.keys(changes))pane.patch("ppp",k,changes[k])}
                }
                NetworkDcbSettings{
                    id:dcbSettings;objectName:"networkDcbSettings";width:parent.width;visible:pane.profileType==="ethernet"&&pane.currentTab==="dcb";record:pane.selected?.dcb??null;draft:pane.extraDraft.dcb??{}
                    onEdited:replacement=>{const next=Object.assign({},pane.extraDraft);next.dcb=replacement;pane.extraDraft=next;pane.dirty=true;}
                }
                NetworkProxySettings{
                    id:proxySettings;objectName:"networkProxySettings";width:parent.width;visible:pane.currentTab==="proxy";owner:pane.owner;profile:pane.selected;draft:pane.extraDraft.proxy??{}
                    onEdited:replacement=>{const next=Object.assign({},pane.extraDraft);next.proxy=replacement;pane.extraDraft=next;pane.dirty=true;}
                }
                Column{
                    width:parent.width;spacing:5;visible:pane.currentTab==="ipv4"
                    NetworkIpEditor{id:ip4;objectName:"networkProfileIpv4";width:parent.width;family:4;onEdited:{pane.touchedIp=Object.assign({},pane.touchedIp,{ipv4:true});pane.dirty=true} onRequiredChangedByUser:v=>pane.patch("ipv4Options","mayFail",!v);onRouteOptionsSaved:changes=>{for(const name of Object.keys(changes))pane.patch("ipv4Options",name,changes[name])}}
                    IpOptions{width:parent.width;group:"ipv4Options"}
                }
                Column{
                    width:parent.width;spacing:5;visible:pane.currentTab==="ipv6"
                    NetworkIpEditor{id:ip6;objectName:"networkProfileIpv6";width:parent.width;family:6;onEdited:{pane.touchedIp=Object.assign({},pane.touchedIp,{ipv6:true});pane.dirty=true} onRequiredChangedByUser:v=>pane.patch("ipv6Options","mayFail",!v);onRouteOptionsSaved:changes=>{for(const name of Object.keys(changes))pane.patch("ipv6Options",name,changes[name])}}
                    IpOptions{width:parent.width;group:"ipv6Options"}
                }
                NetworkHashText{visible:pane.selected?.accessPoint===true;width:parent.width;text:"START OR STOP IN HOTSPOT MODE";font.pixelSize:9;color:Colors.cyan}
                NetworkHashText{visible:pane.selected?.type==="wifi"&&!pane.selected?.accessPoint&&!pane.selected?.active;width:parent.width;text:"CONNECT ON ADAPTER";font.pixelSize:9;color:Colors.cyan}
                Repeater{
                    model:pane.selected?.type==="wifi"&&!pane.selected?.accessPoint&&!pane.selected?.active?pane.readyDevices:[]
                    NetworkSettingsModeButton{required property var modelData;width:parent.width;height:27;textOnly:true;bordered:true;labelText:modelData.name+(modelData.active?" // CURRENTLY CONNECTED":"")
                        selected:pane.selectedDevice===modelData.path;onTriggered:{pane.selectedDevice=modelData.path;pane.confirmActivate=false}}
                }
                NetworkSettingsModeButton{objectName:"networkProfileConnect";visible:pane.selected?.type==="wifi"&&!pane.selected?.accessPoint&&!pane.selected?.active;width:parent.width;height:30;textOnly:true;bordered:true;
                    labelText:pane.confirmActivate?"CONFIRM SWITCH TO THIS PROFILE":pane.activeTarget?.active?"SWITCH CONNECTION":"CONNECT SAVED PROFILE"
                    interactive:!!pane.activeTarget&&!pane.owner.busy&&!pane.owner.outcomeUnknown&&!pane.dirty&&!pane.securityDirty;opacity:interactive?1:.45
                    onTriggered:if(pane.activeTarget.active&&!pane.confirmActivate)pane.confirmActivate=true;else pane.owner.activate(pane.selected,pane.selectedDevice)}
                Row{
                    width:parent.width;height:30;spacing:4;visible:pane.selected?.type==="wifi"&&!pane.selected?.accessPoint&&pane.selected?.active===true
                    NetworkConnectionSatelliteButton{
                        objectName:"networkProfileDisconnect";satelliteObjectName:"networkProfileDisconnectSatellite"
                        disconnecting:true;signalStrength:pane.selectedWifiSignal
                        labelText:pane.confirmDisconnect?"CONFIRM DISCONNECT THIS PROFILE":"DISCONNECT SAVED PROFILE"
                        interactive:!pane.owner.busy&&!pane.owner.outcomeUnknown&&!pane.dirty&&!pane.securityDirty;opacity:interactive?1:.45
                        Accessible.name:labelText
                        Accessible.description:signalPercent<0?"Signal unavailable":"Current signal "+signalPercent+"%"
                        onTriggered:if(pane.confirmDisconnect)pane.owner.disconnect(pane.selected);else pane.confirmDisconnect=true
                    }
                    NetworkHashText{width:Math.max(0,parent.width-parent.children[0].width-parent.spacing);height:parent.height;verticalAlignment:Text.AlignVCenter;wrapMode:Text.Wrap;font.pixelSize:9;color:pane.confirmDisconnect?Colors.red:Colors.cyan;text:pane.confirmDisconnect?"CONFIRM DISCONNECT THIS PROFILE":"DISCONNECT SAVED PROFILE"}
                }
                Row{
                    width:parent.width;height:30;spacing:4
                    SaveButton{objectName:"networkProfileSave";width:32;height:30
                        saved:!pane.dirty&&!pane.owner.busy&&!pane.owner.outcomeUnknown&&!pane.pendingSave&&pane.savedReceiptKey!==""&&pane.savedReceiptKey===pane.deleteKey(pane.selected)
                        available:pane.dirty&&!pane.owner.busy&&!pane.owner.outcomeUnknown&&!pane.pendingSave&&pane.draft()!==null&&(pane.creatingProfile||!pane.securityDirty)
                        Accessible.name:saved?"Saved profile":"Save profile";onSaveRequested:pane.save()}
                    NetworkProfileTrashButton{objectName:"networkProfileTrash";width:32;height:30;visible:!pane.creatingProfile;available:!!pane.selected&&!["bridge","bond","team"].includes(pane.selected.type)&&!pane.selected.active&&!pane.owner.busy&&!pane.owner.outcomeUnknown&&!pane.dirty&&!pane.securityDirty&&!pane.confirmDelete;onClicked:pane.owner.trash(pane.selected)}
                    BurnButton{id:gearBurn;receiptVisualLayer:gearReceipt;objectName:"networkProfileDelete";width:32;height:30
                        visible:!pane.creatingProfile;available:!!pane.pendingDelete||!!pane.selected&&!["bridge","bond","team"].includes(pane.selected.type)&&!pane.selected.active&&!pane.owner.busy&&!pane.owner.outcomeUnknown&&!pane.dirty&&!pane.securityDirty
                        burnTargetKey:pane.pendingDelete?.key??pane.deleteKey(pane.selected);opacity:available?1:.45
                        Accessible.name:burnArmedState?"Confirm forget exact saved profile":"Forget saved profile"
                        onBurnCommitRequested:(key,token)=>pane.deleteClick(key,token)
                    }
                    NetworkHashText{width:Math.max(0,parent.width-108);height:parent.height;verticalAlignment:Text.AlignVCenter;visible:gearBurn.burnState!=="idle"||pane.selected?.active===true;text:pane.selected?.active?"DISCONNECT BEFORE FORGETTING":gearBurn.burnNotice;color:Colors.red;font.pixelSize:9;wrapMode:Text.Wrap}
                }
                ActionButton{objectName:"networkProfileDeleteCancel";visible:pane.confirmDelete;width:parent.width;height:28;label:"CANCEL";accentColor:Colors.red;hoverForegroundColor:Colors.white;keyboardSelectedForegroundColor:Colors.white;washSafePerimeter:true;perimeterGlowEnabled:true;wideGlowEnabled:false;acceptedButtons:Qt.LeftButton;onTriggered:pane.clearDelete()}

            }
        }
        Loader{anchors.fill:parent;active:pane.trashMode;sourceComponent:NetworkProfileTrashPane{owner:pane.owner;profileType:pane.profileType}}
        Loader{anchors.fill:parent;active:pane.creatingHidden
            sourceComponent:NetworkHiddenProfilePane{owner:pane.owner;onCancel:pane.creatingHidden=false}
        }
        NeonScrollBar{id:editBar;flickable:editScroll;geometryHost:body;visible:editScroll.visible&&editScroll.contentHeight>editScroll.height}
    }
    component ProfileToggle: StarCheckModeButton{
        property string caption:""
        property bool checked:false
        signal toggled()
        height:28;textOnly:true;bordered:true;selected:checked;labelText:caption;labelFontSize:10;interactive:enabled;opacity:enabled?1:.45
        onTriggered:toggled()
    }
    component ProfileChoice: Column{
        id:choice
        property string caption:""
        property var choices:[]
        property var value:null
        signal chosen(var value)
        spacing:2
        NetworkHashText{width:parent.width;text:choice.caption;font.pixelSize:9;color:Colors.cyan;wrapMode:Text.Wrap}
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
        ProfileNumber{width:parent.width;caption:"ROUTE METRIC (-1 = automatic)";min:-1;max:4294967295;value:pane.option(options.group,"routeMetric",-1);enabled:pane.selected?.[options.group]?.editable===true;onEditedNumber:v=>pane.patch(options.group,"routeMetric",v)}
    }
    component ProfileField: Column{
        id:field
        property string caption:""
        property alias text:input.text
        property alias maximumLength:input.maximumLength
        property string initialValue:""
        property bool headerStyle:false
        onInitialValueChanged:if(!input.activeFocus)input.text=initialValue
        signal edited()
        spacing:2
        NetworkHashText{visible:!field.headerStyle;width:parent.width;text:field.caption;color:Colors.cyan;font.pixelSize:9;wrapMode:Text.Wrap}
        Rectangle{
            width:parent.width;height:field.headerStyle?23:27;color:field.headerStyle?"transparent":Colors.black;border.width:field.headerStyle?0:1;border.color:input.activeFocus?Colors.magenta:Colors.cyan
            ApolloTextInput{id:input;objectName:field.objectName+"Input";anchors.fill:parent;anchors.margins:field.headerStyle?0:4;color:input.activeFocus&&field.headerStyle?Colors.magenta:Colors.white;font.pixelSize:field.headerStyle?13:11;font.underline:field.headerStyle;verticalAlignment:field.headerStyle?TextInput.AlignVCenter:TextInput.AlignTop;clip:true;selectByMouse:true;maximumLength:1024;Accessible.name:field.caption;onTextEdited:field.edited()}
        }
    }
}
