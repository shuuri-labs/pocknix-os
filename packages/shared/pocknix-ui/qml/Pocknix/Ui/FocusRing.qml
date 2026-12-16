import QtQuick
import Pocknix.Ui

// Drawn around its parent while `shown` and the pad or keys are in use; a tap hides it.
Rectangle {
    property bool shown: parent ? parent.activeFocus : false

    anchors.fill: parent
    anchors.margins: -Theme.focusRingWidth
    visible: shown && Host.keyNavigation
    color: "transparent"
    radius: Theme.radius + Theme.focusRingWidth
    border.width: Theme.focusRingWidth
    border.color: Theme.focusRing
}
