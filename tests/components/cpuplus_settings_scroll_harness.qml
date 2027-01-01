import QtQuick
import QtQuick.Window
import qs.services.connections
import qs.services.hub
import "../../widgets/cpuplus"
Window {
    id: root
    width: 970; height: 420; visible: true
    property int selections: 0
    readonly property int ownerRequests: ConnectionsRegistry.requests + ApolloHubNotesStore.requests
    CpuPlusSettingsAiConnectionsPane { x:20; y:20; width:280; height:210 }
    CpuPlusSettingsConnectionsOverviewPane { x:330; y:20; width:280; height:210 }
    CpuPlusSettingsConnectionsListPane {
        x:640; y:20; width:280; height:210
        onProviderSelected: root.selections++
    }
}
