import QtQuick
import "MediaDeckRubberProfile.js" as RubberProfile
import "MediaDeckSerialGeometry.js" as Serial
import "MediaDeckTypedCordPolicy.js" as TypedPolicy

// USB-C -> RS232 DE-9 adapter cord. The visual identity is deliberately
// independent of USB-C data, AV ports, physical /dev devices and Projector
// commands. An explicit visual-only owner may give the DE9 end a fit.
MediaDeckApolloSongCord {
    id: cable
    layoutConnector:"usb-c-rs232"
    layoutCatalogued:false
    property var visualRegistry:null
    property var previousVisualRegistry:null
    readonly property string connectorKind:Serial.connectorKind
    policyRows:Serial.visualRows(visualRegistry?.allRows ?? [],scaleFactor)
    onVisualRegistryChanged: {
        if (previousVisualRegistry && previousVisualRegistry!==visualRegistry) {
            const key=endpointB?.socketKey;
            const exact=previousVisualRegistry.claims?.[key]===secondId
                ? previousVisualRegistry.allRows.find(row=>row.key===key) : null;
            previousVisualRegistry.release(secondId);
            if(exact)endpointB?.retirePortableSocket(key,secondId,exact.seat,exact.angle);
        }
        previousVisualRegistry=visualRegistry;
    }
    Connections {
        target:cable.visualRegistry
        function onPortableVisualSocketRetired(key,head,seat,angle) {
            cable.endpointB?.retirePortableSocket(key,head,seat,angle);
        }
    }
    function contact(row) {
        return row ? Object.assign({},row,{insertionLip:row.seat,
            extraSeatedOverlap:Serial.seatTravel()}) : null;
    }
    function eligible(row,head){return head===secondId && !!row;}
    endpointLabel:"USB serial adapter (visual only)"
    firstAccessibilityLabel:"USB-C male serial adapter plug (visual only)"
    secondAccessibilityLabel:"RS232 DE-9 male serial adapter plug (visual only)"
    firstHeadWidth:27
    headWidth:Serial.headWidth
    firstHeadLength:62
    headLength:Serial.headLength
    firstDrawDepth:59
    drawDepth:51
    rubberEdge:"#596f76"
    rubberLight:"#cde6e8"
    rubberRoundJacket:RubberProfile.rounded(rubberEdge,rubberLight)
    // No default registry or transport. Only the exact DE9 end may
    // visually fit a compatible row; no USB, HDMI or Ethernet claims.
    portPolicy: ({
        row:key=>cable.contact(cable.policyRows.find(row=>row.key===key)),
        firstOpen:key=>null,
        reserve:(key,head)=>false,
        owns:(key,head)=>cable.eligible(cable.policyRows.find(row=>row.key===key),head)
            && cable.visualRegistry?.claims?.[key]===head,
        seated:(key,head)=>cable.eligible(cable.policyRows.find(row=>row.key===key),head)
            ? cable.contact(cable.visualRegistry?.seated(key,cable.connectorKind,head)) : null,
        nearest:(point,head,limit)=>head===cable.secondId && cable.visualRegistry
            ? cable.contact(TypedPolicy.nearest(cable.policyRows,cable.visualRegistry.claims,point,cable.connectorKind,head,limit)) : null,
        commit:(key,head)=>head===cable.secondId && cable.visualRegistry
            ? cable.visualRegistry.commit(cable.eligible(cable.policyRows.find(row=>row.key===key),head)?key:"",
                cable.connectorKind,head) : "",
        retreated:head=>null,
        busy:()=>!!cable.visualRegistry?.activeHead,
        setActive:(head,active)=>{
            if(head===cable.secondId && cable.visualRegistry && (active||cable.visualRegistry.activeHead===head))
                cable.visualRegistry.activeHead=active?head:"";
        },
        release:head=>{if(head===cable.secondId)cable.visualRegistry?.release(head);}
    })
    firstPlugArt: Component { MediaDeckSerialPlugArt {serialEnd:false} }
    plugArt: Component { MediaDeckSerialPlugArt {serialEnd:true;seated:parent.pinSeated} }
}
