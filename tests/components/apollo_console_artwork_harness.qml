import QtQuick
import QtQuick.Window
import "../../components"
import "../../components/SystemResourceRecipe.js" as ResourceRecipe
import "../../modules" as Modules
import "../../widgets/cpuplus" as Cpu
Window {
    width: 520; height: 560; visible: true; color: Colors.black
    property alias consoleOwner: owner
    property alias consoleDock: dock
    property alias favorites: favorites
    QtObject { id: owner; property string displayName: "APOLLO CONSOLE"; property bool menuOpen: false; property int toggles: 0; function toggle() {menuOpen=!menuOpen; toggles++} }
    Modules.Cpu { id: dock; objectName: "actualConsoleDock"; x: 24; y: 24; cpuPlusWindow: owner; width: implicitWidth; height: implicitHeight }
    Cpu.CpuPlusFavoritesHubPane { id: favorites; objectName: "actualFavoritesPane"; x: 110; y: 24; width: 388; height: 470; area: "selector" }
    Cpu.CpuPlusSystemTargetStrip { objectName: "actualSystemTargets"; x: 24; y: 110; width: 76; choices: ResourceRecipe.categories(); onTargetRequested: key => selectedKey=key }
    ModeButton {
        id: systemMode; objectName: "systemModePaintSpecimen"
        x: 24; y: 395; width: 72; height: 50
        customArtwork: true
        customPrimaryGlowSource: modeMark
        onTriggered: selected = !selected
        ApolloConsoleArtwork {
            id: modeMark
            anchors.centerIn: parent; width: 28; height: width
            buttonFaceInk: systemMode.pressed || systemMode.hovered || systemMode.selected
                ? systemMode.primaryColor : "transparent"
        }
    }
    Row { x: 24; y: 510; spacing: 12
        Repeater {
            model: [16,20,24,32,48]
            ApolloConsoleArtwork { required property int modelData; objectName: "sample_"+modelData; width: modelData; height: modelData }
        }
    }
}
