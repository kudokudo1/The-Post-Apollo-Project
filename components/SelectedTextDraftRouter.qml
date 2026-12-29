pragma Singleton
import QtQuick

// Owner-dispatched, explicitly chosen local draft handoff. Never remembers
// selected text, accesses clipboard, writes a document or submits a prompt.
QtObject {
    property var notesDestination: null
    property var cherryDestination: null
    function request(destination, text) {
        if (typeof text !== "string" || !text.length || text.length > 65536 || text.indexOf("\x00") >= 0)
            return false
        const owner = destination === "notes" ? notesDestination
                    : destination === "cherry" ? cherryDestination : null
        if (typeof owner !== "function") return false
        return owner(text) === true
    }
}
