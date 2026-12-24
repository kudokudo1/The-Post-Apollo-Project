import QtQuick
import "MediaDeckRubberProfile.js" as RubberProfile
import "MediaDeckSerialGeometry.js" as Serial
import "MediaDeckTypedCordPolicy.js" as TypedPolicy

// USB-C -> RS232 DE-9 adapter cord. The visual identity is deliberately
// independent of USB-C data, AV ports, physical /dev devices and Projector
// commands. An explicit visual-only owner may give either matching end a fit.
MediaDeckApolloSongCord {
    id: cable
    layoutConnector:"usb-c-rs232"
    layoutCatalogued:false
    property var visualRegistry:null
    property var previousVisualRegistry:null
    readonly property string connectorKind:Serial.connectorKind
    policyRows:Serial.visualRows(visualRegistry?.allRows ?? [],scaleFactor)
        .concat(Serial.usbVisualRows(visualRegistry?.allRows ?? []))
    onVisualRegistryChanged: {
        if (previousVisualRegistry && previousVisualRegistry!==visualRegistry) {
            for(const plug of [endpointA,endpointB]) {
                const head=plug?.headId,key=plug?.socketKey;
                if(!head)continue;
                const exact=previousVisualRegistry.portableVisualClaims?.[key]===head
                    ? previousVisualRegistry.allRows.find(row=>row.key===key) : null;
                if(previousVisualRegistry.activeHead===head)previousVisualRegistry.activeHead="";
                previousVisualRegistry.release(head);
                if(exact)plug.retirePortableSocket(key,head,exact.seat,exact.angle);
            }
        }
        previousVisualRegistry=visualRegistry;
    }
    Connections {
        target:cable.visualRegistry
        function onPortableVisualSocketRetired(key,head,seat,angle) {
            cable.endpointA?.retirePortableSocket(key,head,seat,angle);
            cable.endpointB?.retirePortableSocket(key,head,seat,angle);
        }
    }
    function kindFor(head) {
        return head===firstId ? "usb-c" : head===secondId ? connectorKind : "";
    }
    function contact(row) {
        return row ? Object.assign({},row,{insertionLip:row.seat,
            extraSeatedOverlap:row.kind==="usb-c"?.55:Serial.seatTravel()}) : null;
    }
    function eligible(row,head){return !!row && row.kind===kindFor(head);}
    function ownsVisual(key,head) {
        return eligible(policyRows.find(row=>row.key===key),head)
            && visualRegistry?.claims?.[key]===head && visualRegistry?.portableVisualClaims?.[key]===head;
    }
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
    // No default registry or transport. Separate head permissions on
    // passive session rows only; neither end can publish an audio/data pair.
    portPolicy: ({
        row:key=>cable.contact(cable.policyRows.find(row=>row.key===key)),
        firstOpen:key=>null,
        reserve:(key,head)=>false,
        owns:(key,head)=>cable.ownsVisual(key,head),
        seated:(key,head)=>cable.ownsVisual(key,head)
            ? cable.contact(cable.visualRegistry?.seated(key,cable.kindFor(head),head)) : null,
        nearest:(point,head,limit)=>cable.kindFor(head) && cable.visualRegistry
            ? cable.contact(TypedPolicy.nearest(cable.policyRows,cable.visualRegistry.claims,point,cable.kindFor(head),head,limit)) : null,
        commit:(key,head)=>cable.kindFor(head) && cable.visualRegistry
            ? cable.visualRegistry.commit(cable.eligible(cable.policyRows.find(row=>row.key===key),head)?key:"",
                cable.kindFor(head),head) : "",
        retreated:head=>null,
        busy:()=>!!cable.visualRegistry?.activeHead,
        setActive:(head,active)=>{
            if(cable.kindFor(head) && cable.visualRegistry && (active||cable.visualRegistry.activeHead===head))
                cable.visualRegistry.activeHead=active?head:"";
        },
        release:head=>{if(cable.kindFor(head))cable.visualRegistry?.release(head);}
    })
    firstPlugArt: Component { MediaDeckSerialPlugArt {serialEnd:false;seated:parent.pinSeated} }
    plugArt: Component { MediaDeckSerialPlugArt {serialEnd:true;seated:parent.pinSeated} }
}
