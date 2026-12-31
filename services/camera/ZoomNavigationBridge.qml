pragma Singleton
import QtQuick
import Quickshell
import "ZoomIdentityPolicy.js" as Identity

// Same-instance activation, one Camera owner. Never launches a second
// process or constructs a URL; the Camera chooses its existing surface.
Singleton {
    id: bridge
    signal activationRequested(string surface,string source)
    function matchesDesktop(id) { return Identity.desktopId(id); }
    function requestDesktop(id,source) {
        if (!matchesDesktop(id) || !["tray","launcher","notification"].includes(source))
            return false;
        activationRequested("native",source);
        return true;
    }
}
