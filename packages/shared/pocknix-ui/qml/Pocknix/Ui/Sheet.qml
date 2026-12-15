import QtQuick
import QtQuick.Controls as QQC2
import Pocknix.Ui

// Every sheet's frame, so a reskin of the sheets is one edit.
QQC2.Popup {
    id: sheet
    property real maxWidth: Theme.unit * 32
    // where pad and key focus lands on open; unset = the Primary button, else the first that is not Danger
    property Item initialFocus: null
    // what the east button does here, for the hint bar; "" when it does nothing
    property string backHint: closePolicy & QQC2.Popup.CloseOnEscape ? qsTr("Close") : ""
    // the window less the hint bar, which a sheet never covers
    readonly property real areaHeight: parent ? parent.height - Theme.hintBarHeight : 0

    parent: QQC2.Overlay.overlay
    x: parent ? (parent.width - width) / 2 : 0
    y: (areaHeight - height) / 2
    width: Math.min(parent ? parent.width - Theme.spacing * 4 : 0, maxWidth)
    modal: true
    focus: true
    onAboutToShow: Nav.sheetOpened(sheet)
    onClosed: Nav.sheetClosed(sheet)
    padding: Theme.spacing * 1.5
    background: Rectangle {
        color: Theme.surface
        radius: Theme.radius
        border.color: Theme.border
    }
}
