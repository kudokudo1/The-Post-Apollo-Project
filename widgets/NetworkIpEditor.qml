import QtQuick
import "../components"

// One draft per saved IP family. Address rows are independent; NetworkManager
// owns one default gateway per family, displayed in the first row only.
Column {
    id:ip
    required property int family
    property bool supported:false
    property string method:""
    property bool ignoreAutoDns:false
    property bool routesEditable:false
    property bool routesOpen:false
    property bool routesTouched:false
    // Route editor is a nested transaction: working rows and checkboxes
    // cannot enter the parent profile draft until its own Save is requested.
    property var acceptedRoutes:[]
    property bool acceptedIgnoreRoutes:false
    property bool acceptedNeverDefault:false
    property bool workIgnoreRoutes:false
    property bool workNeverDefault:false
    property bool routeOptionsEditable:false
    property bool workRoutesTouched:false
    readonly property bool routeDraftValid:routeRows.count===0||routeRows.count<=16&&routeEditValid
    property bool routeEditValid:true
    property bool searchTouched:false
    property bool dhcpTouched:false
    property bool privacyTouched:false
    property bool generationTouched:false
    property int privacy:-1
    property int generation:3
    property int selectedAddress:0
    property int selectedRoute:0
    property bool mayFail:true
    readonly property bool permitsValues:method!=="disabled"&&method!=="link-local"&&method!=="ignore"
    readonly property var choices:[{id:"auto",label:"Automatic"},{id:"manual",label:"Manual"},{id:"link-local",label:"Link-local only"},{id:"shared",label:"Shared to other computers"},{id:"disabled",label:"Disabled"}].concat(family===6?[{id:"dhcp",label:"DHCP only"},{id:"ignore",label:"Ignore"}]:[])
    readonly property var privacyChoices:[{id:-1,label:"Default"},{id:0,label:"Disabled"},{id:1,label:"Prefer public address"},{id:2,label:"Prefer temporary address"}]
    readonly property var generationChoices:[{id:0,label:"EUI-64"},{id:1,label:"Stable privacy"},{id:2,label:"Default or EUI-64"},{id:3,label:"Default"}]
    signal edited()
    signal requiredChangedByUser(bool requiredAddress)
    signal routeOptionsSaved(var patch)
    ListModel {id:addressRows}
    ListModel {id:routeRows}
    function indexFor(list,val){return list.findIndex(c=>c.id===val)}
    function load(row,options){
        if(!row)return;
        supported=row.editable;method=row.method;ignoreAutoDns=row.ignoreAutoDns;
        routesEditable=row.routesEditable!==false;routesOpen=false;routesTouched=false;workRoutesTouched=false;
        routeOptionsEditable=options?.editable===true;
        acceptedIgnoreRoutes=options?.ignoreAutoRoutes??false;acceptedNeverDefault=options?.neverDefault??false;
        acceptedRoutes=(row.routes??[]).map(r=>Object.assign({},r));
        searchTouched=false;dhcpTouched=false;privacyTouched=false;generationTouched=false;
        privacy=row.privacy??-1;generation=row.addrGenMode??3;mayFail=options?.mayFail??true;
        addressRows.clear();for(const value of row.addresses??[]){const i=value.lastIndexOf("/");addressRows.append({address:value.slice(0,i),prefix:value.slice(i+1)})}
        if(!addressRows.count)addressRows.append({address:"",prefix:""});
        selectedAddress=0;gateway.text=row.gateway??"";dns.text=(row.dns??[]).join(", ");search.text=(row.dnsSearch??[]).join(", ");dhcp.text=row.dhcpId??"";
        restoreRouteWork();
        selectedRoute=0;
    }
    function parts(s){return s.split(",").map(x=>x.trim()).filter(x=>x.length)}
    function draft(){
        const rows=[];for(let i=0;i<addressRows.count;i++){const r=addressRows.get(i);if(r.address.trim()||r.prefix.trim())rows.push(r.address.trim()+"/"+r.prefix.trim())}
        const d={method:method,addresses:rows,gateway:gateway.text.trim(),dns:parts(dns.text),ignoreAutoDns:ignoreAutoDns};
        if(searchTouched)d.dnsSearch=parts(search.text);
        if(dhcpTouched)d.dhcpId=dhcp.text.trim();
        if(privacyTouched)d.privacy=privacy;
        if(generationTouched)d.addrGenMode=generation;
        if(routesTouched)d.routes=acceptedRoutes.map(r=>Object.assign({},r));
        return d;
    }
    function selectMethod(value){
        if(!supported||value===method)return;
        if(routesOpen)cancelRoutes();
        method=value;
        if(!permitsValues){addressRows.clear();addressRows.append({address:"",prefix:""});gateway.text="";dns.text="";search.text="";searchTouched=true;ignoreAutoDns=false;
            if(routesEditable&&acceptedRoutes.length){acceptedRoutes=[];restoreRouteWork();routesTouched=true;}
        }
        edited();
    }
    function addAddress(){if(addressRows.count<16){addressRows.append({address:"",prefix:""});selectedAddress=addressRows.count-1;edited()}}
    function deleteAddress(){if(!addressRows.count)return;addressRows.remove(Math.max(0,Math.min(selectedAddress,addressRows.count-1)));if(!addressRows.count)addressRows.append({address:"",prefix:""});selectedAddress=Math.min(selectedAddress,addressRows.count-1);edited()}
    function snapshotRoutes(){
        const rows=[];for(let i=0;i<routeRows.count;i++){const r=routeRows.get(i);rows.push({dest:r.dest.trim(),prefix:r.prefix.trim(),nextHop:r.nextHop.trim(),metric:r.metric.trim()})}
        return rows;
    }
    function validateRouteWork(){
        routeEditValid=!workRoutesTouched||snapshotRoutes().every(r=>r.dest.length>0&&/^\d+$/.test(r.prefix)&&Number(r.prefix)<=(family===4?32:128)
            &&(!r.metric||/^-?\d+$/.test(r.metric)&&Number(r.metric)>=-1&&Number(r.metric)<=4294967295));
    }
    function restoreRouteWork(){
        routeRows.clear();for(const r of acceptedRoutes)routeRows.append(Object.assign({},r));
        selectedRoute=0;workIgnoreRoutes=acceptedIgnoreRoutes;workNeverDefault=acceptedNeverDefault;workRoutesTouched=false;validateRouteWork();
    }
    function openRoutes(){restoreRouteWork();routesOpen=true}
    function cancelRoutes(){routesOpen=false;restoreRouteWork()}
    function saveRoutes(){
        if(!routesOpen||!routeDraftValid)return;
        const patch={};
        if(routeOptionsEditable&&workIgnoreRoutes!==acceptedIgnoreRoutes)patch.ignoreAutoRoutes=workIgnoreRoutes;
        if(routeOptionsEditable&&workNeverDefault!==acceptedNeverDefault)patch.neverDefault=workNeverDefault;
        if(workRoutesTouched&&routesEditable&&supported&&permitsValues){
            acceptedRoutes=snapshotRoutes();routesTouched=true;edited();
        }
        acceptedIgnoreRoutes=workIgnoreRoutes;acceptedNeverDefault=workNeverDefault;
        if(Object.keys(patch).length)routeOptionsSaved(patch);
        routesOpen=false;restoreRouteWork();
    }
    onVisibleChanged:if(!visible&&routesOpen)cancelRoutes()
    function addRoute(){if(routeRows.count<16){routeRows.append({dest:"",prefix:"",nextHop:"",metric:"-1"});selectedRoute=routeRows.count-1;workRoutesTouched=true;validateRouteWork()}}
    function deleteRoute(){if(!routeRows.count)return;routeRows.remove(Math.max(0,Math.min(selectedRoute,routeRows.count-1)));selectedRoute=Math.max(0,Math.min(selectedRoute,routeRows.count-1));workRoutesTouched=true;validateRouteWork()}
    spacing:5
    NetworkHashText{width:parent.width;text:"IPv"+ip.family+" METHOD"+(ip.supported?"":" // ADVANCED SETTINGS READ ONLY");font.pixelSize:10;color:Colors.cyan;wrapMode:Text.Wrap}
    SoulCanvasCombo{objectName:"networkIp"+ip.family+"MethodCombo";width:parent.width;height:27;implicitWidth:parent.width;model:ip.choices;textRole:"label";enabled:ip.supported;currentIndex:ip.indexFor(ip.choices,ip.method);onActivated:i=>ip.selectMethod(ip.choices[i].id)}
    NetworkHashText{width:parent.width;text:"ADDRESSES";font.pixelSize:10;color:Colors.cyan}
    Rectangle{
        objectName:"networkIp"+ip.family+"Addresses"
        width:parent.width;height:Math.max(112,Math.min(160,addressRows.count*29+30));color:Colors.black;border.width:1;border.color:Colors.cyan
        Column{anchors.fill:parent;anchors.margins:4;spacing:3
            Row{width:parent.width;spacing:3
                NetworkHashText{width:(parent.width-6)*.40;text:"Address";font.pixelSize:10;color:Colors.cyan}
                NetworkHashText{width:(parent.width-6)*.24;text:ip.family===4?"Netmask":"Prefix";font.pixelSize:10;color:Colors.cyan}
                NetworkHashText{width:(parent.width-6)*.36;text:"Gateway";font.pixelSize:10;color:Colors.cyan}
            }
            Flickable{width:parent.width;height:parent.height-22;clip:true;contentWidth:width;contentHeight:addressColumn.implicitHeight;boundsBehavior:Flickable.StopAtBounds
                Column{id:addressColumn;width:parent.width;spacing:3
                    Repeater{model:addressRows
                        Row{
                            required property int index
                            required property string address
                            required property string prefix
                            width:parent.width;spacing:3
                            IpField{objectName:"networkIp"+ip.family+"Address_"+index;width:(parent.width-6)*.40;value:address;editable:ip.supported&&ip.permitsValues;highlight:ip.selectedAddress===index;caption:"Address";onFocused:ip.selectedAddress=index;onUserEdited:v=>{addressRows.setProperty(index,"address",v);ip.edited()}}
                            IpField{objectName:"networkIp"+ip.family+"Prefix_"+index;width:(parent.width-6)*.24;value:prefix;editable:ip.supported&&ip.permitsValues;highlight:ip.selectedAddress===index;caption:ip.family===4?"Netmask or prefix":"Prefix";onFocused:ip.selectedAddress=index;onUserEdited:v=>{addressRows.setProperty(index,"prefix",v);ip.edited()}}
                            Item{width:(parent.width-6)*.36;height:27
                                IpField{visible:index===0;width:parent.width;objectName:"networkIp"+ip.family+"GatewayCell_"+index;value:gateway.text;editable:ip.supported&&ip.permitsValues;caption:"Default gateway";onFocused:ip.selectedAddress=index;onUserEdited:v=>{gateway.text=v;ip.edited()}}
                                NetworkHashText{visible:index!==0;width:parent.width;text:"—";font.pixelSize:11;color:Colors.white;horizontalAlignment:Text.AlignHCenter}
                            }
                        }
                    }
                }
            }
        }
    }
    // Hidden value carrier; the single editable gateway is in row one above.
    TextInput{id:gateway;objectName:"networkIp"+ip.family+"Gateway";visible:false}
    NetworkHashText{width:parent.width;text:"One default gateway per IP family. Additional next hops belong in Routes.";font.pixelSize:9;color:Colors.cyan;wrapMode:Text.Wrap}
    Row{width:parent.width;height:28;spacing:4
        ActionButton{objectName:"networkIp"+ip.family+"AddAddress";width:(parent.width-4)/2;height:28;label:"ADD";available:ip.supported&&ip.permitsValues&&addressRows.count<16;onTriggered:ip.addAddress()}
        ActionButton{objectName:"networkIp"+ip.family+"DeleteAddress";width:(parent.width-4)/2;height:28;label:"DELETE";accentColor:Colors.red;redDismissPress:true;available:ip.supported&&ip.permitsValues&&addressRows.count>0;onTriggered:ip.deleteAddress()}
    }
    NetworkHashText{width:parent.width;text:"ADDITIONAL DNS SERVERS";font.pixelSize:10;color:Colors.cyan}
    IpField{id:dns;objectName:"networkIp"+ip.family+"Dns";width:parent.width;editable:ip.supported&&ip.permitsValues;caption:"DNS servers (comma-separated)";onUserEdited:ip.edited()}
    NetworkHashText{width:parent.width;text:"ADDITIONAL SEARCH DOMAINS";font.pixelSize:10;color:Colors.cyan}
    IpField{id:search;objectName:"networkIp"+ip.family+"Search";width:parent.width;editable:ip.supported&&ip.permitsValues;caption:"Search domains (comma-separated)";onUserEdited:{ip.searchTouched=true;ip.edited()}}
    NetworkHashText{width:parent.width;text:ip.family===4?"DHCP CLIENT ID":"DHCP DUID";font.pixelSize:10;color:Colors.cyan}
    IpField{id:dhcp;objectName:"networkIp"+ip.family+"DhcpId";width:parent.width;editable:ip.supported;caption:ip.family===4?"DHCP client ID":"DHCP DUID";onUserEdited:{ip.dhcpTouched=true;ip.edited()}}
    StarCheckModeButton{objectName:"networkIp"+ip.family+"AutoDns";width:parent.width;height:28;textOnly:true;bordered:true;interactive:ip.supported&&ip.permitsValues;selected:ip.ignoreAutoDns;labelText:"Ignore automatic DNS";onTriggered:{ip.ignoreAutoDns=!ip.ignoreAutoDns;ip.edited()}}
    StarCheckModeButton{objectName:"networkIp"+ip.family+"Required";width:parent.width;height:28;textOnly:true;bordered:true;interactive:ip.supported;selected:!ip.mayFail;labelText:"Require IP addressing for this connection";labelFontSize:9;onTriggered:{ip.mayFail=!ip.mayFail;ip.requiredChangedByUser(!ip.mayFail)}}
    Column{visible:ip.family===6;width:parent.width;spacing:3
        NetworkHashText{width:parent.width;text:"PRIVACY EXTENSIONS";font.pixelSize:10;color:Colors.cyan}
        SoulCanvasCombo{objectName:"networkIp6Privacy";width:parent.width;height:27;implicitWidth:parent.width;model:ip.privacyChoices;textRole:"label";enabled:ip.supported;currentIndex:ip.indexFor(ip.privacyChoices,ip.privacy);onActivated:i=>{ip.privacy=ip.privacyChoices[i].id;ip.privacyTouched=true;ip.edited()}}
        NetworkHashText{width:parent.width;text:"IPv6 ADDRESS GENERATION MODE";font.pixelSize:10;color:Colors.cyan}
        SoulCanvasCombo{objectName:"networkIp6Generation";width:parent.width;height:27;implicitWidth:parent.width;model:ip.generationChoices;textRole:"label";enabled:ip.supported;currentIndex:ip.indexFor(ip.generationChoices,ip.generation);onActivated:i=>{ip.generation=ip.generationChoices[i].id;ip.generationTouched=true;ip.edited()}}
    }
    ActionButton{objectName:"networkIp"+ip.family+"Routes";width:Math.min(88,parent.width);height:32;label:"ROUTES";selected:ip.routesOpen;onTriggered:if(ip.routesOpen)ip.cancelRoutes();else ip.openRoutes()}
    Column{objectName:"networkIp"+ip.family+"RouteEditor";visible:ip.routesOpen;width:parent.width;spacing:3
        NetworkHashText{width:parent.width;text:ip.routesEditable?"IPv"+ip.family+" ROUTES":"ADVANCED ROUTE ATTRIBUTES // READ ONLY";font.pixelSize:10;color:Colors.cyan;wrapMode:Text.Wrap}
        Rectangle{
            objectName:"networkIp"+ip.family+"RouteTable";width:parent.width;height:Math.max(112,Math.min(160,routeRows.count*30+28));border.width:1;border.color:Colors.cyan;color:Colors.black
            Flickable{anchors.fill:parent;anchors.margins:4;clip:true;contentHeight:routeColumn.implicitHeight;contentWidth:width
                Column{id:routeColumn;width:parent.width;spacing:3
                    Row{width:parent.width;spacing:3
                        Repeater{model:["Address","Prefix","Gateway","Metric"];NetworkHashText{required property string modelData;width:(parent.width-9)/4;text:modelData;font.pixelSize:9;color:Colors.cyan}}
                    }
                    Repeater{model:routeRows
                        Row{id:routeRow;required property int index;required property string dest;required property string prefix;required property string nextHop;required property string metric;width:parent.width;spacing:3
                            Repeater{model:["dest","prefix","nextHop","metric"]
                                IpField{required property string modelData;width:(parent.width-9)/4;objectName:"networkIp"+ip.family+"Route_"+routeRow.index+"_"+modelData;caption:modelData==="dest"?"Address":modelData==="nextHop"?"Gateway":modelData;value:routeRow[modelData];highlight:ip.selectedRoute===routeRow.index;editable:ip.supported&&ip.routesEditable&&ip.permitsValues;onFocused:ip.selectedRoute=routeRow.index;onUserEdited:v=>{routeRows.setProperty(routeRow.index,modelData,v);ip.workRoutesTouched=true;ip.validateRouteWork()}}
                            }
                        }
                    }
                }
            }
        }
        Row{width:parent.width;height:28;spacing:4
            ActionButton{objectName:"networkIp"+ip.family+"AddRoute";width:(parent.width-4)/2;height:28;label:"ADD";available:ip.supported&&ip.routesEditable&&ip.permitsValues&&routeRows.count<16;onTriggered:ip.addRoute()}
            ActionButton{objectName:"networkIp"+ip.family+"DeleteRoute";width:(parent.width-4)/2;height:28;label:"DELETE";accentColor:Colors.red;redDismissPress:true;available:ip.supported&&ip.routesEditable&&ip.permitsValues&&routeRows.count>0;onTriggered:ip.deleteRoute()}
        }
        StarCheckModeButton{objectName:"networkIp"+ip.family+"IgnoreRoutes";width:parent.width;height:28;bordered:true;selected:ip.workIgnoreRoutes;labelText:"Ignore automatically obtained routes";labelFontSize:9;interactive:ip.routeOptionsEditable;onTriggered:ip.workIgnoreRoutes=!ip.workIgnoreRoutes}
        StarCheckModeButton{objectName:"networkIp"+ip.family+"NeverDefault";width:parent.width;height:28;bordered:true;selected:ip.workNeverDefault;labelText:"Use this connection only for resources on this network";labelFontSize:9;interactive:ip.routeOptionsEditable;onTriggered:ip.workNeverDefault=!ip.workNeverDefault}
        NetworkHashText{width:parent.width;text:"SAVE ROUTES TO PROFILE DRAFT // SAVE PROFILE TO APPLY";font.pixelSize:9;color:Colors.cyan;wrapMode:Text.Wrap}
        Row{width:parent.width;height:30;spacing:4
            ActionButton{objectName:"networkIp"+ip.family+"CancelRoutes";width:Math.max(80,parent.width-36);height:30;label:"CANCEL";accentColor:Colors.red;redDismissPress:true;onTriggered:ip.cancelRoutes()}
            SaveButton{objectName:"networkIp"+ip.family+"SaveRoutes";width:32;height:30;available:ip.routeDraftValid;Accessible.name:"Save routes to profile draft";onSaveRequested:ip.saveRoutes()}
        }
    }
    component IpField: Rectangle{
        id:field
        property string caption:""
        property string value:""
        property alias text:input.text
        property bool editable:true
        property bool highlight:false
        signal userEdited(string value)
        signal focused()
        height:27;color:Colors.black;border.width:1;border.color:input.activeFocus?Colors.magenta:highlight?Colors.yellow:Colors.cyan
        TextInput{id:input;objectName:field.objectName+"Input";anchors.fill:parent;anchors.margins:4;text:field.value;color:Colors.white;font.pixelSize:11;clip:true;selectByMouse:true;maximumLength:1024;readOnly:!field.editable;Accessible.name:field.caption;onActiveFocusChanged:if(activeFocus)field.focused();onTextEdited:field.userEdited(text)}
    }
}
