import QtQuick
import QtTest
import "../../../widgets" as Widgets
import "../../../widgets/messanger" as Social
import "../../../components" as Components

Item {
    width: 530; height: 180
    property int requests: 0
    Widgets.GitHubProjectsArchiveButton {
        id: gitArchive
        x: 30; y: 20; width: 104
        onTriggered: requests++
    }
    Social.IdentityCenterLocalActionButton {
        id: socialArchive
        x: 30; y: 65; width: 118; height: 28
        role: "archive"; label: "ARCHIVE"
        onTriggered: requests++
    }
    Social.IdentityCenterLocalActionButton {
        id: ordinaryManage
        x: 180; y: 65; width: 118; height: 28
        role: "manage"; label: "MANAGE"
    }
    Social.IdentityCenterLocalActionButton {
        id: restore
        x: 330; y: 65; width: 118; height: 28
        role: "refresh"; label: "RESTORE"
    }
    TestCase {
        name: "ArchiveBlue"; when: windowShown
        function test_identity_and_state() {
            const button=gitArchive.children[0];
            compare(button.accentColor,Components.Colors.blue);
            compare(button.idleBorderColor,Components.Colors.blue);
            compare(button.idleContentGlowColor,Components.Colors.blue);
            compare(button.idleForegroundColor,Components.Colors.white);
            compare(button.label,"ARCHIVE");
            gitArchive.armed=true;
            compare(button.label,"CONFIRM");
            compare(button.selectedBorderColor,Components.Colors.blue);
            compare(button.destructive,false);
            compare(socialArchive.roleColor,Components.Colors.blue);
            compare(socialArchive.idleBorderColor,Components.Colors.blue);
            compare(socialArchive.pressedFillColor,Components.Colors.magenta);
            compare(socialArchive.destructive,false);
            compare(ordinaryManage.roleColor,Components.Colors.yellow);
            compare(restore.roleColor,Components.Colors.green);
            // Only synthetic local test signals, no Archive service/store.
            mouseClick(socialArchive,60,14,Qt.LeftButton);
            compare(requests,1);
            mouseClick(gitArchive,50,13,Qt.LeftButton);
            compare(requests,2);
        }
    }
}
