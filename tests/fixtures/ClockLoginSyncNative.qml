import QtQuick
import QtTest
import Quickshell
import qs.services.time
import "widgets"

ShellRoot {
    id: h
    property int stage: -5
    property int ticks: 0
    TestEvent { id: pointer }
    TimeW {
        id: panel
        screen: Quickshell.screens[0]
        keyboardActive: false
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
            if(h.stage===-5){
                if(!h.check(settings.selected&&col(settings)==="#c74ec7"&&!clock.selected&&col(clock)==="#dcf3fa","actual idle and selected rim"))return;
                pointer.mouseMove(clock,clock.width/2,clock.height/2,20,Qt.NoButton,Qt.NoModifier);h.stage++;return;
            }
            if(h.stage===-4){
                if(!h.check(clock.hovered&&!clock.selected&&col(clock)==="#ed981a"&&col(settings)==="#c74ec7","clock hover orange without selecting"))return;
                if(!h.check(h.click(clock)&&panel.selectedMode==="clock","actual Clock navigation"))return;h.stage++;return;
            }
            if(h.stage===-3){
                if(!h.check(col(clock)==="#c74ec7"&&!settings.selected&&col(settings)==="#dcf3fa","selected clock and closed settings"))return;
                pointer.mouseMove(settings,settings.width/2,settings.height/2,20,Qt.NoButton,Qt.NoModifier);h.stage++;return;
            }
            if(h.stage===-2){
                if(!h.check(settings.hovered&&!settings.selected&&col(settings)==="#ed981a"&&col(clock)==="#c74ec7","settings hover orange"))return;
                if(!h.check(h.click(settings)&&panel.selectedMode==="settings","actual Settings navigation"))return;h.stage++;return;
            }
            if(h.stage===-1){
                if(!h.check(col(settings)==="#c74ec7"&&col(clock)==="#dcf3fa","settings open, clock idle"))return;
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

