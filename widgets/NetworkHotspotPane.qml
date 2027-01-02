import QtQuick
import "../components"
import "NetworkFavoritePolicy.js" as FavoritePolicy
import qs.services.favorites

// Explicit AP profile management; same NetworkSavedProfileOwner transport.
// Open, Cancel and Save never switch or activate a real adapter.
Item {
    id:pane
    required property var owner
    property var favoriteStore:FavoritesDefaultStore
    signal editRequested(var row)
    property bool creating:false
    property string adapterPath:""
    readonly property var adapter:owner.hotspotDevices.find(d=>d.path===adapterPath)??null
    readonly property bool available:!owner.busy&&!owner.hotspotUnknown
    function cancel(){password.clear();ssid.clear();creating=false;adapterPath="";}
    function begin(){if(!available)return;cancel();creating=true;}
    function save(){
        if(!valid)return;
        const secret=password.text;
        password.clear();
        if(owner.createHotspot(adapter,ssid.text,secret)){creating=false;ssid.clear();}
    }
    readonly property bool valid:available&&creating&&!!adapter&&adapter.ready&&adapter.hotspotCapable&&!!adapter.permanentMac&&ssid.text.length>0&&(/^[ -~]{8,63}$/).test(password.text)
    Component.onCompleted:if(!owner.busy)owner.readHotspots()
    Component.onDestruction:password.clear()
    Flickable {
        id:view;objectName:"networkHotspotScroll";anchors.fill:parent;anchors.rightMargin:bar.visible?bar.reservedExtent:0
        contentWidth:width;contentHeight:body.implicitHeight;clip:true;boundsBehavior:Flickable.StopAtBounds
        Column{
            id:body;width:view.width;spacing:5
            NetworkHashText{width:parent.width;text:"MANAGED ACCESS POINT ADAPTERS";font.pixelSize:11;color:Colors.cyan;wrapMode:Text.Wrap}
            Repeater{model:pane.owner.hotspotDevices
                NetworkHashText{required property var modelData;width:parent.width;literalText:true;font.pixelSize:10;wrapMode:Text.Wrap;color:modelData.hotspotCapable&&modelData.ready?Colors.white:Colors.yellow
                    text:modelData.name+" // "+(!modelData.hotspotCapable?"AP / WPA2 NOT REPORTED":!modelData.permanentMac?"IDENTITY UNAVAILABLE":!modelData.ready?"DISABLED OR UNMANAGED":modelData.active?"IN USE":"READY")}
            }
            NetworkHashText{visible:!pane.owner.hotspotDevices.length;width:parent.width;text:"NO WI-FI ADAPTER OBSERVED";font.pixelSize:10;color:Colors.yellow;wrapMode:Text.Wrap}
            NetworkSettingsModeButton{objectName:"networkHotspotAdd";visible:!pane.creating;width:parent.width;height:30;labelText:"ADD HOTSPOT";textOnly:true;bordered:true;interactive:pane.available&&pane.owner.hotspotDevices.some(d=>d.ready&&d.hotspotCapable&&!!d.permanentMac);opacity:interactive?1:.45;onTriggered:pane.begin()}
            Column{width:parent.width;visible:pane.creating;spacing:4
                NetworkHashText{width:parent.width;text:"NEW HOTSPOT // NOT SAVED";font.pixelSize:10;color:Colors.cyan;wrapMode:Text.Wrap}
                Repeater{model:pane.creating?pane.owner.hotspotDevices.filter(d=>d.ready&&d.hotspotCapable&&!!d.permanentMac):[]
                    NetworkSettingsModeButton{required property var modelData;required property int index;objectName:"networkHotspotAdapter_"+index;width:parent.width;height:28;textOnly:true;bordered:true;labelText:modelData.name;selected:pane.adapterPath===modelData.path;interactive:pane.available;onTriggered:pane.adapterPath=modelData.path}
                }
                NetworkHashText{width:parent.width;text:"NETWORK NAME / SSID";font.pixelSize:10;color:Colors.cyan}
                Rectangle{width:parent.width;height:28;color:Colors.dark;border.width:1;border.color:ssid.activeFocus?Colors.magenta:Colors.cyan
                    ApolloTextInput{id:ssid;objectName:"networkHotspotSsid";anchors.fill:parent;anchors.margins:4;color:Colors.white;maximumLength:32;font.pixelSize:12;clip:true;Accessible.name:"Hotspot network name";enabled:pane.creating&&pane.available}
                }
                NetworkHashText{width:parent.width;text:"WPA2 PERSONAL // AES / CCMP";font.pixelSize:10;color:Colors.cyan}
                Rectangle{width:parent.width;height:28;color:Colors.dark;border.width:1;border.color:password.activeFocus?Colors.magenta:Colors.cyan
                    ApolloTextInput{id:password;objectName:"networkHotspotPassword";anchors.fill:parent;anchors.margins:4;clip:true;color:Colors.white;font.pixelSize:12;echoMode:TextInput.Password;passwordCharacter:"✦";passwordMaskDelay:0;maximumLength:63;selectByMouse:false;inputMethodHints:Qt.ImhHiddenText|Qt.ImhSensitiveData|Qt.ImhNoPredictiveText|Qt.ImhNoAutoUppercase;Accessible.name:"Hotspot password";enabled:pane.creating&&pane.available}
                }
                NetworkHashText{width:parent.width;text:"8–63 password characters. WPA3 AP support is not attested by the adapter inventory. NetworkManager stores credentials.";font.pixelSize:9;color:Colors.yellow;wrapMode:Text.Wrap}
                Row{width:parent.width;spacing:5
                    SaveButton{objectName:"networkHotspotSave";width:42;height:30;available:pane.valid;interactive:available;onSaveRequested:pane.save()}
                    CancelButton{objectName:"networkHotspotCancel";width:parent.width-47;height:30;label:"CANCEL";onTriggered:pane.cancel()}
                }
            }
            Repeater{model:pane.owner.hotspotProfiles
                Rectangle{required property var modelData;required property int index;width:parent.width;height:entry.implicitHeight+10;color:Colors.dark;border.width:1;border.color:Colors.cyan
                    Column{id:entry;anchors{left:parent.left;right:parent.right;top:parent.top;margins:5} spacing:4
                        Row{x:-3;width:parent.width+3;spacing:2
                            NetworkFavoriteButton{id:hotspotFavorite;objectName:"networkHotspotFavorite_"+entry.parent.index;favoriteStore:pane.favoriteStore;favoriteKey:pane.owner.hotspotProfiles.filter(r=>r.id===entry.parent.modelData.id).length===1?FavoritePolicy.profileKey(entry.parent.modelData.id):"";motionActive:view.visible&&entry.parent.y+entry.parent.height>view.contentY&&entry.parent.y<view.contentY+view.height}
                            NetworkHashText{width:Math.max(0,parent.width-hotspotFavorite.width-hotspotGear.width-2*parent.spacing-12);literalText:true;text:entry.parent.modelData.ssid+" // "+entry.parent.modelData.state;font.pixelSize:12;color:entry.parent.modelData.state==="ACTIVE"?Colors.green:Colors.white;wrapMode:Text.Wrap}
                            ModeButton{id:hotspotGear;objectName:"networkHotspotGear_"+entry.parent.index;width:28;height:28;textOnly:true;bordered:true;settingsArtwork:true;labelText:"";interactive:pane.available&&!pane.creating;onTriggered:pane.editRequested(entry.parent.modelData)}
                        }
                        Repeater{model:modelData.active?[]:pane.owner.hotspotDevices.filter(d=>modelData.adapters.includes(d.path))
                            NetworkSettingsModeButton{required property var modelData;required property int index;objectName:"networkHotspotStart_"+entry.parent.index+"_"+index;width:parent.width;height:28;textOnly:true;bordered:true;labelText:modelData.active?"ADAPTER IN USE // "+modelData.name:"START // "+modelData.name;interactive:pane.available&&!pane.creating&&modelData.ready&&!modelData.active;opacity:interactive?1:.45;onTriggered:pane.owner.startHotspot(entry.parent.modelData,modelData)}
                        }
                        NetworkSettingsModeButton{objectName:"networkHotspotStop_"+parent.parent.index;width:parent.width;height:28;visible:entry.parent.modelData.active;textOnly:true;bordered:true;labelText:"STOP HOTSPOT";interactive:pane.available;onTriggered:pane.owner.stopHotspot(entry.parent.modelData)}
                        NetworkHashText{width:parent.width;visible:!entry.parent.modelData.active&&!entry.parent.modelData.adapters.length;text:"NO COMPATIBLE EXACT ADAPTER // REVIEW PROFILE";font.pixelSize:9;color:Colors.yellow;wrapMode:Text.Wrap}
                    }
                }
            }
            NetworkHashText{objectName:"networkHotspotNotice";width:parent.width;text:pane.owner.hotspotNotice;font.pixelSize:10;color:Colors.cyan;wrapMode:Text.Wrap}
            ActionButton{repeatArtwork:true;repeatLifecycle:({phase:pane.owner.hotspotReadPhase??"idle",progress:-1});objectName:"networkHotspotRefresh";width:parent.width;height:30;label:"REFRESH";labelPixelSize:10;accentColor:Colors.yellow;available:!pane.owner.busy&&!pane.creating;onTriggered:pane.owner.readHotspots()}
        }
    }
    NeonScrollBar{id:bar;flickable:view;geometryHost:pane;visible:view.contentHeight>view.height}
}
