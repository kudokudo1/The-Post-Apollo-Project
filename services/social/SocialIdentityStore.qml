pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../../components"
import "SocialIdentityPolicy.js" as IdentityPolicy
import qs.services.social

// Single writer for Social identity ORGANIZATION metadata. Sessions, browser
// profiles, QR pairing, secret storage and live account switching stay separate.
// Missing config is an in-memory default; disk writes need an explicit action.
Scope {
    id: identities

    readonly property string storagePath:
        Quickshell.dataDir + "/social-identities-v1.json"

    property string storageState: "loading"
    property string errorCode: ""
    property string familyActionError: ""
    property string identityActionError: ""
    property var document: IdentityPolicy.initialDocument()
    property var pendingDocument: null
    readonly property var snapshot:
        IdentityPolicy.view(storageState, document, errorCode)

    function acceptLoaded(raw) {
        if (storageState === "saving")
            return;
        const result = IdentityPolicy.parse(raw);
        if (!result.ok) {
            document = IdentityPolicy.initialDocument();
            storageState = result.reason === "UNSUPPORTED_VERSION"
                           ? "unsupported" : "error";
            errorCode = result.reason;
            return;
        }
        document = result.document;
        storageState = "ready";
        errorCode = "";
    }

    RepeatOperationLifecycle { id: readLifecycle }
    readonly property alias readbackLifecycle: readLifecycle
    function reloadFromDisk() {
        if (storageState === "saving" || storageState === "loading" || readLifecycle.busy)
            return false;
        if (!readLifecycle.begin("local-identities")) return false;
        storageState = "loading";
        errorCode = "";
        identityFile.reload();
        return true;
    }

    function stage(result) {
        if (readLifecycle.busy || (storageState !== "ready" && storageState !== "empty")
                || !result || result.ok !== true)
            return false;
        readLifecycle.reset();
        pendingDocument = result.document;
        storageState = "saving";
        errorCode = "";
        // No optimistic visibility and no overwrite of invalid/newer schema.
        identityFile.setText(JSON.stringify(pendingDocument, null, 2) + "\n");
        return true;
    }

    // Expose validation codes to the CPU++ editor while retaining the same
    // single atomic identity writer. No live account or tenant action.
    function applyIdentityAction(result) {
        if (storageState !== "ready" && storageState !== "empty") {
            identityActionError = "STORAGE_UNAVAILABLE";
            return false;
        }
        if (!result || result.ok !== true) {
            identityActionError = result && result.reason
                                  ? result.reason : "INVALID_ACTION";
            return false;
        }
        identityActionError = "";
        return stage(result);
    }

    function createIdentity(name, mode, copyFromId) {
        return applyIdentityAction(IdentityPolicy.create(
            document, name, mode, copyFromId));
    }

    function renameIdentity(id, name) {
        return applyIdentityAction(IdentityPolicy.renameIdentity(
            document, id, name));
    }

    // No compulsory backup/archive. Refuse removal while other local stores
    // still reference the stable identity key, instead of orphaning data.
    // This removes only a Social layout ID, never a provider login.
    function removeIdentity(id) {
        const result = IdentityPolicy.removeIdentity(document, id);
        if (!result.ok)
            return applyIdentityAction(result);
        if (storageState !== "ready") {
            identityActionError = "STORAGE_UNAVAILABLE";
            return false;
        }
        if (SocialAccountDetailsStore.state !== "ready"
                || SocialOrganizationLinksStore.state !== "ready") {
            identityActionError = "RELATED_DATA_UNAVAILABLE";
            return false;
        }
        const linked = SocialOrganizationLinksStore.saved.links.some(function(link) {
            return link.identityId === id;
        });
        if (linked) {
            identityActionError = "UNLINK_ORGANIZATION_FIRST";
            return false;
        }
        const saved = SocialAccountDetailsStore.saved.identities;
        if (Object.prototype.hasOwnProperty.call(saved, id)) {
            identityActionError = "CLEAR_CONTACT_AND_ACCOUNT_NAMES_FIRST";
            return false;
        }
        return applyIdentityAction(result);
    }

    // A UI layout preference only. The running service, native adapter and
    // browser profiles are deliberately NOT changed by this operation.
    function selectIdentity(id) {
        return stage(IdentityPolicy.select(document, id));
    }

    // User-clicked family header. Persist only the current identity layout;
    // no service, browser profile or account-session activation.
    function toggleFamily(familyId) {
        return stage(IdentityPolicy.toggleFamily(document, familyId));
    }

    // Preserve useful validation feedback without publishing an unsaved edit.
    function applyFamilyAction(result) {
        if (storageState !== "ready" && storageState !== "empty") {
            familyActionError = "STORAGE_UNAVAILABLE";
            return false;
        }
        if (!result || result.ok !== true) {
            familyActionError = result && result.reason
                                ? result.reason : "INVALID_ACTION";
            return false;
        }
        familyActionError = "";
        return stage(result);
    }

    function createFamily(name) {
        return applyFamilyAction(IdentityPolicy.createFamily(document, name));
    }

    function renameFamily(familyId, name) {
        return applyFamilyAction(IdentityPolicy.renameFamily(
            document, familyId, name));
    }

    function moveAppToFamily(appId, familyId) {
        return applyFamilyAction(IdentityPolicy.moveAppToFamily(
            document, appId, familyId));
    }

    // Reuse the sole guarded, atomic organization writer. Never route a
    // layout edit through service providers or desktop window management.
    function reorderFamily(familyId, direction) {
        return applyFamilyAction(IdentityPolicy.reorderFamily(
            document, familyId, direction));
    }

    function reorderApp(familyId, appId, direction) {
        return applyFamilyAction(IdentityPolicy.reorderApp(
            document, familyId, appId, direction));
    }

    // Direct placement checks the exact identity/layout captured at press.
    // Both manual arrows and these drops use the same pure placement policy
    // and existing single atomic writer; no intermediate saves.
    function placeFamily(familyId,anchorId,after,identityId,signature) {
        if(snapshot.activeId!==identityId||snapshot.layoutSignature!==signature)
            return applyFamilyAction({ok:false,reason:"LAYOUT_CHANGED"});
        return applyFamilyAction(IdentityPolicy.placeFamily(document,familyId,anchorId,after));
    }
    function placeApp(appId,sourceFamilyId,targetFamilyId,anchorId,after,identityId,signature) {
        if(snapshot.activeId!==identityId||snapshot.layoutSignature!==signature)
            return applyFamilyAction({ok:false,reason:"LAYOUT_CHANGED"});
        return applyFamilyAction(IdentityPolicy.placeApp(document,appId,sourceFamilyId,targetFamilyId,anchorId,after));
    }
    function setAppHidden(appId, hidden) {
        return applyFamilyAction(IdentityPolicy.setAppHidden(
            document, appId, hidden));
    }

    // This operation has no provider/session side effects. The policy refuses
    // to remove an occupied family without an explicit different destination.
    function removeFamily(familyId, targetFamilyId) {
        return applyFamilyAction(IdentityPolicy.removeFamily(
            document, familyId, targetFamilyId));
    }

    FileView {
        id: identityFile
        path: identities.storagePath
        watchChanges: false
        atomicWrites: true
        blockWrites: false
        printErrors: false

        onLoaded: {
            identities.acceptLoaded(identityFile.text());
            if (readLifecycle.busy)
                readLifecycle.complete(readLifecycle.ticket,identities.storageState==="ready"?"success":"failure");
        }

        onLoadFailed: function(error) {
            if (identities.storageState === "saving")
                return;
            if (error === FileViewError.FileNotFound) {
                identities.document = IdentityPolicy.initialDocument();
                identities.storageState = "empty";
                identities.errorCode = "";
            } else {
                identities.storageState = "error";
                identities.errorCode = "FILE_LOAD_FAILED";
            }
            if (readLifecycle.busy) readLifecycle.complete(readLifecycle.ticket,
                identities.storageState==="empty"?"success":"failure");
        }

        onSaved: {
            if (identities.storageState !== "saving" || !identities.pendingDocument)
                return;
            identities.document = identities.pendingDocument;
            identities.pendingDocument = null;
            identities.storageState = "ready";
            identities.errorCode = "";
            identities.identityActionError = "";
        }

        onSaveFailed: function(error) {
            identities.pendingDocument = null;
            identities.storageState = "error";
            identities.errorCode = "FILE_SAVE_FAILED";
            identities.familyActionError = "FILE_SAVE_FAILED";
            identities.identityActionError = "FILE_SAVE_FAILED";
        }
    }
}
