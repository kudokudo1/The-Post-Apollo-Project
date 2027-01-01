import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root

    property bool loading: false
    property bool saving: false
    property bool authLaunching:false
    readonly property bool busy: loading || saving || authLaunching
    property bool verifiedAccount:false
    property string verifiedAccountId:""
    property string notificationScope:"NOT VERIFIED // SIGN IN OR REFRESH"
    property string authHandoffStatus:"GH CLI // USER-INITIATED BROWSER SIGN-IN"
    function clearVerifiedAccount(){
        verifiedAccount=false;verifiedAccountId="";login="";displayName="";bio="";email="";
        primaryEmail="";primaryEmailAvailable=false;profileUrl="";
        primaryEmailMessage="PRIMARY EMAIL // NOT LOADED";notificationScope="NOT VERIFIED // SIGN IN OR REFRESH";
    }
    function openAuthentication(action){
        if(busy||!["signin","switch"].includes(action))return false
        authLaunching=true;clearVerifiedAccount();lastError="";stateText="ACCOUNT PROFILE // REFRESH AFTER HANDOFF";authHandoffStatus="OPENING GH CLI"
        authStdoutSeen=false;authExitSeen=false;authExitCode=-1;
        authProcess.command=["/usr/bin/python3",Quickshell.shellPath("services/github/GitHubAccountAccess.py"),action]
        authProcess.running=true;watchdog.restart();profileLoaded();return true
    }

    property string login: ""
    property string displayName: ""
    property string bio: ""
    property string email: ""
    property string primaryEmail: ""
    property bool primaryEmailAvailable: false
    property string primaryEmailMessage: "PRIMARY EMAIL // NOT LOADED"
    property string profileUrl: ""

    property string stateText: "ACCOUNT PROFILE // READY"
    property string lastError: ""

    property string readStdout: ""
    property string readStderr: ""
    property bool readStdoutSeen: false
    property bool readStderrSeen: false
    property bool readExitSeen: false
    property int readExitCode: -1

    property string saveStdout: ""
    property string saveStderr: ""
    property bool saveStdoutSeen: false
    property bool saveStderrSeen: false
    property bool saveExitSeen: false
    property int saveExitCode: -1

    signal profileLoaded()
    signal profileSaved(bool success)

    function applyProfileObject(value) {
        const profile = value || {};

        login = String(profile.login || "");
        displayName = String(profile.name || "");
        bio = String(profile.bio || "");
        email = String(profile.email || "");
        profileUrl = String(profile.html_url || "");

        if (profile.primaryEmail !== undefined) {
            primaryEmail = String(profile.primaryEmail || "");
            primaryEmailAvailable = !!profile.primaryEmailAvailable;
            primaryEmailMessage = String(
                profile.primaryEmailMessage
                || (
                    primaryEmailAvailable
                    ? "PRIMARY EMAIL // READY"
                    : "PRIMARY EMAIL // UNAVAILABLE"
                  )
            );
        }
    }

    function refreshProfile() {
        if (busy)
            return false;

        loading = true;
        clearVerifiedAccount();
        lastError = "";
        stateText = "ACCOUNT PROFILE // READING";
        readStdout = "";
        readStderr = "";
        readStdoutSeen = false;
        readStderrSeen = false;
        readExitSeen = false;
        readExitCode = -1;

        readProcess.exec(["/usr/bin/python3",Quickshell.shellPath("services/github/GitHubAccountAccess.py"),"read"]);
        watchdog.restart();
        return true;
    }

    function saveProfile(name, nextBio, nextEmail) {
        if (busy || !verifiedAccount || !/^[1-9][0-9]{0,15}$/.test(verifiedAccountId))
            return false;

        saving = true;
        lastError = "";
        stateText = "ACCOUNT PROFILE // SAVING";
        saveStdout = "";
        saveStderr = "";
        saveStdoutSeen = false;
        saveStderrSeen = false;
        saveExitSeen = false;
        saveExitCode = -1;

        saveProcess.exec([
            "bash","-c",
            'unset GH_DEBUG DEBUG; export GH_PROMPT_DISABLED=1; '
            + 'current=$(gh api --hostname github.com user --jq .id 2>/dev/null) || exit 1; '
            + '[ "$current" = "$4" ] || exit 1; '
            + 'exec gh api --hostname github.com --method PATCH user -f "name=$1" -f "bio=$2" -f "email=$3" --jq "{id,login,name,bio,email,html_url}" 2>/dev/null',
            "pa-account-profile",String(name||""),String(nextBio||""),String(nextEmail||"").trim(),verifiedAccountId
        ]);
        watchdog.restart();
        return true;
    }

    function maybeFinishRead() {
        if (!loading
                || !readStdoutSeen
                || !readStderrSeen
                || !readExitSeen)
            return;

        loading = false;
        watchdog.stop();

        const output = String(readStdout || "").trim();
        try {
            const result=JSON.parse(output||"{}");
            if(readExitCode!==0||result.status!=="VERIFIED"||!result.profile||!result.profile.id) {
                lastError=String(result.status||"ACCOUNT PROFILE READ FAILED");
                stateText="ERROR // "+lastError;
            } else {
                applyProfileObject(result.profile);
                verifiedAccountId=String(result.profile.id);
                verifiedAccount=true;
                notificationScope=String(result.profile.notificationScope||"SCOPE NOT VERIFIED");
                authHandoffStatus="VERIFIED GH ACCOUNT";
                stateText="ACCOUNT PROFILE // READY";
                lastError="";
            }
        } catch (parseError) {
            lastError="ACCOUNT PROFILE READ FAILED";stateText="ERROR // "+lastError;
        }
        profileLoaded();
    }

    function maybeFinishSave() {
        if (!saving
                || !saveStdoutSeen
                || !saveStderrSeen
                || !saveExitSeen)
            return;

        saving = false;
        watchdog.stop();

        const output = String(saveStdout || "").trim();
        const error = String(saveStderr || "").trim();

        if (saveExitCode !== 0) {
            clearVerifiedAccount();
            lastError = "ACCOUNT PROFILE SAVE FAILED // REFRESH ACCOUNT";
            stateText = "ERROR // " + lastError;
            profileSaved(false);
            return;
        }

        try {
            const value=JSON.parse(output||"{}");
            if(String(value.id||"")!==verifiedAccountId)throw Error("account changed");
            applyProfileObject(value);
            stateText = "ACCOUNT PROFILE // SAVED";
            lastError = "";
            profileSaved(true);
        } catch (parseError) {
            clearVerifiedAccount();
            lastError = "ACCOUNT PROFILE SAVE NOT VERIFIED // REFRESH ACCOUNT";
            stateText = "ERROR // " + lastError;
            profileSaved(false);
        }
    }

    Process {
        id: readProcess

        stdout: StdioCollector {
            onStreamFinished: {
                root.readStdout = this.text;
                root.readStdoutSeen = true;
                root.maybeFinishRead();
            }
        }

        stderr: StdioCollector {
            onStreamFinished: {
                root.readStderr = this.text;
                root.readStderrSeen = true;
                root.maybeFinishRead();
            }
        }

        onExited: function(exitCode, exitStatus) {
            root.readExitCode = Number(exitCode);
            root.readExitSeen = true;
            root.maybeFinishRead();
        }
    }

    Process {
        id: saveProcess

        stdout: StdioCollector {
            onStreamFinished: {
                root.saveStdout = this.text;
                root.saveStdoutSeen = true;
                root.maybeFinishSave();
            }
        }

        stderr: StdioCollector {
            onStreamFinished: {
                root.saveStderr = this.text;
                root.saveStderrSeen = true;
                root.maybeFinishSave();
            }
        }

        onExited: function(exitCode, exitStatus) {
            root.saveExitCode = Number(exitCode);
            root.saveExitSeen = true;
            root.maybeFinishSave();
        }
    }

    property bool authStdoutSeen:false
    property bool authExitSeen:false
    property int authExitCode:-1
    function finishAuthenticationHandoff(){
        if(!authLaunching||!authStdoutSeen||!authExitSeen)return
        authLaunching=false;watchdog.stop()
        try{const r=JSON.parse(authOutput.text||"{}");authHandoffStatus=authExitCode===0?String(r.status||"HANDOFF FAILED"):"HANDOFF FAILED"}catch(e){authHandoffStatus="HANDOFF FAILED"}
    }
    Process {
        id:authProcess
        stdout:StdioCollector{id:authOutput;onStreamFinished:{root.authStdoutSeen=true;root.finishAuthenticationHandoff()}}
        onExited:function(code){root.authExitCode=code;root.authExitSeen=true;root.finishAuthenticationHandoff()}
    }

    Timer {
        id: watchdog
        interval: 120000
        repeat: false

        onTriggered: {
            if(root.authLaunching){
                root.authLaunching=false;root.authHandoffStatus="GH HANDOFF TIMEOUT // REFRESH";
                authProcess.running=false;return;
            }
            const wasSaving = root.saving;
            root.clearVerifiedAccount();

            root.loading = false;
            root.saving = false;
            root.lastError = "ACCOUNT PROFILE REQUEST TIMEOUT";
            root.stateText = "ERROR // " + root.lastError;

            if (readProcess.running)
                readProcess.running = false;

            if (saveProcess.running)
                saveProcess.running = false;

            if (wasSaving)
                root.profileSaved(false);
            else
                root.profileLoaded();
        }
    }
}
