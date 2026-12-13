import QtQuick

// Shared Forest visual recipe on the canonical Post-Apollo chassis.
// Window geometry, masks, activation and all actions belong to the caller.
WindowPanelFrame {
    id: workspace
    // The original Cherry reader keeps the WindowPanelFrame defaults.
    property bool forestWorkspacePresentation: true
    fillOpacity: forestWorkspacePresentation ? 0.97 : 1.0
    radius: 0
    managedHeadingColor: forestWorkspacePresentation ? Colors.magenta : borderColor
    managedDividerColor: borderColor
    managedHeaderTop: forestWorkspacePresentation ? 11 : 12
    managedDividerTopGap: forestWorkspacePresentation ? 10 : 6
    managedBodyGap: forestWorkspacePresentation ? 0 : 10
    managedPopupCompactTop: forestWorkspacePresentation ? 56 : -1
}
