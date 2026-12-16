#!/usr/bin/env python3
"""Exact production GitHub loaders in disposable Qt with synthetic page types.
Verifies loader and binding semantics, not full real editor behavior or network.
"""
from pathlib import Path
import os
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
assert os.environ.get("POST_APOLLO_GITHUB_LOADER_SMOKE") == "CI_DISPOSABLE_ONLY"
menu = (ROOT / "widgets/GitW.qml").read_text()
start = menu.index("                            Loader {\n                                id: githubLibraryLoader")
end = menu.index("\n                        }\n\n                        // ===== APPCONTROL-STYLE GITHUB MODE RAIL", start)
loaders = menu[start:end]
assert 'Quickshell.env("POST_APOLLO_GITHUB_PROGRESSIVE") !== "0"' in menu
scene = """
import QtQuick
import QtQuick.Window
import Quickshell
ShellRoot {
    Window {
        id: root
        width: 900; height: 650; visible: true
        property bool menuOpen: false
        readonly property bool openContentReady: menuOpen
        property bool githubProgressiveCandidate: true
        property string activePage: "git"
        property string githubView: "control"
        property bool projectsExpanded: false
        property bool issueControlOpen: false
        property bool issueCreateMode: false
        property bool pullRequestControlOpen: false
        property var selectedIssue: null
        property var selectedPullRequest: null
        property int selectedWorkflowIndex: -1
        property int phase: 0
        property int ticks: 0
        property int created: 0
        property int refreshes: 0
        QtObject { id: gitService; property string repoRemoteSlug: "fixture/repository" }
        QtObject { id: githubService }
        QtObject { id: workflowLibraryStore }
        QtObject { id: repositoryProfileService }
        QtObject { id: repositoryProfileStore }
        QtObject { id: githubAccountProfileService }
        QtObject { id: githubProjectsService }
        QtObject { id: githubIssueLifecycleService }
        QtObject { id: githubPullRequestLifecycleService }
        QtObject { id: githubMergeQueueProvider }
        QtObject { id: githubMergeQueueLifecycleService }
        QtObject { id: githubPullRequestReviewThreadProvider }
        QtObject { id: githubPullRequestReviewThreadLifecycleService }
        QtObject {
            id: githubWorkItemsService
            property bool issuesBusy: false
            property bool pullsBusy: false
            property string pullsError: ""
            function rowNumber(row) { return (row || {}).number || 0; }
            function rowTitle(row) { return (row || {}).title || ""; }
            function rowState(row) { return "OPEN"; }
            function pullIsDraft(row) { return false; }
            function pullCheckSummary(row) { return "PASS"; }
            function pullReviewSummary(row) { return "NONE"; }
            function pullMergeSummary(row) { return "READY"; }
            function refreshIssues(slug) { root.refreshes++; }
            function refreshPulls(slug, number) { root.refreshes++; }
        }
        component Page: Item {
            property var keyboardHost
            property string draft: ""
            Component.onCompleted: root.created++
        }
        component WorkflowLibraryView: Page {
            property var githubService
            property var libraryStore
            signal workflowSelected(int index)
        }
        component RepositoryProfileView: Page {
            property var gitService
            property var profileService
            property var profileStore
            property var accountService
            property string profileMode: "repositories"
        }
        component GitHubProjectsView: Page {
            property var gitService
            property var projectService
            property bool projectExpanded
            signal projectExpandedRequested(bool expanded)
        }
        component GitHubWorkItemsView: Page {
            property string kind
            property var gitService
            property var workService
            property var projectService
            signal issueControlRequested(var row)
            signal issueCreateRequested()
            signal pullRequestControlRequested(var row)
        }
        component GitHubIssueControlView: Page {
            property var lifecycleService
            property bool externallyManagedTarget
            property string repositorySlug
            property bool createMode
            property int issueNumber
            property string issueTitle
            property string issueState
            signal closeRequested()
            signal targetRefreshRequested()
            function refreshFacts() { root.refreshes++; }
        }
        component GitHubPullRequestControlView: Page {
            property var lifecycleService
            property var queueProvider
            property var queueLifecycleService
            property var threadProvider
            property var threadLifecycleService
            property bool externallyManagedTarget
            property string repositorySlug
            property int pullRequestNumber
            property string pullRequestTitle
            property string pullRequestState
            property bool pullRequestDraft
            property string pullRequestHeadSha
            property string pullRequestBaseRef
            property string pullRequestHeadRef
            property string pullRequestBody
            property bool pullRequestBodyAvailable
            property var pullRequestCheckSummary
            property var pullRequestReviewSummary
            property var pullRequestMergeSummary
            property bool factsBusy
            property string factsError
            signal closeRequested()
            signal targetRefreshRequested()
            function refreshFacts() { root.refreshes++; }
        }
        function showGithubControl() { githubView="control"; }
        function openIssueControl(row) { selectedIssue=row;issueCreateMode=false;issueControlOpen=true; }
        function openIssueCreate() { selectedIssue=null;issueCreateMode=true;issueControlOpen=true; }
        function closeIssueControl() { issueControlOpen=false;issueCreateMode=false;selectedIssue=null; }
        function openPullRequestControl(row) { selectedPullRequest=row;pullRequestControlOpen=true; }
        function closePullRequestControl() { pullRequestControlOpen=false;selectedPullRequest=null; }
        function require(ok, message) {
            if (!ok) { console.error("GITHUB_LOADER_FAIL // "+message);Qt.exit(1); }
            return ok;
        }
""" + loaders + """
        Timer {
            interval: 100;running:true;repeat:true
            onTriggered: {
                if (++root.ticks>100) { root.require(false,"timeout");return; }
                if (root.phase===0) {
                    if (!root.require(root.created===0,"local startup allocates no GitHub pages")) return;
                    root.activePage="github";root.githubView="library";
                    root.phase=1;
                } else if (root.phase===1) {
                    if (!root.require(root.created===0,"closed navigation does not allocate")) return;
                    root.menuOpen=true;
                    if (!root.require(githubLibraryLoader.active && githubLibraryLoader.asynchronous,"progressive demand")) return;
                    root.menuOpen=false;root.menuOpen=true;
                    const immediate=githubLibraryLoader.ensureLoaded();
                    if (!root.require(immediate && immediate===githubLibraryLoader.item && !githubLibraryLoader.asynchronous,"synchronous fallback")) return;
                    root.phase=2;
                } else if (root.phase===2) {
                    const view=githubLibraryLoader.item;
                    if (!view) return;
                    if (!root.require(root.created===1 && view.githubService===githubService && view.libraryStore===workflowLibraryStore,"library identity")) return;
                    view.workflowSelected(7);
                    if (!root.require(root.selectedWorkflowIndex===7 && root.githubView==="control","library signal handoff")) return;
                    root.githubView="profile";root.phase=3;
                } else if (root.phase===3) {
                    const view=repositoryProfileViewLoader.item;
                    if (!view) return;
                    if (!root.require(root.created===2 && view.gitService===gitService && view.accountService===githubAccountProfileService,"profile identity")) return;
                    view.profileMode="account";root.githubView="projects";root.phase=4;
                } else if (root.phase===4) {
                    const view=githubProjectsLoader.item;
                    if (!view) return;
                    if (!root.require(root.created===3 && view.gitService===gitService && view.projectService===githubProjectsService,"project identity")) return;
                    view.projectExpandedRequested(true);
                    if (!root.require(root.projectsExpanded,"project signal")) return;
                    root.githubView="issues";root.phase=5;
                } else if (root.phase===5) {
                    const view=githubIssuesListViewLoader.item;
                    if (!view) return;
                    if (!root.require(root.created===4 && !issueControlViewLoader.item && view.kind==="issues" && view.gitService===gitService && view.workService===githubWorkItemsService,"issues list identity")) return;
                    view.issueControlRequested({number:42,title:"fixture"});
                    root.phase=6;
                } else if (root.phase===6) {
                    const view=issueControlViewLoader.item;
                    if (!view) return;
                    if (!root.require(root.created===5 && view.issueNumber===42 && view.lifecycleService===githubIssueLifecycleService && !githubIssuesListViewLoader.item.visible,"issue editor identity")) return;
                    view.draft="synthetic unsaved draft";
                    root.githubView="pulls";root.phase=7;
                } else if (root.phase===7) {
                    const view=githubPullsListViewLoader.item;
                    if (!view) return;
                    if (!root.require(root.created===6 && !pullRequestControlViewLoader.item && view.kind==="pulls" && view.gitService===gitService,"pulls list identity")) return;
                    view.pullRequestControlRequested({number:43,title:"pull",headRefOid:"abc",body:"body"});
                    root.phase=8;
                } else if (root.phase===8) {
                    const view=pullRequestControlViewLoader.item;
                    if (!view) return;
                    if (!root.require(root.created===7 && view.pullRequestNumber===43 && view.pullRequestHeadSha==="abc" && view.lifecycleService===githubPullRequestLifecycleService && view.threadProvider===githubPullRequestReviewThreadProvider,"pull editor identity")) return;
                    root.menuOpen=false;root.phase=9;
                } else {
                    root.menuOpen=true;root.githubView="issues";
                    if (!root.require(root.created===7 && issueControlViewLoader.item.draft==="synthetic unsaved draft" && repositoryProfileViewLoader.item.profileMode==="account","visited state retained")) return;
                    if (!root.require(githubIssuesListViewLoader.asynchronous && pullRequestControlViewLoader.asynchronous,"progressive list and editor demand")) return;
                    root.githubView="control";
                    githubLibraryLoader.active=false;
                    root.githubProgressiveCandidate=false;
                    root.githubView="library";
                    if (!root.require(githubLibraryLoader.item && !githubLibraryLoader.asynchronous,"legacy synchronous construction")) return;
                    console.log("GITHUB_LOADER_PASS // initial=0 visited=7 retained=7");
                    Qt.exit(0);
                }
            }
        }
    }
}
"""
with tempfile.TemporaryDirectory(prefix="gitw-github-loaders-") as tmp:
    base=Path(tmp)
    path=base/"smoke.qml"
    path.write_text(scene)
    env=os.environ.copy()
    for key in ("HOME","XDG_CACHE_HOME","XDG_CONFIG_HOME","XDG_STATE_HOME","XDG_DATA_HOME","XDG_RUNTIME_DIR"):
        directory=base/key
        directory.mkdir(mode=0o700)
        env[key]=str(directory)
    env.update(QT_QPA_PLATFORM="offscreen",QT_QUICK_BACKEND="software",
               LIBGL_ALWAYS_SOFTWARE="1",QS_DISABLE_FILE_WATCHER="1",WAYLAND_DISPLAY="",DISPLAY="")
    result=subprocess.run(["qs","-p",str(path),"--no-color"],cwd=base,env=env,
                          text=True,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=25)
    print(result.stdout)
    assert result.returncode==0 and "GITHUB_LOADER_PASS // initial=0 visited=7 retained=7" in result.stdout
    assert not any(marker in result.stdout for marker in
        ("GITHUB_LOADER_FAIL","TypeError:","ReferenceError:","Binding loop detected","Unable to assign"))
