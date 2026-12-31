import QtQuick
import "../components"

// Typed DCB editor for one exact NetworkManager profile. Edits are local
// draft receipts; the existing versioned profile owner is the only writer.
Column {
    id:root
    required property var record
    property var draft:({})
    signal edited(var replacement)
    property string openOptions:""
    property var suspendedDraft:({})
    spacing:4
    readonly property bool applicable:record?.applicable===true&&record?.editable===true
    readonly property bool masterChecked:applicable&&(draft?.enabled??record?.enabled??record?.configured??false)===true
    readonly property bool hasDraft:Object.keys(draft??{}).length>0
    readonly property var rows:[
        {id:"fcoe",title:"FCoE",flag:"app-fcoe-flags",priority:"app-fcoe-priority",options:"fcoe"},
        {id:"iscsi",title:"iSCSI",flag:"app-iscsi-flags",priority:"app-iscsi-priority",options:""},
        {id:"fip",title:"FIP",flag:"app-fip-flags",priority:"app-fip-priority",options:""},
        {id:"flow",title:"Flow Control",flag:"priority-flow-control-flags",priority:"",options:"flow"},
        {id:"groups",title:"Priority Groups",flag:"priority-group-flags",priority:"",options:"groups"}
    ]
    readonly property var pgFields:["priority-group-id","priority-group-bandwidth","priority-bandwidth","priority-strict-bandwidth","priority-traffic-class"]
    function zeros(){return [0,0,0,0,0,0,0,0]}
    function field(key,fallback){return Object.prototype.hasOwnProperty.call(draft??{},key)?draft[key]:(record?.fields?.[key]??fallback)}
    function array(key){const v=field(key,zeros());return Array.isArray(v)&&v.length===8?v:zeros()}
    function flags(row){return Number(field(row.flag,0))||0}
    function enabledRow(row){return masterChecked&&(flags(row)&1)!==0}
    function submit(next){if(!applicable)return false;edited(next);return true}
    function setMaster(on){
        if(!applicable||on===masterChecked)return false;
        if(!on){suspendedDraft=Object.assign({},draft??{});openOptions="";return submit({enabled:false});}
        const next=Object.assign({},suspendedDraft,{enabled:true});return submit(next);
    }
    function nextDraft(){return Object.assign({},draft??{},{enabled:true})}
    function setFlag(row,bit){
        if(!masterChecked||(bit!==1&&!enabledRow(row)))return false;
        const next=nextDraft(),old=flags(row);
        let value=old^bit;
        if(bit===1&&!(value&1))value=0;
        next[row.flag]=value;
        if(!(value&1)){
            if(row.priority)next[row.priority]=-1;
            if(row.id==="flow")next["priority-flow-control"]=zeros();
            if(row.id==="groups")for(const k of pgFields)next[k]=zeros();
            if(openOptions===row.options)openOptions="";
        }else if(!(old&1)&&row.id==="groups"){
            // Native libnm requires a valid 100% group-bandwidth total.
            // Default all priorities to group 0, priority 0 receives 100%.
            next["priority-group-id"]=zeros();next["priority-group-bandwidth"]=[100,0,0,0,0,0,0,0];
            next["priority-bandwidth"]=[100,0,0,0,0,0,0,0];
            next["priority-strict-bandwidth"]=zeros();next["priority-traffic-class"]=zeros();
        }
        return submit(next);
    }
    function setPriority(row,v){if(!enabledRow(row)||!row.priority||!Number.isInteger(v)||v< -1||v>7)return false;let next=nextDraft();next[row.priority]=v;return submit(next)}
    function setFcoeMode(v){if(!enabledRow(rows[0])||!["fabric","vn2vn"].includes(v))return false;let next=nextDraft();next["app-fcoe-mode"]=v;return submit(next)}
    function setArray(key,index,value){if(!Number.isInteger(index)||index<0||index>7)return false;
        if(key==="priority-flow-control"?!enabledRow(rows[3]):(!pgFields.includes(key)||!enabledRow(rows[4])))return false;
        let next=nextDraft(),arr=array(key).slice();arr[index]=value;next[key]=arr;return submit(next)}
    function toggleOptions(id){if(!enabledRow(rows.find(r=>r.id===id)))return;openOptions=openOptions===id?"":id}
    readonly property int groupTotal:array("priority-group-bandwidth").reduce((n,v)=>n+(Number.isInteger(v)?v:0),0)
    readonly property bool groupSharesValid:rows.length>0&&(()=>{const ids=array("priority-group-id"),shares=array("priority-bandwidth");for(let group=0;group<8;group++){let sum=0,count=0;for(let i=0;i<8;i++)if(ids[i]===group){count++;if(!Number.isInteger(shares[i]))return false;sum+=shares[i];}if(count&&sum!==100)return false;}return true;})()
    readonly property bool valid:!hasDraft||!masterChecked||(
        Object.values(draft).every(v=>v!==null&&(!Array.isArray(v)||v.every(x=>Number.isInteger(x))))
        &&(!enabledRow(rows[4])||(groupTotal===100&&groupSharesValid)))
    onRecordChanged:{openOptions="";suspendedDraft={}}
    readonly property var priorityChoices:[{id:-1,label:"Auto"},...Array.from({length:8},(_,i)=>({id:i,label:String(i)}))]
    readonly property var groupChoices:[...Array.from({length:8},(_,i)=>({id:i,label:String(i)})),{id:15,label:"15"}]
    readonly property var trafficChoices:Array.from({length:8},(_,i)=>({id:i,label:String(i)}))
    readonly property real gap:2
    readonly property real room:Math.max(0,width-5*gap)
    readonly property real nameW:Math.floor(room*.24)
    readonly property real flagW:Math.floor(room*.125)
    readonly property real priorityW:Math.floor(room*.15)
    readonly property real optionsW:Math.max(0,room-nameW-flagW*3-priorityW)
    NetworkHashText{
        width:parent.width;visible:!root.applicable
        text:"DCB DOES NOT APPLY TO THIS LINK TYPE";color:Colors.cyan;font.pixelSize:10;wrapMode:Text.Wrap
    }
    ModeButton{
        objectName:"networkDcbMaster";visible:root.applicable;width:parent.width;height:30;textOnly:true;bordered:true
        selected:root.masterChecked;labelText:(selected?"[✓] ":"[ ] ")+"Use Data Center Bridging (DCB) for this connection"
        labelFontSize:Math.max(7,Math.min(10,Math.floor(width/29)));labelMaximumWidth:Math.max(1,width-6)
        Accessible.name:"Use Data Center Bridging (DCB) for this connection"
        onTriggered:root.setMaster(!selected)
    }
    Row{
        visible:root.applicable;width:parent.width;spacing:root.gap
        Repeater{model:[{label:"",w:root.nameW},{label:"Enable",w:root.flagW},{label:"Advertise",w:root.flagW},{label:"Willing",w:root.flagW},{label:"Priority",w:root.priorityW},{label:"Options",w:root.optionsW}]
            NetworkHashText{required property var modelData;width:modelData.w;height:18;text:modelData.label;font.pixelSize:Math.max(6,Math.min(9,Math.floor(width/Math.max(1,text.length)*1.5)));color:Colors.cyan;horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter;elide:Text.ElideRight}
        }
    }
    Repeater{
        model:root.applicable?root.rows:[]
        Row{
            id:line;required property var modelData
            objectName:"networkDcbRow_"+modelData.id;width:root.width;height:31;spacing:root.gap
            NetworkHashText{width:root.nameW;height:parent.height;text:line.modelData.title;color:root.masterChecked?Colors.white:Colors.cyan;font.pixelSize:9;wrapMode:Text.WordWrap;verticalAlignment:Text.AlignVCenter}
            Repeater{model:[{bit:1,label:"Enable"},{bit:2,label:"Advertise"},{bit:4,label:"Willing"}]
                ModeButton{required property var modelData;width:root.flagW;height:26;anchors.verticalCenter:parent.verticalCenter;objectName:"networkDcbFlag_"+line.modelData.id+"_"+modelData.bit;textOnly:true;bordered:true;selected:(root.flags(line.modelData)&modelData.bit)!==0;labelText:selected?"[✓]":"[ ]";labelFontSize:9;interactive:root.masterChecked&&(modelData.bit===1||root.enabledRow(line.modelData));opacity:interactive?1:.4;Accessible.name:line.modelData.title+" "+modelData.label;onTriggered:root.setFlag(line.modelData,modelData.bit)}
            }
            Item{
                width:root.priorityW;height:parent.height
                SoulCanvasCombo{objectName:"networkDcbPriority_"+line.modelData.id;anchors{left:parent.left;right:parent.right;verticalCenter:parent.verticalCenter}height:26;implicitWidth:root.priorityW;visible:!!line.modelData.priority;enabled:root.enabledRow(line.modelData);model:root.priorityChoices;textRole:"label";currentIndex:root.priorityChoices.findIndex(v=>v.id===root.field(line.modelData.priority,-1));onActivated:i=>root.setPriority(line.modelData,root.priorityChoices[i].id)}
                NetworkHashText{anchors.fill:parent;visible:!line.modelData.priority;text:"—";font.pixelSize:10;color:Colors.cyan;horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter}
            }
            Item{
                width:root.optionsW;height:parent.height
                SoulCanvasCombo{objectName:"networkDcbFcoeMode";anchors{left:parent.left;right:parent.right;verticalCenter:parent.verticalCenter}height:26;implicitWidth:root.optionsW;visible:line.modelData.options==="fcoe";enabled:root.enabledRow(line.modelData);model:[{id:"fabric",label:"Fabric"},{id:"vn2vn",label:"VN2VN"}];textRole:"label";currentIndex:root.field("app-fcoe-mode","fabric")==="vn2vn"?1:0;onActivated:i=>root.setFcoeMode(i===0?"fabric":"vn2vn")}
                ModeButton{objectName:"networkDcbOptions_"+line.modelData.id;anchors{left:parent.left;right:parent.right;verticalCenter:parent.verticalCenter}height:26;visible:line.modelData.options==="flow"||line.modelData.options==="groups";textOnly:true;bordered:true;labelText:"Options";labelFontSize:9;selected:root.openOptions===line.modelData.id;interactive:root.enabledRow(line.modelData);opacity:interactive?1:.4;onTriggered:root.toggleOptions(line.modelData.id)}
                NetworkHashText{anchors.fill:parent;visible:!line.modelData.options;text:"—";font.pixelSize:10;color:Colors.cyan;horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter}
            }
        }
    }
    Column{
        width:parent.width;spacing:4;visible:root.masterChecked&&root.openOptions==="flow"&&root.enabledRow(root.rows[3])
        Rectangle{width:parent.width;height:1;color:Colors.rose}
        NetworkHashText{width:parent.width;text:"FLOW CONTROL // ENABLE PER PRIORITY";font.pixelSize:10;color:Colors.cyan;wrapMode:Text.Wrap}
        Row{width:parent.width;spacing:2
            Repeater{model:8;Column{required property int index;width:Math.floor((parent.width-14)/8);spacing:2
                NetworkHashText{width:parent.width;text:String(index);font.pixelSize:10;color:Colors.cyan;horizontalAlignment:Text.AlignHCenter}
                ModeButton{objectName:"networkDcbFlow_"+index;width:parent.width;height:28;textOnly:true;bordered:true;selected:root.array("priority-flow-control")[index]===1;labelText:selected?"[✓]":"[ ]";labelFontSize:9;onTriggered:root.setArray("priority-flow-control",index,selected?0:1)}
            }}
        }
    }
    Column{
        width:parent.width;spacing:4;visible:root.masterChecked&&root.openOptions==="groups"&&root.enabledRow(root.rows[4])
        Rectangle{width:parent.width;height:1;color:Colors.rose}
        NetworkHashText{width:parent.width;text:"PRIORITY GROUPS // PER-PRIORITY CONFIGURATION";font.pixelSize:10;color:Colors.cyan;wrapMode:Text.Wrap}
        Row{width:parent.width;spacing:2
            Repeater{model:["Priority","Group","BW %","Strict","Class"];NetworkHashText{telemetry:true;required property string modelData;width:Math.floor((parent.width-8)/5);height:18;text:modelData;font.pixelSize:9;color:Colors.cyan;horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter}}
        }
        Repeater{model:8
            Row{id:priorityRow;required property int index;width:parent.width;spacing:2;height:27
                readonly property real cell:Math.floor((width-8)/5)
                NetworkHashText{width:priorityRow.cell;height:27;text:String(priorityRow.index);font.pixelSize:10;color:Colors.white;horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter}
                SoulCanvasCombo{objectName:"networkDcbGroupId_"+priorityRow.index;width:priorityRow.cell;height:27;implicitWidth:priorityRow.cell;model:root.groupChoices;textRole:"label";currentIndex:root.groupChoices.findIndex(v=>v.id===root.array("priority-group-id")[priorityRow.index]);onActivated:i=>root.setArray("priority-group-id",priorityRow.index,root.groupChoices[i].id)}
                DcbNumber{objectName:"networkDcbPriorityBandwidth_"+priorityRow.index;width:priorityRow.cell;value:root.array("priority-bandwidth")[priorityRow.index];onChanged:v=>root.setArray("priority-bandwidth",priorityRow.index,v)}
                ModeButton{objectName:"networkDcbStrict_"+priorityRow.index;width:priorityRow.cell;height:27;textOnly:true;bordered:true;selected:root.array("priority-strict-bandwidth")[priorityRow.index]===1;labelText:selected?"[✓]":"[ ]";labelFontSize:9;onTriggered:root.setArray("priority-strict-bandwidth",priorityRow.index,selected?0:1)}
                SoulCanvasCombo{objectName:"networkDcbTrafficClass_"+priorityRow.index;width:priorityRow.cell;height:27;implicitWidth:priorityRow.cell;model:root.trafficChoices;textRole:"label";currentIndex:root.array("priority-traffic-class")[priorityRow.index];onActivated:i=>root.setArray("priority-traffic-class",priorityRow.index,root.trafficChoices[i].id)}
            }
        }
        NetworkHashText{telemetry:true;width:parent.width;text:"GROUP BANDWIDTH // "+root.groupTotal+" / 100%";font.pixelSize:10;color:root.groupTotal===100?Colors.omnitrix:Colors.yellow;wrapMode:Text.Wrap}
        Row{width:parent.width;spacing:2
            Repeater{model:8;Column{required property int index;width:Math.floor((parent.width-14)/8);spacing:2
                NetworkHashText{width:parent.width;text:String(index);font.pixelSize:10;color:Colors.cyan;horizontalAlignment:Text.AlignHCenter}
                DcbNumber{objectName:"networkDcbGroupBandwidth_"+index;width:parent.width;value:root.array("priority-group-bandwidth")[index];onChanged:v=>root.setArray("priority-group-bandwidth",index,v)}
            }}
        }
        NetworkHashText{telemetry:true;visible:!root.valid;width:parent.width;text:"Allocate exactly 100% group bandwidth and 100% of priority shares for each assigned normal group before saving.";font.pixelSize:9;color:Colors.yellow;wrapMode:Text.Wrap}
    }
    component DcbNumber: Rectangle{
        id:field;property var value:0;signal changed(var value)
        height:27;color:Colors.dark;border.width:1;border.color:input.activeFocus?Colors.magenta:Colors.rose
        onValueChanged:if(!input.activeFocus)input.text=value===null?"":String(value)
        Component.onCompleted:input.text=value===null?"":String(value)
        ApolloTextInput{id:input;objectName:field.objectName+"Input";anchors.fill:parent;anchors.margins:3;color:Colors.white;font.pixelSize:10;verticalAlignment:TextInput.AlignVCenter;horizontalAlignment:TextInput.AlignHCenter;clip:true;maximumLength:3;inputMethodHints:Qt.ImhDigitsOnly;selectByMouse:true;onTextEdited:{const n=Number(text);field.changed(/^\d{1,3}$/.test(text)&&n>=0&&n<=100?n:null)}}
    }
}
