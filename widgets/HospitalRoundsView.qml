import QtQuick
import Quickshell
import qs.components

Item {
    id: root

    required property var roundsService

    property string filterMode: "ATTENTION"
    property int selectedIndex: -1

    readonly property var displayedRooms: {
        const source =
            root.roundsService
            && Array.isArray(root.roundsService.rooms)
            ? root.roundsService.rooms
            : [];

        if (root.filterMode === "ALL")
            return source;

        return source.filter(function(room) {
            return Number((room || {}).attentionRank || 0) > 0;
        });
    }

    readonly property var selectedRoom: {
        if (selectedIndex < 0
                || selectedIndex >= displayedRooms.length)
            return null;

        return displayedRooms[selectedIndex] || null;
    }

    signal roomActivated(var room)

    function shortSha(value) {
        const sha = String(value || "");
        return sha.length > 10 ? sha.slice(0, 10) : sha;
    }

    function stateColor(stateValue) {
        const state = String(stateValue || "").toUpperCase();

        if (state === "DIVERGED" || state === "MISSING")
            return Colors.red;
        if (state === "AHEAD")
            return Colors.orange;
        if (state === "IN_MAIN" || state === "AT_MAIN")
            return Colors.green;

        return Colors.cyan;
    }

    function roomMatchesIdentity(roomValue, identityValue) {
        const room = roomValue || {};
        const identity = identityValue || {};
        const wantedTeam =
            String(identity.team || "").toUpperCase();
        const wantedRepository =
            String(identity.repository || "");
        const wantedFloor =
            Number(identity.floorIndex);

        if (wantedTeam
                && String(
                    room.team || room.branch || ""
                ).toUpperCase() !== wantedTeam)
            return false;

        if (wantedRepository
                && String(room.repository || "")
                   !== wantedRepository)
            return false;

        if (Number.isFinite(wantedFloor)
                && wantedFloor >= 0
                && Number(room.floorIndex) !== wantedFloor)
            return false;

        return !!wantedTeam || !!wantedRepository;
    }

    function ensureSelectedVisible(indexValue) {
        const index = Number(indexValue);

        if (index < 0)
            return;

        Qt.callLater(function() {
            const itemHeight = 96;
            const spacing = 5;
            const top = index * (itemHeight + spacing);
            const bottom = top + itemHeight;
            const viewportTop = roomBoard.contentY;
            const viewportBottom =
                viewportTop + roomBoard.height;

            if (top < viewportTop)
                roomBoard.contentY = top;
            else if (bottom > viewportBottom)
                roomBoard.contentY = Math.max(
                    0,
                    bottom - roomBoard.height
                );
        });
    }

    function selectRoomIdentity(identityValue) {
        const identity = identityValue || {};
        const rooms =
            root.roundsService
            && Array.isArray(root.roundsService.rooms)
            ? root.roundsService.rooms
            : [];
        let match = null;

        for (let i = 0; i < rooms.length; ++i) {
            const room = rooms[i] || {};

            if (roomMatchesIdentity(room, identity)) {
                match = room;
                break;
            }
        }

        if (!match)
            return false;

        if (filterMode !== "ALL"
                && Number(match.attentionRank || 0) <= 0)
            filterMode = "ALL";

        for (let i = 0; i < displayedRooms.length; ++i) {
            if (roomMatchesIdentity(
                    displayedRooms[i] || {},
                    identity)) {
                selectedIndex = i;
                ensureSelectedVisible(i);
                return true;
            }
        }

        return false;
    }

    function selectRoom(index) {
        const requested = Number(index);

        if (requested < 0 || requested >= displayedRooms.length)
            return false;

        selectedIndex = requested;
        return true;
    }

    function activateSelectedRoom() {
        if (!selectedRoom)
            return;

        roomActivated(selectedRoom);
    }

    onDisplayedRoomsChanged: {
        if (displayedRooms.length === 0)
            selectedIndex = -1;
        else if (selectedIndex < 0
                || selectedIndex >= displayedRooms.length)
            selectedIndex = 0;
    }

    component RoundsButton: Rectangle {
        id: button

        property string label: ""
        property bool enabledAction: true
        property bool selectedAction: false

        signal triggered()

        height: 34
        color:
            !enabledAction
            ? Colors.black
            : selectedAction
            ? Colors.yellow
            : mouse.pressed
            ? Colors.orange
            : Colors.black
        border.width:
            selectedAction || mouse.containsMouse
            ? 2 : 1
        border.color:
            !enabledAction
            ? Colors.cyan
            : selectedAction
            ? Colors.orange
            : mouse.containsMouse
            ? Colors.orange
            : Colors.cyan

        GohuText {
            anchors.centerIn: parent
            text: button.label
            font.pixelSize: 11
            color:
                button.selectedAction
                ? Colors.magenta
                : mouse.pressed
                ? Colors.black
                : Colors.cyan
            opacity: button.enabledAction ? 1.0 : 0.34
        }

        MouseArea {
            id: mouse

            anchors.fill: parent
            enabled: button.enabledAction
            hoverEnabled: true
            cursorShape:
                enabled
                ? Qt.PointingHandCursor
                : Qt.ArrowCursor

            onClicked: button.triggered()
        }
    }

    component MetricBox: Rectangle {
        property string label: ""
        property string value: "0"
        property color accent: Colors.cyan

        height: 58
        color: Colors.black
        border.width: 1
        border.color: accent

        Column {
            anchors.centerIn: parent
            spacing: 2

            GohuText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: parent.parent.value
                font.pixelSize: 16
                color: parent.parent.accent
            }

            GohuText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: parent.parent.label
                font.pixelSize: 9
                color: Colors.white
                opacity: 0.72
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Colors.dark
        border.width: 1
        border.color: Colors.magenta

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            hoverEnabled: true

            onWheel: function(wheel) {
                wheel.accepted = true;
            }
        }

        Column {
            anchors {
                fill: parent
                margins: 10
            }
            spacing: 8

            Row {
                width: parent.width
                height: 36
                spacing: 8

                GohuText {
                    width: parent.width - 248
                    anchors.verticalCenter: parent.verticalCenter
                    text:
                        root.roundsService.running
                        ? "ROUNDS // WALKING FLOORS"
                        : "ROUNDS // HOSPITAL BOARD"
                    font.pixelSize: 13
                    color: Colors.magenta
                    elide: Text.ElideRight
                }

                RoundsButton {
                    width: 84
                    label: "ATTENTION"
                    selectedAction: root.filterMode === "ATTENTION"
                    onTriggered: {
                        root.filterMode = "ATTENTION";
                        root.selectedIndex =
                            root.displayedRooms.length > 0 ? 0 : -1;
                    }
                }

                RoundsButton {
                    width: 54
                    label: "ALL"
                    selectedAction: root.filterMode === "ALL"
                    onTriggered: {
                        root.filterMode = "ALL";
                        root.selectedIndex =
                            root.displayedRooms.length > 0 ? 0 : -1;
                    }
                }

                HospitalActionButton {
                    height: Math.min(35, parent.height)
                    compactIcon: "↻"
                    objectName: "hospitalRoundsRefresh"
                    repeatLifecycle: root.roundsService.refreshLifecycle
                    width: 86
                    label:
                        root.roundsService.running
                        ? "ROUNDING"
                        : "REFRESH"
                    enabledAction: !root.roundsService.running
                    onTriggered: root.roundsService.refresh()
                }
            }

            Row {
                width: parent.width
                height: 58
                spacing: 6

                MetricBox {
                    width: (parent.width - 24) / 5
                    label: "FLOORS"
                    value: String(root.roundsService.floorCount)
                    accent: Colors.cyan
                }

                MetricBox {
                    width: (parent.width - 24) / 5
                    label: "ROOMS"
                    value: String(root.roundsService.roomCount)
                    accent: Colors.blue
                }

                MetricBox {
                    width: (parent.width - 24) / 5
                    label: "ATTENTION"
                    value: String(root.roundsService.attentionCount)
                    accent:
                        root.roundsService.attentionCount > 0
                        ? Colors.orange
                        : Colors.green
                }

                MetricBox {
                    width: (parent.width - 24) / 5
                    label: "DIVERGED"
                    value: String(root.roundsService.divergedCount)
                    accent:
                        root.roundsService.divergedCount > 0
                        ? Colors.red
                        : Colors.green
                }

                MetricBox {
                    width: (parent.width - 24) / 5
                    label: "MISSING"
                    value: String(root.roundsService.missingCount)
                    accent:
                        root.roundsService.missingCount > 0
                        ? Colors.red
                        : Colors.green
                }
            }

            Rectangle {
                width: parent.width
                height: 34
                color: Colors.black
                border.width: 1
                border.color:
                    root.roundsService.lastError
                    ? Colors.red
                    : Colors.cyan

                GohuText {
                    anchors {
                        fill: parent
                        margins: 6
                    }

                    text:
                        root.roundsService.lastError
                        ? root.roundsService.lastError
                        : root.roundsService.lastRefreshedAt
                        ? "LAST ROUND // "
                          + root.roundsService.lastRefreshedAt
                        : "ROUNDS NOT RUN"
                    font.pixelSize: 10
                    color:
                        root.roundsService.lastError
                        ? Colors.red
                        : Colors.cyan
                    elide: Text.ElideRight
                }
            }

            Row {
                width: parent.width
                height: parent.height - 152
                spacing: 10

                Rectangle {
                    width: (parent.width - 10) * 0.64
                    height: parent.height
                    color: Colors.black
                    border.width: 1
                    border.color: Colors.orange

                    Flickable {
                        id: roomBoard

                        anchors {
                            fill: parent
                            margins: 6
                        }

                        clip: true
                        contentWidth: width
                        contentHeight: roomColumn.height
                        boundsBehavior: Flickable.StopAtBounds

                        Column {
                            id: roomColumn
                            // The star scrollbar overlays its Flickable; keep
                            // the room cards outside its reserved lane.
                            width: Math.max(
                                0,
                                roomBoard.width
                                - roomBoardScrollbar.reservedExtent
                                - 4
                            )
                            spacing: 5

                            Repeater {
                                model: root.displayedRooms

                                Rectangle {
                                    required property int index
                                    required property var modelData

                                    width: roomColumn.width
                                    height: 96
                                    color:
                                        root.selectedIndex === index
                                        ? Colors.yellow
                                        : Colors.dark
                                    border.width:
                                        root.selectedIndex === index
                                        || roomMouse.containsMouse
                                        ? 2 : 1
                                    border.color:
                                        root.selectedIndex === index
                                        ? Colors.orange
                                        : root.stateColor(modelData.state)

                                    Column {
                                        anchors {
                                            fill: parent
                                            margins: 6
                                        }
                                        spacing: 3

                                        Row {
                                            width: parent.width

                                            GohuText {
                                                width: parent.width * 0.58
                                                text:
                                                    String(
                                                        modelData.floorLabel
                                                        || "FLOOR"
                                                    )
                                                    + " // "
                                                    + String(
                                                        modelData.team
                                                        || "ROOM"
                                                    )
                                                font.pixelSize: 11
                                                color:
                                                    root.selectedIndex === index
                                                    ? Colors.magenta
                                                    : Colors.cyan
                                                elide: Text.ElideRight
                                            }

                                            GohuText {
                                                width: parent.width * 0.42
                                                text:
                                                    String(
                                                        modelData.attentionLabel
                                                        || "CHECK"
                                                    )
                                                    + " // "
                                                    + String(
                                                        modelData.state
                                                        || "UNKNOWN"
                                                    )
                                                font.pixelSize: 11
                                                color:
                                                    root.stateColor(
                                                        modelData.state
                                                    )
                                                horizontalAlignment:
                                                    Text.AlignRight
                                                elide: Text.ElideRight
                                            }
                                        }

                                        GohuText {
                                            width: parent.width
                                            text:
                                                String(
                                                    modelData.responsibility
                                                    || "NO RESPONSIBILITY"
                                                )
                                            font.pixelSize: 10
                                            color: Colors.white
                                            opacity: 0.86
                                            elide: Text.ElideRight
                                        }

                                        GohuText {
                                            width: parent.width
                                            text:
                                                String(
                                                    modelData.branch
                                                    || "NO BRANCH"
                                                )
                                                + " // +"
                                                + String(
                                                    modelData.ahead || 0
                                                )
                                                + " / -"
                                                + String(
                                                    modelData.behind || 0
                                                )
                                                + (
                                                    modelData.head
                                                    ? " // "
                                                      + root.shortSha(
                                                          modelData.head
                                                      )
                                                    : ""
                                                )
                                            font.pixelSize: 10
                                            color: Colors.orange
                                            elide: Text.ElideRight
                                        }

                                        GohuText {
                                            width: parent.width
                                            text:
                                                String(
                                                    modelData.updatedAt
                                                    || "NO TOUCH DATA"
                                                )
                                            font.pixelSize: 9
                                            color: Colors.white
                                            opacity: 0.52
                                            elide: Text.ElideRight
                                        }
                                    }

                                    MouseArea {
                                        id: roomMouse

                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor

                                        onClicked:
                                            root.selectRoom(index)

                                        onDoubleClicked: {
                                            root.selectRoom(index);
                                            root.activateSelectedRoom();
                                        }
                                    }
                                }
                            }

                            GohuText {
                                width: parent.width
                                visible:
                                    !root.roundsService.running
                                    && root.displayedRooms.length === 0
                                text:
                                    root.filterMode === "ATTENTION"
                                    ? "NO ROOMS REQUIRE ATTENTION"
                                    : "NO ROOMS AVAILABLE"
                                font.pixelSize: 11
                                color: Colors.cyan
                                opacity: 0.62
                                horizontalAlignment: Text.AlignHCenter
                            }
                        }
                    }
                    NeonScrollBar {
                        id: roomBoardScrollbar
                        flickable: roomBoard
                        handleStyle: "star"
                        // Optical correction inside the already reserved lane.
                        rightInset: 2
                        visible: roomBoard.visible && scrollable
                    }
                }

                Rectangle {
                    width: (parent.width - 10) * 0.36
                    height: parent.height
                    color: Colors.black
                    border.width: 1
                    border.color: Colors.cyan

                    Column {
                        anchors {
                            fill: parent
                            margins: 8
                        }
                        spacing: 7

                        readonly property var room:
                            root.selectedRoom || ({})

                        GohuText {
                            width: parent.width
                            text:
                                root.selectedRoom
                                ? "ROUND NOTE // "
                                  + String(parent.room.team || "ROOM")
                                : "ROUND NOTE // SELECT ROOM"
                            font.pixelSize: 12
                            color: Colors.magenta
                            elide: Text.ElideRight
                        }

                        Rectangle {
                            width: parent.width
                            height: 1
                            color: Colors.magenta
                            opacity: 0.68
                        }

                        GohuText {
                            width: parent.width
                            text:
                                "FLOOR // "
                                + String(parent.room.floorLabel || "—")
                            font.pixelSize: 10
                            color: Colors.cyan
                            elide: Text.ElideRight
                        }

                        GohuText {
                            width: parent.width
                            text:
                                "REPO // "
                                + String(parent.room.repository || "—")
                            font.pixelSize: 10
                            color: Colors.white
                            elide: Text.ElideRight
                        }

                        GohuText {
                            width: parent.width
                            text:
                                "STATE // "
                                + String(parent.room.state || "—")
                            font.pixelSize: 11
                            color:
                                root.stateColor(parent.room.state)
                            elide: Text.ElideRight
                        }

                        GohuText {
                            width: parent.width
                            text:
                                "RELATION // +"
                                + String(parent.room.ahead || 0)
                                + " / -"
                                + String(parent.room.behind || 0)
                            font.pixelSize: 10
                            color: Colors.orange
                        }

                        GohuText {
                            width: parent.width
                            text:
                                "HEAD // "
                                + (
                                    root.shortSha(parent.room.head)
                                    || "—"
                                )
                            font.pixelSize: 10
                            color: Colors.blue
                            elide: Text.ElideRight
                        }

                        GohuText {
                            width: parent.width
                            text:
                                String(
                                    parent.room.responsibility
                                    || "NO RESPONSIBILITY RECORDED"
                                )
                            font.pixelSize: 11
                            color: Colors.white
                            wrapMode: Text.Wrap
                        }

                        Item {
                            width: 1
                            height: 6
                        }

                        HospitalActionButton {
                            height: Math.min(35, parent.height)
                            compactIcon: "↗"
                            width: parent.width
                            label: "OPEN ROOM"
                            openKey: true
                            accent: Colors.orange
                            enabledAction: !!root.selectedRoom
                            onTriggered: root.activateSelectedRoom()
                        }
                    }
                }
            }
        }
    }
}
