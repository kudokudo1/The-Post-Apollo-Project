import QtQuick
import "../components"

// Geometry-only PA close halo for actual form rims; no sampled fill/wash.
Rectangle{
    id:root
    HaloGlow{anchors.fill:parent;z:-1;glowEnabled:root.visible&&root.border.width>0;spread:VisualLanguage.modeCloseSpread/3;blur:2;baseOpacity:VisualLanguage.modeCloseActiveOpacity;glowStrength:.28;color:root.border.color}
}
