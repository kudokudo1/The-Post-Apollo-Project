import QtQuick
import "NotificationTimeInk.js" as TimeInk

// The same canonical shaped selectable text and hidden ink mask as weather
// reports. Public raw receipt time remains intact across display changes.
WeatherReportText {
    id:root
    property string rawText:""
    property bool use24Hour:false
    property bool formatTime:true
    textFormat:Text.StyledText
    documentSelectionValue:rawText
    text:formatTime?TimeInk.timestampMarkup(rawText,use24Hour,Colors.white,Colors.cyan,Colors.orange,false):TimeInk.escape(rawText)
    glowText:formatTime?TimeInk.timestampMarkup(rawText,use24Hour,Colors.white,Colors.cyan,Colors.orange,true):TimeInk.escape(rawText)
}
