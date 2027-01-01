import QtQuick
import QtTest
import Quickshell
import qs.services.time
import "widgets"

ShellRoot {
    id: h
    property int stage: -8
    property int ticks: 0
    TestEvent { id: pointer }
    TimeW {
        id: panel
        screen: Quickshell.screens[0]
        keyboardActive: true
        menuOpen: true
        selectedModeIndex: 5
        settingsView: "sync"
    }
    function find(i,n) { if(!i)return null; if(i.objectName===n&&i.visible)return i; for(const x of i.children??[]){const r=find(x,n);if(r)return r;}return null; }
    function get(n){return find(panel.contentItem,n);}
    function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function check(ok,msg){if(!ok){console.error("CLOCK_LOGIN_NATIVE_FAIL",stage,msg);Qt.exit(1);}return ok;}
    Timer { interval: 200; repeat: true; running: true
      onTriggered: {
        if(++h.ticks>80){h.check(false,"timeout");return;}
        if(h.stage<0){
            const clock=h.get("timeMainMode_clock"),settings=h.get("timeMainMode_settings"),calc=h.get("timeMainMode_calc");
            if(!clock||!settings||!calc)return;
            const col=b=>String(b.border.color).toLowerCase();
            const fill=b=>String(b.color).toLowerCase();
            const label=b=>String(h.find(b,"modeButtonRenderedLabel")?.color).toLowerCase();
            if(h.stage===-8){
                if(!h.check(panel.standardKeysAvailable&&settings.selected&&col(settings)==="#c74ec7"&&!clock.selected&&col(clock)==="#dcf3fa","actual idle and selected rim"))return;
                pointer.mouseMove(clock,clock.width/2,clock.height/2,20,Qt.NoButton,Qt.NoModifier);h.stage++;return;
            }
            if(h.stage===-7){
                if(!h.check(clock.primaryHovered&&!clock.selected&&col(clock)==="#ed981a"&&fill(clock)==="#f2be4e"&&label(clock)==="#ed981a","clock primary hover despite enabled hotkeys"))return;
                pointer.mousePress(clock,clock.width/2,clock.height/2,Qt.LeftButton,Qt.NoModifier,0);h.stage++;return;
            }
            if(h.stage===-6){
                if(!h.check(clock.pressed&&panel.selectedMode==="settings"&&fill(clock)==="#c74ec7"&&label(clock)==="#1b0623"&&col(clock)==="#1b0623"&&h.find(clock,"importantClockArtwork")?.pressedInk,"clock held black face, selection waits for release"))return;
                pointer.mouseRelease(clock,clock.width/2,clock.height/2,Qt.LeftButton,Qt.NoModifier,0);h.stage++;return;
            }
            if(h.stage===-5){
                if(!h.check(panel.selectedMode==="clock"&&col(clock)==="#c74ec7"&&label(clock)==="#c74ec7"&&!settings.selected&&col(settings)==="#dcf3fa","selected clock and closed settings"))return;
                pointer.mouseMove(settings,settings.width/2,settings.height/2,20,Qt.NoButton,Qt.NoModifier);h.stage++;return;
            }
            if(h.stage===-4){
                if(!h.check(settings.primaryHovered&&!settings.selected&&col(settings)==="#ed981a"&&fill(settings)==="#f2be4e"&&label(settings)==="#ed981a"&&h.find(settings,"settingsBoardArtwork")?.hoverContrast,"settings ordinary hover, contrast optical master"))return;
                pointer.mousePress(settings,settings.width/2,settings.height/2,Qt.LeftButton,Qt.NoModifier,0);h.stage++;return;
            }
            if(h.stage===-3){
                if(!h.check(settings.pressed&&panel.selectedMode==="clock"&&fill(settings)==="#c74ec7"&&label(settings)==="#1b0623"&&col(settings)==="#1b0623"&&h.find(settings,"settingsBoardArtwork")?.pressedInk,"settings held before selection"))return;
                pointer.mouseRelease(settings,settings.width/2,settings.height/2,Qt.LeftButton,Qt.NoModifier,0);h.stage++;return;
            }
            if(h.stage===-2){
                if(!h.check(panel.selectedMode==="settings"&&col(settings)==="#c74ec7"&&label(settings)==="#c74ec7"&&col(clock)==="#dcf3fa","settings open, clock idle"))return;
                panel.restoreKeyboardFocus();
                if(!h.check(pointer.keyClick(Qt.Key_Tab,Qt.NoModifier,0),"actual Tab mode navigation"))return;
                h.stage++;return;
            }
            if(h.stage===-1){
                if(!h.check(panel.selectedMode==="clock"&&panel.modeRailKeyboardPrimary&&clock.keyboardSelected,"keyboard primary survives stationary cursor"))return;
                pointer.mouseMove(calc,calc.width/2,calc.height/2,20,Qt.NoButton,Qt.NoModifier);
                pointer.mouseMove(settings,settings.width/2,settings.height/2,20,Qt.NoButton,Qt.NoModifier);
                if(!h.check(!panel.modeRailKeyboardPrimary&&settings.primaryHovered&&h.click(settings)&&panel.selectedMode==="settings","real pointer takes primary back; genuine Settings selection"))return;
                panel.keyboardActive=false;
                console.info("CLOCK_MODE_RIM_NATIVE_PASS");h.stage++;return;
            }
        }
        const b=h.get("timeLoginSyncToggle"), n=h.get("timeEnableSystemNtp"), stat=h.get("timeLoginSyncStatus");
        if(!b||!n||!stat||!TimeSettings.loginSyncReady||TimeSettings.loginSyncPendingSave||TimeSettings.hostRefreshing)return;
        if(h.stage===0){
            const sync=h.get("timeSyncSettingsContent"), details=h.get("timeSyncDetailsButton");
            if(!h.check(sync&&details&&sync.y+sync.implicitHeight<=details.y+1,"compact content fit "+sync?.implicitHeight+"/"+details?.y))return;
            if(!h.check(b.width>70&&n.width>70&&b.height===29&&stat.height===17,"actual compact controls"))return;
            if(Quickshell.env("PA_CLOCK_EXPECT_ENABLED")==="1"){
                if(!h.check(TimeSettings.loginSyncEnabled&&b.selected&&b.label==="LOGIN SYNC ON","cold preference readback"))return;
                console.info("CLOCK_LOGIN_COLD_PASS");Qt.quit();return;
            }
            TimeSettings.hostInfo=Object.assign({},TimeSettings.hostInfo,{ntpEnabled:"no",ntpSynchronized:"no"});
            if(!h.check(!TimeSettings.loginSyncEnabled&&!TimeSettings.autoCheckEnabled&&h.click(b),"actual login switch"))return;
            h.stage++;return;
        }
        if(h.stage===1){
            if(!h.check(TimeSettings.loginSyncEnabled&&b.selected&&!TimeSettings.autoCheckEnabled&&!TimeSettings.authSessionActive,"persisted independent opt-in, no live auth"))return;
            if(!h.check(h.click(n)&&TimeSettings.ntpConfirmRequired&&!TimeSettings.authSessionActive,"NTP confirmation only"))return;
            h.stage++;return;
        }
        if(h.stage===2){
            if(!h.check(n.label==="CONFIRM NTP"&&TimeSettings.ntpConfirmRequired,"visible separate confirmation"))return;
            TimeSettings.cancelEnableNtp();
            if(!h.check(!TimeSettings.ntpConfirmRequired&&!TimeSettings.authSessionActive,"cancel no host action"))return;
            console.info("CLOCK_LOGIN_NATIVE_PASS");Qt.quit();
        }
      }
    }
}

