import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import Pocknix.Ui

// A Flickable, not a ScrollView: ScrollView drops mouse drags and flicks only for touch events,
// and gamescope can hand a window touch as Steam's emulated pointer.
Flickable {
    id: page
    property string title
    // theme icon name for the rail
    property string icon
    default property alias content: column.data
    // AppWindow's focus memory: the control last focused here and its centre in content coordinates
    property Item navItem: null
    property var navPos: null

    // The focused control stays on screen; one near either end scrolls all the way there.
    function reveal(item) {
        const r = item.mapToItem(contentItem, 0, 0, item.width, item.height)
        const m = Theme.spacing
        let y = contentY
        if (r.y - m < y)
            y = r.y + r.height + m <= height ? 0 : r.y - m
        else if (r.y + r.height + m > y + height)
            y = r.y - m >= contentHeight - height ? contentHeight - height : r.y + r.height + m - height
        y = Math.max(0, Math.min(y, contentHeight - height))
        if (y !== contentY) {
            scroll.to = y
            scroll.restart()
        }
    }

    contentWidth: width
    contentHeight: column.implicitHeight + Theme.spacing * 2
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    QQC2.ScrollBar.vertical: QQC2.ScrollBar {}

    ColumnLayout {
        id: column
        x: Theme.spacing
        y: Theme.spacing
        width: page.width - Theme.spacing * 2
        spacing: Theme.spacing
    }

    NumberAnimation {
        id: scroll
        target: page
        property: "contentY"
        duration: 150
        easing.type: Easing.OutCubic
    }
    Connections {
        target: page.Window.window
        function onActiveFocusItemChanged() {
            const f = page.Window.activeFocusItem
            if (page.visible && f && Nav.within(f, page.contentItem))
                page.reveal(f)
        }
    }
}
