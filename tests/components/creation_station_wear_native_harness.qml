import QtQuick
import "../../widgets" as W

Window {
    width:940;height:460;visible:true;color:"#16051F"
    W.CreationStationWearDraft{id:wear}
    W.CreationStationWearPane {
        x:15;y:15;width:910;height:430
        draft:wear;eventId:"open"
    }
}
