import QtQuick
import Quickshell
import "services/system"

ShellRoot {
    id: root
    TaskSafety { id: safety }
    function check(ok,reason) {
        if (!ok) {
            console.error("TASK_SAFETY_BIRTH_FAIL // "+reason);
            return false;
        }
        return true;
    }
    Timer {
        interval: 100
        running: true
        repeat: false
        onTriggered: root.runChecks()
    }
    // Issue #3395: telemetry reports the kernel comm, cut off at 15
    // characters. These are the seven names seen live on a Fedora/Sway
    // session (xdg-desktop-por covers the portal and its -gtk/-wlr backends).
    function runKernelNameChecks() {
        const portal="DESKTOP PORTAL SERVICE • STOPPING IT CAN BREAK FILE/APP INTEGRATION";
        const atspi="ACCESSIBILITY SESSION SERVICE • APPCONTROL TABS MAY DEPEND ON IT";
        const live=[
            ["xdg-desktop-por",portal],["xdg-desktop-por",portal],["xdg-desktop-por",portal],
            ["xdg-document-po",portal],["xdg-permission-",portal],
            ["at-spi-bus-laun",atspi],["at-spi2-registr",atspi]
        ];
        for (let i=0;i<live.length;i++) {
            const e={pid:4000+i,startTicks:500+i,comm:live[i][0],user:"synthetic"};
            if (!check(safety.protectedFromKillAll(e),"kernel comm "+e.comm+" excluded from Kill All")) return false;
            if (!check(safety.dangerReason(e)===live[i][1],"kernel comm "+e.comm+" danger reason")) return false;
            if (!check(safety.requiresDangerUnlock(e),"kernel comm "+e.comm+" requires danger unlock")) return false;
        }
        // Full names from a non-kernel source keep the same protection.
        const full=["xdg-desktop-portal","xdg-desktop-portal-gtk","xdg-desktop-portal-wlr",
            "xdg-document-portal","xdg-permission-store","at-spi-bus-launcher","at-spi2-registryd",
            "sway","quickshell","pipewire-pulse","gpg-agent"];
        for (let i=0;i<full.length;i++) {
            if (!check(safety.protectedFromKillAll({comm:full[i]}),"full name "+full[i]+" excluded from Kill All")) return false;
        }
        // Short names stay exact: no prefix widening below 15 characters.
        const open=["swaybg","swayidle","firefox","xdg-dbus-proxy","pipewire-media","systemd-x","quickshell2"];
        for (let i=0;i<open.length;i++) {
            if (!check(!safety.protectedFromKillAll({comm:open[i]}),"ordinary name "+open[i]+" stays Kill All eligible")) return false;
        }
        if (!check(!safety.protectedFromKillAll({comm:""}) && safety.protectedFromKillAll(null),
            "empty name is not protected; missing entry fails closed")) return false;
        // An unlock never makes a protected process Kill All eligible.
        const unlocked={pid:4100,startTicks:900,comm:"xdg-document-po",user:"synthetic"};
        safety.toggleDangerStickyUnlock(unlocked);
        if (!check(safety.dangerUnlockMode(unlocked)==="sticky"
            && safety.protectedFromKillAll(unlocked),"sticky unlock leaves Kill All protection intact")) return false;
        return true;
    }
    function runChecks() {
        if (Quickshell.env("POST_APOLLO_HUNTER_DISPOSABLE_CI") !== "1") {
            Qt.quit(); return;
        }
        const old={pid:3210,startTicks:100,comm:"sway",user:"synthetic"};
        const same={pid:3210,startTicks:100,comm:"sway",user:"synthetic"};
        const reused={pid:3210,startTicks:101,comm:"sway",user:"synthetic"};
        const unknown={pid:3210,startTicks:0,comm:"sway",user:"synthetic"};
        safety.toggleDangerStickyUnlock(old);
        if (!check(safety.dangerUnlockMode(same)==="sticky"
            && safety.dangerUnlockMode(reused)===""
            && safety.dangerUnlockMode(unknown)==="","master grant belongs to one birth")) {Qt.quit();return;}
        safety.toggleDangerUnlock(old);
        safety.toggleDangerActionUnlock(old,"freeze");
        if (!check(safety.dangerActionUnlockMode(same,"freeze")==="once"
            && safety.dangerActionUnlockMode(reused,"freeze")==="","one-shot grant belongs to one birth")) {Qt.quit();return;}
        safety.relockDangerAction(same,"freeze");
        safety.toggleDangerActionStickyUnlock(old,"kill");
        if (!check(safety.dangerActionUnlockMode(same,"kill")==="sticky"
            && safety.dangerActionUnlockMode(reused,"kill")===""
            && safety.dangerActionUnlockMode(unknown,"kill")==="","sticky action grant cannot transfer")) {Qt.quit();return;}
        safety.toggleDangerUnlock(unknown);
        safety.toggleDangerActionStickyUnlock(unknown,"kill");
        if (!check(!safety.dangerUnlocked(unknown)
            && !safety.dangerActionUnlocked(unknown,"kill"),"missing birth fails closed")) {Qt.quit();return;}
        if (!runKernelNameChecks()) {Qt.quit();return;}
        console.log("TASK_SAFETY_BIRTH_PASS");
        Qt.quit();
    }
}
