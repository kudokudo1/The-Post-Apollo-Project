import QtQuick
import Quickshell
import "services/github"
ShellRoot {
    id:h
    property int step:0
    property int ticks:0
    GitHubAccountProfileService{id:account}
    function fail(text){console.error("GITHUB_ACCOUNT_ACCESS_FAIL",step,text);Qt.exit(1)}
    Timer {
        interval:100;repeat:true;running:true
        onTriggered:{
            if(++h.ticks>200){h.fail("timeout");return}
            if(account.busy)return
            if(h.step===0){
                if(account.verifiedAccount||account.saveProfile("fixture","bio","fixture@example.invalid")||!account.refreshProfile()){h.fail("initial verified gate");return}
                h.step++;return
            }
            if(h.step===1){
                if(!account.verifiedAccount||account.login!=="fixture"||account.primaryEmail!=="primary@example.invalid"||!account.notificationScope.startsWith("SCOPE REPORTED")){h.fail(account.stateText);return}
                if(!account.saveProfile("Revised fixture","actual bio","public@example.invalid")){h.fail("save refused");return}
                h.step++;return
            }
            if(h.step===2){
                if(!account.verifiedAccount||account.displayName!=="Revised fixture"||account.primaryEmail!=="primary@example.invalid"){h.fail("save exact readback");return}
                if(!account.openAuthentication("signin")||account.verifiedAccount||account.saveProfile("invalid","invalid","")){h.fail("explicit signin invalidates prior scope");return}
                h.step++;return
            }
            if(h.step===3){
                if(!account.authHandoffStatus.startsWith("OPEN REQUESTED")||account.verifiedAccount||!account.refreshProfile()){h.fail("launch not an auth receipt");return}
                h.step++;return
            }
            if(h.step===4){
                if(!account.verifiedAccount||!account.openAuthentication("switch")||account.verifiedAccount){h.fail("switch invalidation");return}
                h.step++;return
            }
            if(h.step===5){
                if(!account.authHandoffStatus.startsWith("OPEN REQUESTED")||account.verifiedAccount){h.fail("switch no forged verification");return}
                console.info("GITHUB_ACCOUNT_ACCESS_NATIVE_PASS");Qt.quit()
            }
        }
    }
}
