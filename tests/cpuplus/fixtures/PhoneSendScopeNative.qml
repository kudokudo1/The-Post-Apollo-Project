import QtQuick
import QtQuick.Window
import "../../../widgets/cpuplus" as W
import "../../../services/connections/ConnectionsBrokerPolicy.js" as BrokerPolicy
Window {
    id:root
    width:320;height:300;visible:true;color:"#15111e"
    property bool validRequirement:true
    W.CpuPlusPhoneSendScopeReview {
        id:scope
        objectName:"actualPhoneScopeReview"
        x:12;y:12;width:parent.width-24
        requirement:root.validRequirement?BrokerPolicy.requirement("blueferry-phone"):BrokerPolicy.requirement("nasa-firms")
    }
}
