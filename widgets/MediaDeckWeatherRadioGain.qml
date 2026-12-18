import QtQuick
import "../components"

Column {
    id: weatherGain
    property var gainPort: null
    property var plasticMaterial: null
    readonly property var snapshot: gainPort?.receipt ?? null
    readonly property string epoch: snapshot?.epoch ?? ""
    readonly property bool canAdjust: visible && epoch !== "" && gainPort?.busy === false
    readonly property bool sliderHasFocus: visible && fader.activeFocus
    spacing: 1

    onVisibleChanged: if (!visible) {
        fader.cancelStepPreview();
        if (fader.activeFocus) fader.focus = false;
    }
    onEpochChanged: fader.cancelStepPreview()
    Accessible.description: epoch ? "Independent Weather Radio gain" : "Start Separate in Weather Radio first"

    GohuText {
        width: parent.width
        height: 10
        verticalAlignment: Text.AlignVCenter
        text: weatherGain.epoch ? "WEATHER RADIO " + weatherGain.snapshot.percent + "%"
                               : "WEATHER RADIO"
        font.pixelSize: 9
        color: weatherGain.epoch ? Colors.cyan : Colors.orange
        elide: Text.ElideRight
    }
    SelectorSlider {
        id: fader
        objectName: "mediaDeckWeatherRadioFader"
        width: parent.width
        height: Math.max(1, parent.height - 11)
        selectorProfile: "step"
        horizontalLayout: true
        enabled: weatherGain.canAdjust
        enabledSlider: weatherGain.canAdjust
        insetPlastic: weatherGain.plasticMaterial
        currentValue: weatherGain.snapshot?.percent ?? 0
        minimumValue: 0
        maximumValue: 100
        valueStep: 1
        Accessible.name: "Weather Radio volume"
        property string gestureEpoch: ""
        onStepGestureActiveChanged: gestureEpoch = stepGestureActive ? weatherGain.epoch : ""
        onValueRequested: value => {
            if (!weatherGain.canAdjust) return;
            const token = stepGestureActive ? gestureEpoch : weatherGain.epoch;
            weatherGain.gainPort.adjust(token, Math.round(value));
        }
        GohuText {
            anchors.fill: parent
            visible: !weatherGain.epoch
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: "START IN WEATHER"
            font.pixelSize: 9
            color: Colors.orange
            elide: Text.ElideRight
        }
    }
}
