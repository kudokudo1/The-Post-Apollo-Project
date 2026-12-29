import QtQuick

// Pure presentation state: mode selection never starts audio or grants tools.
ProjectorDock {
    id: dock
    objectName: "musicCreationStationDock"
    buttonObjectName: "postApolloMusicCreationStationButton"
    rearGlowObjectName: "musicCreationStationDockSpectralRear"
    frontGlowObjectName: "musicCreationStationDockSpectralFront"
    entryAccessibleName: "Music Creation Station"
    entryDescription: "Open the Post Apollo Music Creation Station"
    // The shell binds the existing Hi-Fi owner's observed playback scalar.
    // Open is an appearance override, not an audio action.
    property bool blueMode: false
    readonly property string artworkSuffix: menuOpen ? "-open" : blueMode ? "-blue" : ""
    artworkSource: Qt.resolvedUrl("../assets/creation/music/wand-v26-dock" + artworkSuffix + ".svg")
    artworkGlowSource: Qt.resolvedUrl("../assets/creation/music/wand-v26-dock" + artworkSuffix + "-glow.svg")
    artworkInset: 2
    buttonInteractive: true

    // A focused/keyboard-navigated module invokes the exact owner toggle.
    // Do not introduce a new compositor chord or change shared dock focus.
    activeFocusOnTab: true
    Keys.onReturnPressed: event => {
        if (dock.buttonInteractive) dock.toggleRequested();
        event.accepted = true;
    }
    Keys.onEnterPressed: event => {
        if (dock.buttonInteractive) dock.toggleRequested();
        event.accepted = true;
    }
    Keys.onSpacePressed: event => {
        if (dock.buttonInteractive) dock.toggleRequested();
        event.accepted = true;
    }
}
