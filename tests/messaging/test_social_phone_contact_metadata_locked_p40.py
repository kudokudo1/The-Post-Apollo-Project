"""P40 contact detail UX: honest, locked Favorite/Notes/Edit/Email affordances.

Source-only tests. No production grant, real contacts, local storage, user
vault, iPhone provider actions, keyring or desktop installation.
"""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
DETAIL = ROOT / "widgets/messanger/PhoneContactDetail.qml"
PANE = ROOT / "widgets/messanger/PhonePane.qml"


class LockedContactMetadataTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.detail = DETAIL.read_text(encoding="utf-8")
        cls.pane = PANE.read_text(encoding="utf-8")

    def part(self, start, end):
        return self.detail.split(start, 1)[1].split(end, 1)[0]

    def test_no_fake_metadata_write_authority_or_optimistic_state(self):
        self.assertIn("readonly property bool personalMetadataWritable: false",
                      self.detail)
        self.assertIn("VERIFIED CONTACT SAVE HOST REQUIRED", self.detail)
        self.assertIn('visible: contact !== null', self.detail)
        for forbidden in (
            "Process {", "XMLHttpRequest", "LocalStorage", "FileView",
            "secret-tool", "PhonePersonalContactVault",
            "PhonePersonalHostGateP36", "PhonePersonalKeyringP36",
            "PhonePersonalSignedTrustP37", "PhonePersonalSignedSourceP39",
            "sendMessage(", "savePersonalApproval(", "requestCallAction(",
            "readOnly: false", "TextEdit {", "TextArea {",
            "onTextChanged:", "onEditingFinished:",
            "favoriteChanged(", "noteSaved(", "Qt.openUrlExternally(",
        ):
            self.assertNotIn(forbidden, self.detail)

    def test_header_edit_opens_unsaved_preview_but_never_authorizes_save(self):
        header = self.part("id: contactHeader", 'text: detail.contact ?')
        self.assertIn('text: "IPHONE CONTACT // PERSONAL // READ ONLY"', header)
        self.assertIn('label: "EDIT"', header)
        self.assertIn("width: Math.max(0, contactHeader.width - 84)", header)
        self.assertIn("interactive: detail.canOpenDraftPreview", header)
        self.assertIn("available: detail.canOpenDraftPreview", header)
        self.assertIn("onTriggered: detail.openDraftPreview()", header)
        self.assertIn("accentColor: Colors.orange", header)
        self.assertIn("readonly property bool personalMetadataWritable: false",
                      self.detail)
        self.assertIn("onContactChanged: {", self.detail)
        self.assertIn("closeDraftPreview();", self.detail)
        self.assertIn('faceTimeMode = "";', self.detail)
        self.assertIn("PhonePersonalDraftEditor {", self.detail)

    def test_call_message_email_and_separate_facetime_handoffs_stay_honest(self):
        row = self.part("id: contactActions", 'text: "PERSONAL // FAVORITE"')
        for label in ("CALL", "MESSAGE", "EMAIL", "FT AUDIO", "FT VIDEO"):
            self.assertIn('label: "' + label + '"', row)
        self.assertEqual(row.count("(contactActions.width - 12) / 3"), 3)
        self.assertEqual(row.count("(faceTimeActions.width - 8) / 2"), 2)
        self.assertIn("onTriggered: detail.callRequested()", row)
        self.assertIn("onTriggered: detail.messageRequested()", row)
        self.assertIn('onTriggered: detail.openFaceTimeMode("audio")', row)
        self.assertIn('onTriggered: detail.openFaceTimeMode("video")', row)
        self.assertIn("PhoneFaceTimeHandoff {", row)
        self.assertIn("interactive: false // Email routing not connected.", row)
        self.assertIn("available: false", row)
        self.assertIn("EMAIL still has no verified route.", self.detail)
        self.assertNotIn("Qt.openUrlExternally(", self.detail)

    def test_favorite_star_has_magenta_color_and_no_fake_toggle(self):
        favorite = self.part('text: "PERSONAL // FAVORITE"',
                             'text: "PERSONAL // NOTES"')
        self.assertIn('label: "☆ FAVORITE"', favorite)
        self.assertIn("accentColor: Colors.magenta", favorite)
        self.assertIn("interactive: detail.personalMetadataWritable", favorite)
        self.assertIn("available: detail.personalMetadataWritable", favorite)
        self.assertIn("detail.contact !== null", favorite)
        self.assertIn("NOT SAVED // UNAVAILABLE", favorite)
        self.assertIn("detail.personalMetadataStatus", favorite)
        self.assertNotIn("onTriggered:", favorite)
        self.assertNotIn("selected: true", favorite)

    def test_notes_panel_displays_no_private_user_data_and_cannot_save(self):
        notes = self.part('text: "PERSONAL // NOTES"',
                          'text: "SAVED PHONE NUMBERS"')
        for value in (
            "id: localNotesPlaceholder",
            'text: "NOTES UNAVAILABLE',
            "border.color: Colors.magenta",
            'label: "EDIT NOTE"',
            'label: "DELETE NOTE"',
            "accentColor: Colors.red",
            "destructive: true",
            "interactive: false",
            "The iPhone contact provider stays READ ONLY",
        ):
            self.assertIn(value, notes)
        self.assertEqual(notes.count("available: false"), 2)
        self.assertNotIn("onTriggered:", notes)
        self.assertNotIn("TextInput {", notes)
        self.assertNotIn("TextEdit {", notes)
        self.assertNotIn("note: detail.contact", notes)
        self.assertNotIn("phoneNumbers", notes)
        self.assertNotIn("emailAddresses", notes)

    def test_existing_selected_card_guards_and_real_call_paths_remain(self):
        self.assertIn("contact: phonePane.selectedPhoneContactCard", self.pane)
        self.assertIn("onCallRequested: phonePane.openSelectedContactForCall()",
                      self.pane)
        self.assertIn("onMessageRequested: phonePane.openSelectedContactMessages()",
                      self.pane)
        self.assertIn('selectedSection !== "CONTACTS"', self.pane)
        self.assertIn('personalReadStatus !== "LOCAL_SNAPSHOT"', self.pane)
        self.assertIn("onCallNumberRequested: function(number)", self.pane)
        self.assertIn('label: "MAKE CALL"', self.detail)
        self.assertIn('label: "REVIEW OUTGOING CALL"', self.pane)
        self.assertIn('label: "CONFIRM CALL"', self.pane)
        self.assertIn("sendEnabled: phoneReply.canSend", self.pane)
        self.assertIn("property var phoneReplyHost: null", self.pane)
        self.assertIn('handleStyle: "star"', self.detail)


if __name__ == "__main__":
    unittest.main()
