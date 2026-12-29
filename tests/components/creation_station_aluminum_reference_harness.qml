import QtQuick
import "../../components" as Shared
import "../../widgets" as Widgets

Window {
    width:344;height:124;visible:true;color:"#19171f"
    Shared.HifiBrushedCapTexture {
        objectName:"aluminumSource"
        x:8;y:8;width:160;height:108
        metal:Shared.Colors.hifiBrushedKeyBase(Shared.Colors.black)
    }
    Widgets.CreationStationTexturePattern {
        objectName:"aluminumDraft"
        x:176;y:8;width:160;height:108
        parameters:{return {id:"layer-1",pattern:"aluminum",density:1000,strength:1000,mottle:0,
            angle:0,opacity:1000,scale:100,bend:0,seed:0,tintHue:0,tintStrength:0}}
    }
}
