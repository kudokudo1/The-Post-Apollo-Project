# Trash, cleanup, Shelf and Social // ownership review

PATIENT // The-Post-Apollo-Project
BASE // `main 164cb77a42e31dd924b0510a719f1032f316d80c`
SCOPE // Source architecture, existing behavior, verification gaps and candidate integrations. This guide changes **no authority**. No personal records or live filesystem operations were inspected or performed.

## The distinction that matters

A shared visual action can request a lifecycle review. It is not a universal writer. The originating owner must decide what object is being changed, whether it is still the same object, and what recovery means. A file, a media reference, a cleanup-queue entry, a managed archive copy and a Social organization record are different objects even when represented by similar controls.

| Surface | Actual owner and current operation | Recovery and boundary |
| --- | --- | --- |
| Trash / BURN | [Trash module](../../modules/Trash.qml), [Trash CLI](trash_cli.py): reviewed ordinary filesystem entries; GIO trash, restore and separately confirmed permanent burn. | Restore applies to the actual trashed entry, not an arbitrary same-name path; permanent burn is not restore. No implicit general application deletion authority. |
| CLEANUP | [Trash module](../../modules/Trash.qml) embeds [Camera cleanup view](../../widgets/CameraCleanupView.qml); [CameraW](../../widgets/CameraW.qml) owns screenshot inventory, queue, preview and lifecycle request. | Removing from a work queue is not deleting a source. Camera is a concrete owner integration, not a generic sweep of unrelated directories. See [U5–U7 integration](UNIVERSAL-CAMERA-INTEGRATION-U5-U7.md). |
| ARCHIVE | Existing managed-copy lifecycle and separate [V2 archive store](archive_store_v2.py). [V3e envelope review](ARCHIVE-RETRIEVAL-CONTRACT-V3E.md) remains protected/offline, not production retrieval authority. | An independently preserved copy is not a GIO trash entry or an ordinary file move. Protected source approval, trust history and retrieval remain separate. |
| Shelf FILES | [CredenzaW](../../widgets/CredenzaW.qml), [FileService](../../services/files/FileService.qml), [Shelf mutation helper](../credenza_file_mutation.py): immediate directory browsing, explicit ordinary file open, folder creation, same-directory rename of permitted Home items. Preparation binds directory/source identity; destinations are no-clobber. | No generic file Trash/Delete control is present. The file browser is not a grant to mutate arbitrary files. MEDIA and FILES have independent provider instances/selections. |
| Shelf/Hi-Fi media | Shelf sets out an exact source reference as a carrier or cassette. Receiver independently validates playable formats. [MPD backend](../media/headless_mpd.py) removes a numeric queue entry with `deleteid`; [controller](../media/media_controller.py) protects the active track. | Retiring/discarding a carrier or removing a playback queue entry does not remove the referenced source file. Do not treat a PID, socket, media ID, provider item or catalog ref as a deletable path. See [U8](UNIVERSAL-MEDIA-DELETE-INVENTORY-U8.md). |
| Social organizations | [SocialLocalOrgArchivedRemoval](../../services/social/SocialLocalOrgArchivedRemoval.py) owns local organization records: reversible Archive/Restore or explicit permanent removal of active or archived records. | The owner requires exact record/name/revision, two presses, seven writer locks, no dependent references and no cascade. Direct removal has no easy undo. The operator withdrew mandatory archive/backup: optional backup is not an automatic prerequisite. See [v1.1 superseding decision](../../MODEL/contracts/social-archive-tray-and-safe-removal-v1.md#superseded-safety-gate--v11-operator-decision-2026-11-04). This is not deletion of actual legal entities, remote accounts or filesystem paths. |
| Universal Connections | [ConnectionsRegistry](../../services/connections/ConnectionsRegistry.qml) consumes Social identity/account facts; [ConnectionsBroker](../../services/connections/ConnectionsBroker.qml) has `credentialActionsEnabled: false`. | The current broker does not authorize remote account or credential lifecycle mutations. A local Social record removal must not be translated into account revocation or online deletion. |

[TrashLifecycleActionDeck](../../components/TrashLifecycleActionDeck.qml) is request-only; new consumers default hidden/unavailable and protected. Its presentation flags/tokens are not authentication. [U2](UNIVERSAL-LIFECYCLE-REVIEW-U2.md) is deny-only for untrusted owner reports. Neither creates new deletion authority.

## Concrete audit findings

Two reproduced inconsistencies were repaired in **separate local review commits**; the base above does not yet contain these repairs. No production native UI or live deletion acceptance is claimed.

| Baseline problem | Scoped repair and verification |
| --- | --- |
| U8 reported `DRIFT_OWNER_REVIEW_REQUIRED` because its 150,000-byte source limit rejected the actual 1,096,683-byte `MediaDeckW.qml`; this meant it could not inspect the current UI for a new lifecycle action deck. | Local `2b1ab92354fdc665855ce26dfd0e47f6b9f04b45`: a dedicated 2 MiB bound on this exact fixed repository path (consistent with U1), retaining the 150,000-byte bound elsewhere. No-follow/nonblocking open and exact stat witness retained; bounded read. 7/7 U8 tests passed; current report `INVENTORIED_READ_ONLY`, nine source witnesses/four boundaries; action authority and generic Trash eligibility remain false. |
| Trash launcher source test expected unconditionally forwarded resize steps. Shared WidgetChrome now dispatches only when `!root.useLocalTrayTools`, and Trash does not opt into contextual Tray management. Baseline 1/21 failed. | Local `d95a6e45f93ea2d88b892ae80068d5e1c11b9b52`: test-only update proving the actual default null host, forwarding, opt-in guard and Trash's own step route. 21/21 passed. No runtime edit. |

Additional source/isolated verification: U2 deny-only 21/21, lifecycle registration 3/3, fictional Social direct-removal tests 11/11, Shelf storage witness 1/1 in private temporary HOME/XDG. This is not production execution, successful user data deletion, or a claim that all Trash CI passed. The [GIO product acceptance P1](TRASH-PRODUCT-ACCEPTANCE-P1.md) explicitly reserves its destructive acceptance fixture for GitHub Actions; it was **not** run on the workstation. The existing [U8](UNIVERSAL-MEDIA-DELETE-INVENTORY-U8.md) and [Social v1.1](../../MODEL/contracts/social-archive-tray-and-safe-removal-v1.md) owner records remain the detailed contracts.

## Safe next candidate integrations (not yet implemented)

1. **Shelf → recoverable filesystem Trash.** An explicit selected regular local file may request the existing GIO review path; keep source/directory identity, permitted root, preview and stale-selection refusal, then return a real recoverable receipt for that entry. Restore must not overwrite an existing unrelated file. Start with fictional temporary files and no permanent burn. Never use the Shelf carrier identity alone as file-deletion authority.
2. **Camera CLEANUP visibility.** Clarify the existing difference between clearing an entry from the Camera queue and sending a real screenshot to recoverable Trash. Qualify preview, cancellation, receipt and restore in the existing owner path before extending any cleanup source.
3. **Social lifecycle clarity.** Keep local Archive/Restore and direct permanent removal visibly distinct, preserving the user's existing two-press and dependency contract. Separate remote account lifecycle remains owned by the appropriate authorized Connections/account service. No forced archival, backup dependency or cascade.
4. **Inventory drift maintenance.** Keep read-only owner/source inventory current as components grow. An unreadable or changed source is a review signal, not an automatic deletion grant or a reason to weaken guard tests.

No proposal above automatically changes disk contents, enables protected archive/Connections authority, or introduces unattended cleanup. New owners must establish exact object semantics and isolated tests before extending the common controls.
