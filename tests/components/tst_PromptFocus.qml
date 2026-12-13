import QtQuick
import QtTest
import "../../components" as Shared

Item {
    width: 460
    height: 280
    property int voiceClicks: 0
    property int modeClicks: 0

    Shared.PromptTextEditor {
        id: prompt
        x: 20; y: 60; width: 300; height: 150
    }
    Rectangle {
        id: voice
        x: 20; y: 10; width: 120; height: 36
        MouseArea { anchors.fill: parent; onClicked: voiceClicks++ }
    }
    Rectangle {
        id: mode
        x: 170; y: 10; width: 120; height: 36
        MouseArea { anchors.fill: parent; onClicked: modeClicks++ }
    }
    Rectangle { id: outside; x: 340; y: 60; width: 90; height: 150 }
    TestCase {
        name: "SharedPromptFocus"
        when: windowShown
        function test_release_without_consuming_click() {
            prompt.text = "first line\nsecond line"
            mouseClick(prompt.editor, 12, 12)
            tryCompare(prompt.editor, "activeFocus", true)
            mouseClick(voice, 20, 15)
            tryCompare(prompt.editor, "activeFocus", false)
            compare(voiceClicks, 1)
            compare(prompt.text, "first line\nsecond line")
            mouseClick(prompt.editor, 12, 12)
            tryCompare(prompt.editor, "activeFocus", true)
            mouseClick(mode, 20, 15)
            tryCompare(prompt.editor, "activeFocus", false)
            compare(modeClicks, 1)
            compare(prompt.text, "first line\nsecond line")
            mouseClick(prompt.editor, 12, 12)
            tryCompare(prompt.editor, "activeFocus", true)
            mouseClick(outside, 20, 20)
            tryCompare(prompt.editor, "activeFocus", false)
            mouseClick(prompt.editor, 12, 12)
            tryCompare(prompt.editor, "activeFocus", true)
            keyClick(Qt.Key_Escape)
            tryCompare(prompt.editor, "activeFocus", false)
            compare(prompt.text, "first line\nsecond line")
        }
    }
}
