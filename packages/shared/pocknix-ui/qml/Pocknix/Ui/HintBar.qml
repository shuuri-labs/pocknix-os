import QtQuick
import QtQuick.Controls as QQC2
import Pocknix.Ui

// The button map for where focus is now. Face buttons are drawn by position, not letter: boards
// print different letters on the same buttons.
Rectangle {
    id: bar
    // [{ button: "dpad" | "south" | "east", text }]
    property var hints: []

    implicitHeight: Theme.hintBarHeight
    color: Theme.surface

    Rectangle {
        width: parent.width
        height: 1
        color: Theme.border
    }

    Row {
        anchors.right: parent.right
        anchors.rightMargin: Theme.spacing
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.spacing * 1.5

        Repeater {
            model: bar.hints
            Row {
                required property var modelData
                spacing: Theme.smallSpacing

                Glyph {
                    anchors.verticalCenter: parent.verticalCenter
                    button: modelData.button
                }
                QQC2.Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.text
                    color: Theme.textMuted
                    font.pointSize: Theme.smallFontSize
                }
            }
        }
    }

    component Glyph: Item {
        id: glyph
        property string button
        readonly property real size: Theme.hintBarHeight * 0.55
        readonly property real dot: size / 3

        implicitWidth: size
        implicitHeight: size

        Rectangle {
            visible: glyph.button === "dpad"
            anchors.centerIn: parent
            width: glyph.size
            height: glyph.dot
            radius: 2
            color: Theme.text
        }
        Rectangle {
            visible: glyph.button === "dpad"
            anchors.centerIn: parent
            width: glyph.dot
            height: glyph.size
            radius: 2
            color: Theme.text
        }
        Repeater {
            model: glyph.button === "dpad" ? [] : ["north", "east", "south", "west"]
            Rectangle {
                required property string modelData
                required property int index
                x: [1, 2, 1, 0][index] * glyph.dot
                y: [0, 1, 2, 1][index] * glyph.dot
                width: glyph.dot
                height: glyph.dot
                radius: width / 2
                color: modelData === glyph.button ? Theme.text : "transparent"
                border.width: 1
                border.color: Theme.textMuted
            }
        }
    }
}
