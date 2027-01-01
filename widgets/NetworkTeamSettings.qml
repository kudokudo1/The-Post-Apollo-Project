import QtQuick
import Quickshell
import Quickshell.Io
import "../components"
import "../modules/NetworkReadPolicy.js" as ReadPolicy

Column{
    id:root
    required property var owner
    property var profile:null
    property var draft:({})
    property var devices:[]
    property bool admitted:false
    property bool parentDirty:false
    signal changed(var patch)
    property bool advanced:false
    property string tab:"general"
    property string notice:""
    property var loadedReceipt:null
    property var readingReceipt:null
    property var pickerReceipt:null
    property string rawText:""
    property bool applyingRaw:false
    property bool pickerPending:false
    property bool exitSeen:false
    property bool outputSeen:false
    property bool exitOk:false
    property string pickerOutput:""
    property string pickerFrame:""
    spacing:4
    readonly property bool rawDraft:Object.prototype.hasOwnProperty.call(draft,"rawConfig")
    readonly property bool structuredDirty:Object.keys(draft).some(k=>!["interfaceName","mtu","rawConfig"].includes(k))
    function option(k,f){return Object.prototype.hasOwnProperty.call(draft,k)?draft[k]:(profile?.link?.[k]??f)}
    function allows(k){return admitted&&!!profile&&(profile.link?.editableFields??[]).includes(k)&&(["interfaceName","mtu","rawConfig"].includes(k)||!rawDraft)}
    function set(k,v){const p={};p[k]=v;changed(p);}
    readonly property string runner:option("runner","")
    readonly property bool loadBalancer:runner==="loadbalance"||runner==="lacp"
    readonly property var watcher:option("watcher",{})
    readonly property string watcherKind:watcher?.name??""
    readonly property bool watcherSupported:profile?.link?.watcherEditable===true&&!rawDraft
    function watcherSet(k,v){const next=Object.assign({},watcher);next[k]=v;set("watcher",next)}
    function watcherSelect(kind){if(!kind){set("watcher",{});return;}if(kind===watcherKind)return;set("watcher",{name:kind});}
    function rawValid(s){if(typeof s!=="string"||s.length>8192||s.includes("\u0000"))return false;try{const d=JSON.parse(s||"{}");return d!==null&&typeof d==="object"&&!Array.isArray(d)&&unescape(encodeURIComponent(s)).length<=8192;}catch(_){return false;}}
    readonly property bool valid:!profile||Object.values(draft).every(v=>v!==null&&(typeof v!=="object"||v===null||Object.values(v).every(x=>x!==null)))&&(!rawDraft||rawValid(draft.rawConfig))&&(!Object.prototype.hasOwnProperty.call(draft,"interfaceName")||/^[A-Za-z0-9_.@-]{1,15}$/.test(draft.interfaceName)&&![".",".."].includes(draft.interfaceName))&&(!Object.prototype.hasOwnProperty.call(draft,"minPorts")||draft.minPorts!==0)&&(!Object.prototype.hasOwnProperty.call(draft,"hwaddr")||draft.hwaddr===""||/^(?:[0-9A-F]{2}:){5}[0-9A-F]{2}$/i.test(draft.hwaddr))&&(!Object.prototype.hasOwnProperty.call(draft,"watcher")||!["arp_ping","nsna_ping"].includes(watcherKind)||!!watcher.target_host)
    function receipt(p){return p?{id:p.id,path:p.path,owner:p.owner,version:p.version}:null}
    function cancelFilePicker(){if(CredenzaFilePicker.owns(root))CredenzaFilePicker.cancel(root,false);if(picker.running)picker.running=false;pickerPending=false;pickerDeadline.stop();pickerReceipt=null;pickerFrame="";pickerOutput="";}
    function resetRaw(){cancelFilePicker();readingReceipt=null;loadedReceipt=null;pickerOutput="";rawText=rawDraft?draft.rawConfig:"";notice="";}
    onProfileChanged:resetRaw()
    onVisibleChanged:if(!visible)cancelFilePicker()
    onTabChanged:if(tab!=="raw")cancelFilePicker()
    onAdvancedChanged:if(!advanced)cancelFilePicker()
    function loadRaw(){if(!allows("rawConfig")||structuredDirty||owner.busy||readingReceipt)return;if(profile?.newDraft){rawText="{}";editRaw(rawText);notice="NEW LOCAL JSON DRAFT";return;}readingReceipt=receipt(profile);if(!owner.readTeamConfig(profile))readingReceipt=null;}
    Connections{target:root.owner;function onSettled(ok,result,action){if(action!=="read-team-config")return;const request=root.readingReceipt;root.readingReceipt=null;if(!ReadPolicy.exactProfileReceipt(request,root.receipt(root.profile)))return;if(!ok||!ReadPolicy.exactProfileReceipt(request,result?.teamConfig)){root.notice="TEAM JSON UNAVAILABLE // REFRESH";return;}root.loadedReceipt=request;root.rawText=result.teamConfig.raw;root.notice="LOCAL SOURCE // EDIT AND SAVE EXPLICITLY";}}
    function editRaw(s){rawText=s;set("rawConfig",s)}
    function requestImport(){if(!visible||tab!=="raw"||!allows("rawConfig")||structuredDirty||pickerPending||picker.running||owner.busy)return false;pickerReceipt=receipt(profile);pickerPending=true;exitSeen=false;outputSeen=false;exitOk=false;pickerOutput="";pickerDeadline.restart();
        const exact=pickerReceipt;
        const admitted=CredenzaFilePicker.request(root,{mode:"file",title:"SELECT LOCAL TEAM JSON CONFIGURATION",extensions:["json"]},
            urls=>{if(!visible||tab!=="raw"||!advanced||!allows("rawConfig")||structuredDirty||owner.busy||pickerReceipt!==exact||!ReadPolicy.exactProfileReceipt(exact,receipt(profile))){cancelFilePicker();return;}pickerFrame=JSON.stringify({uri:urls[0]})+"\n";picker.running=true;},
            ()=>{cancelFilePicker();notice="IMPORT CANCELLED // DRAFT UNCHANGED";});
        if(!admitted){cancelFilePicker();notice="FILE PICKER UNAVAILABLE";}
        return admitted;}
    function finishImport(){if(!pickerPending||!exitSeen||!outputSeen)return;const rcp=pickerReceipt;pickerPending=false;pickerReceipt=null;pickerDeadline.stop();let r=null;try{r=JSON.parse(pickerOutput);}catch(_){}pickerOutput="";if(!ReadPolicy.exactProfileReceipt(rcp,receipt(profile))||!visible||tab!=="raw")return;if(!exitOk||r?.ok!==true||!rawValid(r.raw)){notice=r?.code==="CANCELLED"?"IMPORT CANCELLED // DRAFT UNCHANGED":"IMPORT REFUSED // LOCAL JSON OBJECT REQUIRED";return;}loadedReceipt=rcp;editRaw(r.raw);notice="LOCAL JSON LOADED // REVIEW AND SAVE";}
    Timer{id:pickerDeadline;interval:180000;repeat:false;onTriggered:{root.cancelFilePicker();root.notice="IMPORT TIMED OUT // NO CHANGES"}}
    Process{id:picker;objectName:"networkTeamSelectionWorker";command:["/usr/bin/python3","-B",Quickshell.shellPath("scripts/network/team_json_picker.py"),"--inspect-stdin"];stdinEnabled:true;onStarted:{if(root.pickerFrame){write(root.pickerFrame);root.pickerFrame="";}else running=false;}stdout:StdioCollector{onStreamFinished:{if(root.pickerPending){root.pickerOutput=text;root.outputSeen=true;root.finishImport()}}} onExited:(code,status)=>{if(root.pickerPending){root.exitOk=code===0&&status===0;root.exitSeen=true;root.finishImport()}}}
    Component.onDestruction:{cancelFilePicker();rawText="";}
    NetworkHashText{width:parent.width;text:"LEGACY TEAM PROFILE // EDIT ONLY; TEAMD RUNTIME SUPPORT DEPENDS ON HOST";font.pixelSize:9;color:Colors.yellow;wrapMode:Text.Wrap}
    TextField{width:parent.width;field:"interfaceName";caption:"INTERFACE NAME";maxLength:15}
    NetworkControllerMembers{objectName:"networkTeamMembers";width:parent.width;owner:root.owner;profile:root.profile;devices:root.devices;admitted:root.admitted;parentDirty:root.parentDirty}
    NumberField{width:parent.width;field:"mtu";caption:"MTU // BYTES (0 = AUTOMATIC)";low:0;high:65535;fallback:0}
    ModeButton{objectName:"networkTeamAdvanced";width:parent.width;height:28;textOnly:true;bordered:true;labelText:"ADVANCED";selected:root.advanced;onTriggered:root.advanced=!root.advanced}
    Column{width:parent.width;spacing:4;visible:root.advanced
        Row{width:parent.width;height:28;spacing:2
            Repeater{model:[{id:"general",label:"General"},{id:"runner",label:"Runner"},{id:"watcher",label:"Link Watcher"},{id:"raw",label:"Raw JSON"}]
                ModeButton{required property var modelData;objectName:"networkTeamAdvanced_"+modelData.id;width:(parent.width-6)/4;height:28;textOnly:true;bordered:true;labelText:modelData.label;labelFontSize:8;selected:root.tab===modelData.id;onTriggered:root.tab=modelData.id}
            }
        }
        NetworkHashText{width:parent.width;visible:root.tab!=="raw"&&(!root.profile?.link?.structuredEditable||root.rawDraft);text:root.rawDraft?"RAW DRAFT ACTIVE // SAVE OR DISCARD BEFORE STRUCTURED EDIT":"ADVANCED CONFIGURATION // USE RAW JSON";font.pixelSize:9;color:Colors.yellow;wrapMode:Text.Wrap}
        Column{width:parent.width;spacing:3;visible:root.tab==="general"
            NumberField{width:parent.width;field:"notifyPeersCount";caption:"NOTIFY PEERS // COUNT (-1 = DEFAULT)"}
            NumberField{width:parent.width;field:"notifyPeersInterval";caption:"NOTIFY PEERS // INTERVAL (MS; -1 = DEFAULT)"}
            NumberField{width:parent.width;field:"mcastRejoinCount";caption:"MULTICAST REJOIN // COUNT (-1 = DEFAULT)"}
            NumberField{width:parent.width;field:"mcastRejoinInterval";caption:"MULTICAST REJOIN // INTERVAL (MS; -1 = DEFAULT)"}
            TextField{width:parent.width;field:"hwaddr";caption:"DESIRED HARDWARE MAC (EMPTY = DEFAULT)";maxLength:17}
        }
        Column{width:parent.width;spacing:3;visible:root.tab==="runner"
            ChoiceField{width:parent.width;field:"runner";caption:"RUNNER";choices:[{id:"",label:"Default"},{id:"broadcast",label:"Broadcast"},{id:"roundrobin",label:"Round-robin"},{id:"activebackup",label:"Active backup"},{id:"loadbalance",label:"Load balance"},{id:"lacp",label:"LACP"},{id:"random",label:"Random (legacy)"}]}
            ChoiceField{visible:root.runner==="activebackup";width:parent.width;field:"hwaddrPolicy";caption:"HARDWARE MAC POLICY";choices:[{id:"",label:"Default"},{id:"same_all",label:"Same on all"},{id:"by_active",label:"By active port"},{id:"only_active",label:"Only active port"}]}
            Column{visible:root.runner==="lacp";width:parent.width;spacing:3
                Toggle{width:parent.width;field:"active";caption:"LACP ACTIVE / PERIODIC";fallback:true}
                Toggle{width:parent.width;field:"fastRate";caption:"LACP FAST RATE"}
                NumberField{width:parent.width;field:"sysPrio";caption:"SYSTEM PRIORITY (-1 = DEFAULT)";high:65535}
                NumberField{width:parent.width;field:"minPorts";caption:"MINIMUM PORTS (-1 = DEFAULT)";high:255}
                ChoiceField{width:parent.width;field:"aggPolicy";caption:"AGGREGATOR SELECTION";choices:[{id:"",label:"Default"},{id:"lacp_prio",label:"LACP priority"},{id:"lacp_prio_stable",label:"LACP priority stable"},{id:"bandwidth",label:"Bandwidth"},{id:"count",label:"Port count"},{id:"port_options",label:"Port options"}]}
            }
            Column{visible:root.loadBalancer;width:parent.width;spacing:3
                NetworkHashText{width:parent.width;text:"TX HASH";font.pixelSize:9;color:Colors.cyan}
                Grid{width:parent.width;columns:2;spacing:3
                    Repeater{model:["eth","vlan","ipv4","ipv6","ip","l3","tcp","udp","sctp","l4"]
                        StarCheckModeButton{required property string modelData;objectName:"networkTeamHash_"+modelData;width:(parent.width-3)/2;height:25;textOnly:true;bordered:true;labelText:modelData.toUpperCase();labelFontSize:9;selected:(root.option("txHash",[])).includes(modelData);interactive:root.allows("txHash");onTriggered:{const a=root.option("txHash",[]);root.set("txHash",selected?a.filter(x=>x!==modelData):a.concat([modelData]));}}
                    }
                }
                ChoiceField{width:parent.width;field:"txBalancer";caption:"TX BALANCER";choices:[{id:"",label:"None / default"},{id:"basic",label:"Basic"}]}
                NumberField{width:parent.width;visible:root.option("txBalancer","")==="basic";field:"txBalancerInterval";caption:"BALANCER INTERVAL (MS; -1 = DEFAULT)"}
            }
        }
        Column{width:parent.width;spacing:3;visible:root.tab==="watcher"
            NetworkHashText{width:parent.width;visible:!root.watcherSupported;text:"MULTIPLE OR ADVANCED WATCHERS // EDIT RAW JSON";font.pixelSize:9;color:Colors.yellow;wrapMode:Text.Wrap}
            SoulCanvasCombo{objectName:"networkTeamWatcher";width:parent.width;height:28;model:[{id:"",label:"Default / none"},{id:"ethtool",label:"Ethernet"},{id:"arp_ping",label:"IPv4 ARP"},{id:"nsna_ping",label:"IPv6 NDP"}];textRole:"label";currentIndex:model.findIndex(x=>x.id===root.watcherKind);enabled:root.allows("watcher")&&root.watcherSupported;onActivated:i=>root.watcherSelect(model[i].id)}
            NumberField{visible:root.watcherKind==="ethtool";width:parent.width;field:"delay_up";caption:"UP DELAY (MS)";watch:true;low:0;fallback:0}
            NumberField{visible:root.watcherKind==="ethtool";width:parent.width;field:"delay_down";caption:"DOWN DELAY (MS)";watch:true;low:0;fallback:0}
            Column{visible:["arp_ping","nsna_ping"].includes(root.watcherKind);width:parent.width;spacing:3
                NumberField{width:parent.width;field:"interval";caption:"SEND INTERVAL (MS)";watch:true;low:1;fallback:1000}
                NumberField{width:parent.width;field:"init_wait";caption:"INITIAL DELAY (MS)";watch:true;low:0;fallback:0}
                NumberField{width:parent.width;field:"missed_max";caption:"MISSED PACKET LIMIT";watch:true;low:1;fallback:3}
                TextField{width:parent.width;field:"target_host";caption:"TARGET IP ADDRESS";watch:true;maxLength:45}
                TextField{visible:root.watcherKind==="arp_ping";width:parent.width;field:"source_host";caption:"SOURCE IPV4 ADDRESS";watch:true;maxLength:45}
                Toggle{visible:root.watcherKind==="arp_ping";width:parent.width;field:"validate_active";caption:"VALIDATE ACTIVE";watch:true}
                Toggle{visible:root.watcherKind==="arp_ping";width:parent.width;field:"validate_inactive";caption:"VALIDATE INACTIVE";watch:true}
                Toggle{visible:root.watcherKind==="arp_ping";width:parent.width;field:"send_always";caption:"SEND ON STANDBY";watch:true}
            }
        }
        Column{width:parent.width;spacing:3;visible:root.tab==="raw"
            NetworkHashText{width:parent.width;text:root.structuredDirty?"SAVE OR DISCARD STRUCTURED DRAFT FIRST":"RAW TEAM JSON // LOCAL TEXT ONLY, 8192 UTF-8 BYTES";font.pixelSize:9;color:Colors.cyan;wrapMode:Text.Wrap}
            Row{width:parent.width;height:28;spacing:3
                ModeButton{objectName:"networkTeamLoadRaw";width:(parent.width-3)/2;height:28;textOnly:true;bordered:true;labelText:"LOAD JSON";interactive:root.allows("rawConfig")&&!root.structuredDirty&&!root.rawDraft&&!root.owner.busy;onTriggered:root.loadRaw()}
                ModeButton{objectName:"networkTeamImportRaw";width:(parent.width-3)/2;height:28;textOnly:true;bordered:true;labelText:"IMPORT FILE";interactive:root.allows("rawConfig")&&!root.structuredDirty&&!root.pickerPending&&!root.owner.busy;onTriggered:root.requestImport()}
            }
            Rectangle{width:parent.width;height:160;color:Colors.black;border.width:1;border.color:rawInput.activeFocus?Colors.magenta:Colors.cyan
                Flickable{id:rawView;anchors.fill:parent;anchors.margins:4;anchors.rightMargin:4+rawBar.reservedExtent;contentWidth:width;contentHeight:Math.max(height,rawInput.contentHeight+4);clip:true;boundsBehavior:Flickable.StopAtBounds
                    ApolloTextEdit{id:rawInput;objectName:"networkTeamRawJson";width:rawView.width;height:Math.max(rawView.height,contentHeight+4);color:Colors.white;font.pixelSize:10;textFormat:TextEdit.PlainText;wrapMode:TextEdit.WrapAnywhere;selectByMouse:true;readOnly:!root.allows("rawConfig")||root.structuredDirty||(!root.rawDraft&&!root.loadedReceipt);text:root.rawText;onTextChanged:if(text!==root.rawText&&!readOnly)root.editRaw(text)}
                }
                NeonScrollBar{id:rawBar;flickable:rawView;geometryHost:parent;visible:rawView.contentHeight>rawView.height}
            }
            NetworkHashText{width:parent.width;text:root.valid?(root.notice||"SAVE VIA PROFILE SD CARD"):"INVALID DRAFT // CHECK JSON OR REQUIRED VALUES";font.pixelSize:9;color:root.valid?Colors.cyan:Colors.red;wrapMode:Text.Wrap}
        }
    }
    component TextField:Column{id:f;required property string field;required property string caption;property int maxLength:128;property bool watch:false;readonly property bool available:root.allows(watch?"watcher":field);spacing:2;opacity:available?1:.45
        NetworkHashText{width:parent.width;text:f.caption;font.pixelSize:9;color:Colors.cyan;wrapMode:Text.Wrap}
        Rectangle{width:parent.width;height:27;color:Colors.black;border.width:1;border.color:t.activeFocus?Colors.magenta:Colors.cyan;ApolloTextInput{id:t;objectName:"networkTeam_"+f.field;anchors.fill:parent;anchors.margins:4;color:Colors.white;font.pixelSize:11;selectByMouse:true;maximumLength:f.maxLength;readOnly:!f.available;text:String(f.watch?(root.watcher?.[f.field]??""):root.option(f.field,""));onTextEdited:f.watch?root.watcherSet(f.field,text):root.set(f.field,text)}}
    }
    component NumberField:Column{id:n;required property string field;required property string caption;property int low:-1;property int high:2147483647;property int fallback:-1;property bool watch:false;readonly property bool available:root.allows(watch?"watcher":field);readonly property var current:watch?(root.watcher?.[field]??fallback):root.option(field,fallback);spacing:2;opacity:available?1:.45
        function edit(v){if(watch)root.watcherSet(field,v);else root.set(field,v)}
        function step(amount){if(!available)return;let next=Math.max(low,Math.min(high,(Number.isInteger(current)?current:low)+amount));if(field==="minPorts"&&next===0)next=amount>0?1:-1;edit(next)}
        NetworkHashText{width:parent.width;text:n.caption;font.pixelSize:9;color:Colors.cyan;wrapMode:Text.Wrap}
        Row{width:parent.width;height:27;spacing:3
            Rectangle{width:Math.max(30,parent.width-66);height:parent.height;color:Colors.black;border.width:1;border.color:t.activeFocus?Colors.magenta:Colors.cyan;ApolloTextInput{id:t;objectName:"networkTeam_"+n.field;anchors.fill:parent;anchors.margins:4;color:Colors.white;font.pixelSize:11;selectByMouse:true;maximumLength:11;readOnly:!n.available;text:n.current===null?"":String(n.current);onTextEdited:{const v=/^-?\d+$/.test(text)?Number(text):null;n.edit(v!==null&&v>=n.low&&v<=n.high?v:null)}}}
            ResizeButton{objectName:"networkTeam_"+n.field+"Down";width:30;height:27;available:n.available&&n.current!==n.low;direction:"down";contentPadding:3;acceptedButtons:Qt.LeftButton;onResizeRequested:n.step(-1)}
            ResizeButton{objectName:"networkTeam_"+n.field+"Up";width:30;height:27;available:n.available&&n.current!==n.high;direction:"up";contentPadding:3;acceptedButtons:Qt.LeftButton;onResizeRequested:n.step(1)}
        }
    }
    component ChoiceField:Column{id:c;required property string field;required property string caption;required property var choices;spacing:2
        NetworkHashText{width:parent.width;text:c.caption;font.pixelSize:9;color:Colors.cyan}
        SoulCanvasCombo{objectName:"networkTeam_"+c.field;model:c.choices;textRole:"label";width:parent.width;height:28;currentIndex:c.choices.findIndex(x=>x.id===root.option(c.field,""));enabled:root.allows(c.field);onActivated:i=>root.set(c.field,c.choices[i].id)}
    }
    component Toggle:StarCheckModeButton{required property string field;required property string caption;property bool fallback:false;property bool watch:false;objectName:"networkTeam_"+field;height:28;textOnly:true;bordered:true;labelText:caption;labelFontSize:10;selected:watch?(root.watcher?.[field]??fallback):root.option(field,fallback);interactive:root.allows(watch?"watcher":field);onTriggered:watch?root.watcherSet(field,!selected):root.set(field,!selected)}
}
