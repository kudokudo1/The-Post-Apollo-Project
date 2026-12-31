import QtQuick
import "../components"
import "../modules/NetworkReadPolicy.js" as ReadPolicy

Item {
    id:root
    required property var owner
    required property string profileType
    // No copied credentials or profile settings; exact owner summary only.
    readonly property var rows:(owner.trashedProfiles??[]).filter(r=>r.type===profileType)
    property var displayedRows:[]
    onRowsChanged:if(!pendingBurn)displayedRows=rows
    Component.onCompleted:displayedRows=rows
    property var pendingBurn:null
    function same(a,b){return ReadPolicy.exactProfileReceipt(a,b)}
    function eligible(row,action){return !!row&&!row.active&&(action==="restore"?row.trashCanRestore===true:row.trashCanBurn===true)&&!pendingBurn&&!owner.busy&&!owner.outcomeUnknown&&rows.some(r=>same(r,row))}
    function keyFor(row){return row?JSON.stringify([row.owner,row.path,row.id,row.version]):""}
    function commit(button,row,key,token){
        if(!eligible(row,"burn")||key!==keyFor(row)){button.finishBurn(key,token,false,"PROFILE RECEIPT CHANGED // REVIEW");return false;}
        pendingBurn={button:button,row:row,key:key,token:token};
        if(!owner.burnTrashed(row)){pendingBurn=null;button.finishBurn(key,token,false,"BURN REFUSED");return false;}
        return true;
    }
    function restore(row){if(!eligible(row,"restore"))return false;return owner.restore(row);}
    Connections{target:root.owner
        function onSettled(ok,result,action){
            const p=root.pendingBurn;if(action!=="burn-trashed"||!p)return;
            const exact=ok&&result?.id===p.row.id;
            const presentation=exact?receiptLayer.capture(p.button):null;
            const settled=p.button.finishBurn(p.key,p.token,exact,root.owner.notice);
            if(exact&&settled)receiptLayer.showReceipt(presentation);
            root.pendingBurn=null;root.displayedRows=root.rows;
        }
    }
    Column{
        id:heading;anchors{left:parent.left;right:parent.right;top:parent.top} spacing:4
        NetworkHashText{width:parent.width;text:"RECOVERABLE PROFILE TRASH";font.pixelSize:11;color:Colors.white}
        NetworkHashText{width:parent.width;text:"Profiles remain in NetworkManager. Restore resumes original autoconnect; Burn permanently forgets the exact saved profile.";font.pixelSize:9;color:Colors.cyan;wrapMode:Text.Wrap}
        NetworkHashText{width:parent.width;visible:root.owner.trashMissingCount>0;text:root.owner.trashMissingCount+" TRASH RECEIPT(S) MISSING PROFILE // REVIEW REQUIRED";font.pixelSize:9;color:Colors.yellow;wrapMode:Text.Wrap}
    }
    Item{
        id:body;anchors{left:parent.left;right:parent.right;top:heading.bottom;topMargin:5;bottom:parent.bottom}
        ListView{
            id:list;objectName:"networkTrashProfileList";anchors.fill:parent;anchors.rightMargin:bar.reservedExtent;clip:true;spacing:4;model:root.displayedRows
            delegate:Rectangle{
                required property var modelData;required property int index
                width:list.width;height:rowContent.implicitHeight+8;color:Colors.dark;border.width:1;border.color:flame.burnArmedState||flame.burnWorking?Colors.red:Colors.green
                Column{
                    id:rowContent;anchors{left:parent.left;right:parent.right;top:parent.top;margins:4} spacing:3
                    NetworkHashText{literalText:true;width:parent.width;text:ReadPolicy.safeObservedName(modelData.name,"SAVED PROFILE");font.pixelSize:11;color:Colors.white;textFormat:Text.PlainText;elide:Text.ElideRight}
                    NetworkHashText{width:parent.width;text:flame.burnState==="success"?"BURNED // EXACT RECEIPT":modelData.trashState;wrapMode:Text.Wrap;font.pixelSize:9;color:modelData.trashState.startsWith("TRASHED")?Colors.omnitrix:Colors.yellow;textFormat:Text.PlainText}
                    Row{width:parent.width;height:28;spacing:4
                        ActionButton{objectName:"networkTrashRestore_"+index;width:Math.max(60,parent.width-68);height:28;label:"RESTORE";accentColor:Colors.cyan;acceptedButtons:Qt.LeftButton;available:root.eligible(modelData,"restore");onClicked:root.restore(modelData)}
                        BurnButton{id:flame;receiptVisualLayer:receiptLayer;objectName:"networkTrashBurn_"+index;width:30;height:28;available:root.eligible(modelData,"burn")||root.pendingBurn?.button===flame;interactive:available&&!burnWorking;burnTargetKey:root.keyFor(modelData);Accessible.name:"Permanently forget "+ReadPolicy.safeObservedName(modelData.name,"saved profile");onBurnCommitRequested:(key,token)=>root.commit(flame,modelData,key,token)}
                        ActionButton{visible:flame.burnArmedState;objectName:"networkTrashBurnCancel_"+index;width:30;height:28;label:"×";accentColor:Colors.red;hoverForegroundColor:Colors.white;keyboardSelectedForegroundColor:Colors.white;washSafePerimeter:true;perimeterGlowEnabled:true;wideGlowEnabled:false;acceptedButtons:Qt.LeftButton;onClicked:flame.cancelBurn()}
                    }
                }
            }
        }
        BurnReceiptLayer{id:receiptLayer;objectName:"networkProfileTrashBurnReceiptLayer";anchors.fill:parent;z:100}
        NeonScrollBar{id:bar;flickable:list;geometryHost:body;visible:list.contentHeight>list.height}
        NetworkHashText{anchors.centerIn:parent;visible:!root.displayedRows.length&&!root.owner.busy;text:"NO RECOVERABLE PROFILES IN TRASH";font.pixelSize:10;color:Colors.white}
    }
}
