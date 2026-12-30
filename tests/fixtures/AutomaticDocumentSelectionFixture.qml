import QtQuick
import QtQuick.Window
import "../../components"
import "../../widgets"

Window{
    id:fixture
    width:1250;height:780;visible:true;color:"#14101f"
    property int actionCalls:0
    property int modeCalls:0
    property int instrumentCalls:0
    property bool showPanel:true
    property bool showFinance:false
    property var firstScope:first.documentSelectionOwner
    property var secondScope:second.documentSelectionOwner
    property var financeScope:finance.documentSelectionOwner
    WindowPanelFrame{
        id:first;objectName:"automaticCanonicalFrame"
        x:10;y:10;width:570;height:750;visible:fixture.showPanel
        managed:true;widgetName:"READER";widgetHeading:"READER // CANONICAL"
        fillColor:"#12051d";borderColor:Colors.cyan
        managedBody:Component{
            Column{
                spacing:10
                GohuText {objectName:"rawHeading";width:parent.width;text:"ORDINARY RAW HEADING";font.pixelSize:18;color:Colors.cyan}
                GohuText {objectName:"rawBody";width:parent.width;text:"A plain ordinary GohuText becomes a document fragment automatically, with no per-label conversion.";font.pixelSize:13;wrapMode:Text.WordWrap;color:Colors.white}
                ActionButton {objectName:"ordinaryAction";width:parent.width;height:34;label:"ORDINARY ACTION";onLeftClicked:fixture.actionCalls++}
                ModeButton {objectName:"ordinaryMode";width:parent.width;height:30;textOnly:true;labelText:"ORDINARY MODE";onTriggered:fixture.modeCalls++}
                SelectorSlider {objectName:"protectedSlider";width:parent.width;height:30;selectorProfile:"step";horizontalLayout:true;minimumValue:0;maximumValue:100;currentValue:40;onValueRequested:v=>currentValue=v}
                Item{
                    property string documentSelectionRole:"exclude"
                    width:parent.width;height:20
                    GohuText{objectName:"protectedOutput";text:"PROTECTED OUTPUT MUST NOT COPY";font.pixelSize:12}
                }
                Item {objectName:"blankDismissSurface";width:parent.width;height:32}
                TextInput {objectName:"actualInput";width:parent.width;height:24;text:"PRIVATE EDITOR";selectByMouse:true;color:Colors.white}
                GohuText{objectName:"rawFooter";width:parent.width;text:"ORDINARY RAW FOOTER";font.pixelSize:13;color:Colors.white}
                SelectableGohuText{objectName:"legacySelectable";width:parent.width;text:"EXISTING SELECTABLE WRAPPER";font.pixelSize:12;color:Colors.white}
                Item {
                    property string documentSelectionRole:"owned"
                    width:parent.width;height:50
                    DocumentSelectionScope {id:manual;anchors.fill:parent}
                    GohuText{id:manualLabel;text:"OWNED READER";font.pixelSize:12
                        DocumentSelectionFragment{owner:manual;source:manualLabel;sequence:0}
                    }
                }
            }
        }
    }
    WindowPanelFrame{
        id:second;objectName:"automaticRealTomographFrame"
        x:600;y:10;width:620;height:750;visible:!fixture.showFinance
        managed:true;widgetName:"TOMOGRAPH";widgetHeading:"TOMOGRAPH // OVERVIEW"
        fillColor:"#12051d";borderColor:Colors.magenta
        managedBody:Component{
            TomographSubjectOverview{
                subjectId:"tomograph-self";catalog:[]
                onInstrumentRequested:mode=>fixture.instrumentCalls++
            }
        }
    }
    WindowPanelFrame{
        id:finance;objectName:"automaticRealFinanceFrame"
        x:600;y:10;width:620;height:750;visible:fixture.showFinance
        managed:true;widgetName:"FINANCE";widgetHeading:"FINANCE // MARKET"
        fillColor:"#12051d";borderColor:Colors.omnitrix
        managedBody:Component{
            FinanceMarketPane{objectName:"actualUnconvertedFinanceMarket";marketFeed:null;stocksSessionEnabled:false}
        }
    }
    function findObjectName(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const a=findObjectName(c,name);if(a)return a;}return null;}
    function pointFor(item,x,y){return item.mapToItem(contentItem,x,y);}
}
