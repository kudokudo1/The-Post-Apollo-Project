import QtQuick
import "../components"
import qs.services.location
import "SoulAstroObserver.js" as Observer

// Explicit workspace display choice, not the active canvas guide. Only the
// Astro button action reads the already accepted local CPU++ location.
Column{
    id:root
    objectName:"soulWorkspaceBackgroundSettings"
    required property var draft
    signal revealRequested(var item)
    property string notice:""
    spacing:3
    SoulMenuHashText{width:parent.width;text:"WORKSPACE BACKGROUND // OUTSIDE CANVAS";font.pixelSize:10;color:Colors.yellow;elide:Text.ElideRight}
    Grid{
        id:choices;width:parent.width;columns:width<270?2:4;spacing:2
        Repeater{
            model:[{id:"grid",label:"GRID"},{id:"random",label:"RANDOM SKY"},{id:"fixed",label:"ASTRO FIXED"},{id:"live",label:"ASTRO LIVE"}]
            SoulSettingsModeButton{
                id:button
                required property var modelData
                objectName:"soulWorkspaceBackground_"+modelData.id
                width:(choices.width-(choices.columns-1)*choices.spacing)/choices.columns;height:25
                textOnly:true;labelFontSize:9;labelText:modelData.label;selected:root.draft.workspaceBackground.mode===modelData.id
                activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                onActiveFocusChanged:if(activeFocus)root.revealRequested(button)
                function choose(){
                    const mode=modelData.id;
                    if(mode==="grid"||mode==="random"){root.draft.setWorkspaceBackground({mode:mode});root.notice="";return;}
                    if(mode==="live"){root.draft.setWorkspaceBackground({mode:"live",observer:"cpu"});root.notice="FOLLOWS ACCEPTED APOLLO CONSOLE LOCATION WHEN WORKSPACE VISIBLE";return;}
                    const place=Observer.admittedPlace(PlaceRegistry.storageState,PlaceRegistry.effectivePlace);
                    if(!place){root.notice="APOLLO CONSOLE LOCATION UNAVAILABLE // FIXED NOT CHANGED";return;}
                    const guide=Observer.draftGuide("fixed",place,new Date().toISOString().slice(0,19));
                    if(root.draft.setWorkspaceBackground(guide))root.notice="PINNED ACCEPTED APOLLO CONSOLE LOCATION AND UTC IN LOCAL WORKSPACE";
                }
                onTriggered:choose()
                Keys.onReturnPressed:choose()
                Keys.onSpacePressed:choose()
            }
        }
    }
    Row{
        width:parent.width;height:25;spacing:2;visible:["fixed","live"].includes(root.draft.workspaceBackground.mode)
        SoulSettingsModeButton{
            objectName:"soulWorkspaceIssToggle";width:Math.max(0,parent.width-76);height:25;textOnly:true;labelFontSize:10;labelText:"ISS TRACKER";selected:root.draft.workspaceIssEnabled
            activeFocusOnTab:visible;onTriggered:root.draft.setWorkspaceIss(!selected)
        }
        SoulSettingsModeButton{resetArtwork:true;objectName:"soulWorkspaceIssRetry";width:74;height:25;textOnly:true;labelFontSize:9;labelText:"RETRY GP";enabled:root.draft.workspaceIssEnabled;onTriggered:root.draft.requestWorkspaceIssRetry()}
    }
    Row{
        width:parent.width;height:25;spacing:3;visible:root.draft.workspaceIssEnabled&&["fixed","live"].includes(root.draft.workspaceBackground.mode)
        SoulDependencySetupButton{id:dependencySetup;objectName:"soulWorkspaceIssDependencySetup";width:Math.min(105,parent.width*.48);height:parent.height}
        SoulMenuHashText{width:Math.max(0,parent.width-dependencySetup.width-3);height:parent.height;font.pixelSize:9;color:Colors.cyan;verticalAlignment:Text.AlignVCenter;elide:Text.ElideRight;text:dependencySetup.status==="review-requested"?"REVIEW TERMINAL REQUESTED":dependencySetup.status==="ready"?"SYSTEM IMPORT VERIFIED":dependencySetup.status||"FEDORA PACKAGE SETUP"}
    }
    SoulMenuHashText{
        objectName:"soulWorkspaceBackgroundStatus";width:parent.width;wrapMode:Text.Wrap;font.pixelSize:9;color:Colors.cyan
        text:root.notice|| (root.draft.workspaceBackground.mode==="fixed"?"FIXED LOCAL OBSERVER • "+root.draft.workspaceBackground.utc+" UTC":root.draft.workspaceBackground.mode==="live"?"LIVE APOLLO CONSOLE OBSERVER REFERENCE // NO COORDINATES COPIED":"GRID OR PROCEDURAL STARS; ASTRO FIXED PINS ACCEPTED APOLLO CONSOLE LOCATION AND UTC; LIVE FOLLOWS APOLLO CONSOLE.")
    }
}
