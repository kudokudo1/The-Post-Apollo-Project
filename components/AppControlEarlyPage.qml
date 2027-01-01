import QtQuick
import "AppControlEarlyCatalog.js" as Catalog

// The cold chassis uses the already-owned DesktopEntries and Favorites
// snapshots. No scan, icon grab, task graph, browser or command provider is
// created here; the eventual AppControl owner alone can launch an entry.
Item {
    id: page
    objectName:"appControlEarlyPage"
    required property var host
    required property var applications
    required property var favoriteKeys
    property var presentationForEntry: null
    property bool interactive: true
    readonly property string mode:host.earlyModeIntent==="FAVORITES"?"FAVORITES":"APPS"
    readonly property var catalog:Catalog.build(applications,favoriteKeys,presentationForEntry)
    readonly property var rows:Catalog.filter(catalog,mode,host.earlyQuery)
    readonly property int selectedIndex:Catalog.exactIndex(host.earlyDesktopId,rows)
    readonly property var selectedRow:selectedIndex>=0?rows[selectedIndex]:null
    readonly property bool usefulReady:width>200&&height>120&&search.width>60&&results.width>60
        && (results.count===0&&rows.length===0||results.count>0&&results.contentItem.children.some(child=>child.objectName.startsWith("appControlEarlyRow_")&&child.width>0&&child.height>0))
    onUsefulReadyChanged:if(usefulReady)host.reportEarlyPageReady()
    function selectIndex(i) {
        if(!interactive||i<0||i>=rows.length)return false;
        if(!host.requestEarlyApplication(rows[i].id,false))return false;
        results.positionViewAtIndex(i,ListView.Contain);
        return true;
    }
    function activateSelected() {
        return interactive&&selectedRow&&host.requestEarlyApplication(selectedRow.id,true);
    }
    function chooseMode(next) {
        if(host.requestEarlyMode(next)){search.forceActiveFocus();return true;}
        return false;
    }
    Component.onCompleted:{if(interactive)search.forceActiveFocus();if(usefulReady)host.reportEarlyPageReady()}
    Row {
        anchors.fill:parent;spacing:8
        Column {
            width:110;spacing:8
            Repeater {
                model:[{mode:"FAVORITES",symbol:"(˵✧ᴗ✧˵)"},{mode:"APPS",symbol:"-⋆♱⋆-"}]
                ModeButton {
                    required property var modelData
                    objectName:"appControlEarlyMode_"+modelData.mode
                    width:110;height:55;labelText:modelData.mode;iconText:modelData.symbol
                    selected:page.mode===modelData.mode;interactive:page.interactive
                    activeFocusOnTab:interactive;keyboardActive:activeFocus;keyboardSelected:activeFocus
                    Accessible.role:Accessible.Button;Accessible.name:"Open App Control "+modelData.mode.toLowerCase()
                    Accessible.onPressAction:if(interactive)page.chooseMode(modelData.mode)
                    Keys.onReturnPressed:if(interactive)page.chooseMode(modelData.mode)
                    Keys.onSpacePressed:if(interactive)page.chooseMode(modelData.mode)
                    onTriggered:page.chooseMode(modelData.mode)
                }
            }
        }
        Column {
            width:Math.max(0,parent.width-118);height:parent.height;spacing:5
            GohuText {
                width:parent.width;height:18;color:Colors.magenta;font.pixelSize:11
                text:page.mode==="FAVORITES"?"SAVED APPS // FULL FAVORITES LOADING":"INSTALLED APPS"
                elide:Text.ElideRight
            }
            Rectangle {
                width:parent.width;height:32;color:Colors.black;border.color:Colors.cyan
                ApolloTextInput {
                    id:search;objectName:"appControlEarlySearch"
                    anchors.fill:parent;anchors.margins:5;clip:true
                    color:Colors.white;font.family:"GohuFont 11 Nerd Font Mono";font.pixelSize:12
                    text:page.host.earlyQuery;maximumLength:128;selectByMouse:true
                    enabled:page.interactive;useNativeCaret:true
                    onTextEdited:page.host.requestEarlyQuery(text)
                    Keys.onDownPressed:page.selectIndex(Math.min(page.rows.length-1,page.selectedIndex+1))
                    Keys.onUpPressed:page.selectIndex(page.selectedIndex<=0?page.rows.length-1:page.selectedIndex-1)
                    Keys.onReturnPressed:page.activateSelected()
                    Accessible.name:"Search installed applications"
                }
                GohuText {
                    anchors.fill:search;verticalAlignment:Text.AlignVCenter
                    visible:!search.text&& !search.activeFocus;text:"SEARCH APPS";color:Colors.cyan
                }
            }
            Row {
                width:parent.width;height:Math.max(0,parent.height-106);spacing:6
                ListView {
                    id:results;objectName:"appControlEarlyResults"
                    width:Math.max(0,parent.width-150);height:parent.height
                    clip:true;spacing:3;model:page.rows
                    boundsBehavior:Flickable.StopAtBounds;cacheBuffer:40
                    delegate:ModeButton {
                        required property var modelData
                        required property int index
                        objectName:"appControlEarlyRow_"+index
                        width:ListView.view.width;height:34;textOnly:true;bordered:true
                        labelText:(modelData.favorite?"✦ ":"")+modelData.name
                        labelMaximumWidth:Math.max(1,width-8);labelFontSize:11
                        selected:page.selectedRow?.id===modelData.id
                        interactive:page.interactive
                        Accessible.name:modelData.name
                        onTriggered:page.selectIndex(index)
                    }
                }
                Rectangle {
                    width:144;height:parent.height;color:Colors.dark;border.color:Colors.cyan
                    Column {
                        anchors.fill:parent;anchors.margins:6;spacing:6
                        GohuText{width:parent.width;text:page.selectedRow?.name??"SELECT AN APP";color:Colors.cyan;font.pixelSize:12;wrapMode:Text.Wrap}
                        GohuText{width:parent.width;text:page.selectedRow?.id??"";color:Colors.white;font.pixelSize:9;wrapMode:Text.WrapAnywhere}
                        ActionButton {
                            objectName:"appControlEarlyLaunch"
                            width:parent.width;height:30
                            label:page.host.earlyActivation?"LAUNCH QUEUED":"LAUNCH"
                            available:page.interactive&&!!page.selectedRow&&!page.host.earlyActivation
                            onTriggered:page.activateSelected()
                        }
                        GohuText{width:parent.width;text:"Launch waits for the verified App Control owner.";color:Colors.yellow;font.pixelSize:9;wrapMode:Text.Wrap}
                    }
                }
            }
            GohuText {
                width:parent.width;height:20;elide:Text.ElideRight;font.pixelSize:10
                color:Colors.cyan;text:page.rows.length?String(page.rows.length)+" INSTALLED MATCHES":page.mode==="FAVORITES"?"NO SAVED APPS IN CURRENT INVENTORY":page.catalog.length?"NO INSTALLED APP MATCHES":"NO INSTALLED APPS REPORTED YET"
            }
        }
    }
}
