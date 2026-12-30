import QtQuick
import QtQuick.Window
import "../../widgets" as Soul
Window {
    id:root
    width:300;height:680;visible:true;color:"#160e19"
    property int paneWidth:48
    Soul.SoulLayoutDraft{id:draft}
    Soul.SoulPaneOneContents{
        id:pane
        x:20;y:18;width:root.paneWidth;height:root.height-36
        draft:draft
    }
}
