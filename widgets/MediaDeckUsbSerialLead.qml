import QtQuick
import "MediaDeckRubberProfile.js" as RubberProfile

// USB-C -> RS232 DE-9 adapter cord. The visual identity is deliberately
// independent of USB-C data, AV ports, physical /dev devices and Projector
// commands. Only a future explicit serial owner may give either end a fit.
MediaDeckApolloSongCord {
    id: cable
    layoutConnector:"usb-c-rs232"
    layoutCatalogued:false
    policyRows:[]
    endpointLabel:"USB serial adapter (visual only)"
    firstAccessibilityLabel:"USB-C male serial adapter plug (visual only)"
    secondAccessibilityLabel:"RS232 DE-9 male serial adapter plug (visual only)"
    firstHeadWidth:27
    headWidth:44
    firstHeadLength:62
    headLength:54
    firstDrawDepth:59
    drawDepth:51
    rubberEdge:"#596f76"
    rubberLight:"#cde6e8"
    rubberRoundJacket:RubberProfile.rounded(rubberEdge,rubberLight)
    // No source of socket authority. Both ends are ordinary loose gear.
    portPolicy: ({
        row:key=>null, firstOpen:key=>null, reserve:(key,head)=>false,
        owns:(key,head)=>false, seated:(key,head)=>null,
        nearest:(point,head,limit)=>null, commit:(key,head)=>"",
        retreated:head=>null, busy:()=>false, setActive:(head,active)=>{}, release:head=>{}
    })
    firstPlugArt: Component { MediaDeckSerialPlugArt {serialEnd:false} }
    plugArt: Component { MediaDeckSerialPlugArt {serialEnd:true} }
}
