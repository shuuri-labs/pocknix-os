import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Pocknix.Ui

// The children are the tab pages (TabPage).
QQC2.ApplicationWindow {
    id: root
    default property alias pages: stack.data
    property alias currentIndex: rail.currentIndex

    visible: true
    visibility: Host.gamescope ? Window.FullScreen : Window.AutomaticVisibility
    width: Theme.unit * 44
    height: Theme.unit * 26
    color: Theme.background

    palette {
        window: Theme.background
        windowText: Theme.text
        base: Theme.surface
        alternateBase: Theme.surfaceHigh
        text: Theme.text
        button: Theme.surfaceHigh
        buttonText: Theme.text
        highlight: Theme.accentFill
        highlightedText: Theme.accentText
        placeholderText: Theme.textMuted
        mid: Theme.border
        // Basic fills switches, progress bars and busy indicators with `dark`.
        dark: Theme.accent
        light: Theme.surfaceHigh
        midlight: Theme.surfaceHigh
        shadow: "#000000"
        toolTipBase: Theme.surfaceHigh
        toolTipText: Theme.text
    }

    // { title, text, confirmText, hold, danger, yes }: yes() runs on confirm.
    function ask(o) {
        askSheet.title = o.title
        askSheet.text = o.text || ""
        askSheet.confirmText = o.confirmText || qsTr("OK")
        askSheet.cancelText = o.notice ? "" : qsTr("Cancel")
        askSheet.hold = !!o.hold
        askSheet.danger = !!o.danger
        askSheet.yes = o.yes || null
        askSheet.open()
    }
    function notice(title, text) {
        ask({ title: title, text: text, notice: true })
    }
    // A success with nothing to act on; anything to read or act on goes in notice().
    function toast(title, text) {
        toaster.show(title, text)
    }

    // Only the TabPage children are pages: a Repeater making them sits among them.
    readonly property var tabPages: Array.from(stack.children).filter(c => c instanceof TabPage)
    readonly property TabPage currentPage: tabPages[rail.currentIndex] || null

    // a key no control used; the map is in the pocknix-ui README
    function navigate(key) {
        const f = activeFocusItem
        const sheet = Nav.topSheet
        if (sheet) {
            if (key === Qt.Key_Escape) {
                if (sheet.closePolicy & QQC2.Popup.CloseOnEscape)
                    sheet.close()
                return
            }
            if (key === Qt.Key_Select)
                return
            const cur = Nav.owner(f, sheet.contentItem)
            const t = cur ? Nav.move(cur, key, sheet.contentItem) : Nav.first(sheet.contentItem, true)
            if (t)
                focusOn(t)
            return
        }
        if (rail.visible && Nav.within(f, rail)) {
            if (key === Qt.Key_Right || key === Qt.Key_Select)
                enterPage()
            return
        }
        const cur = currentPage ? Nav.owner(f, currentPage) : null
        if (!cur) {
            // in a touch-only field (ClickFocus) or nowhere: Escape leaves, anything else re-enters
            if (key === Qt.Key_Escape)
                focusRail()
            else
                enterPage()
        } else if (key === Qt.Key_Escape) {
            focusRail()
        } else if (key !== Qt.Key_Select) {
            const t = Nav.move(cur, key, currentPage)
            if (t)
                focusOn(t)
            else if (key === Qt.Key_Left)
                focusRail()
        }
    }
    function focusOn(item) {
        item.forceActiveFocus(Qt.TabFocusReason)
    }
    function focusRail() {
        if (rail.visible)
            rail.focusCurrent()
        else
            enterPage()
    }
    // The control last focused on the page, else the one nearest where it was, else the first.
    function enterPage() {
        const page = currentPage
        if (!page)
            return
        let t = Nav.navigable(page.navItem) && Nav.within(page.navItem, page) ? page.navItem : null
        if (!t && page.navPos)
            t = Nav.nearest(page, page.contentItem.mapToItem(null, page.navPos.x, page.navPos.y))
        t = t || Nav.first(page, false)
        if (t)
            focusOn(t)
    }
    // Focus never rests on nothing, a hidden page or a control that went away or got disabled.
    function ensureFocus() {
        const f = activeFocusItem
        const sheet = Nav.topSheet
        if (sheet) {
            if (!Nav.takeFresh(sheet) && Nav.owner(f, sheet.contentItem))
                return
            const t = Nav.navigable(sheet.initialFocus) ? sheet.initialFocus : Nav.first(sheet.contentItem, true)
            if (t)
                focusOn(t)
            return
        }
        if (rail.visible && Nav.within(f, rail))
            return
        if (currentPage && Nav.owner(f, currentPage))
            return
        // a tapped touch-only field (ClickFocus) is not a target but keeps its focus
        if (!Host.keyNavigation && Nav.within(f, currentPage) && (f instanceof TextInput || f instanceof TextEdit))
            return
        // a popup that is not a Sheet (the Toast takes none) keeps what it has
        if (Nav.within(f, QQC2.Overlay.overlay))
            return
        if (currentPage && (Nav.within(f, currentPage) || (lastInPage && !Nav.within(f, stack))))
            enterPage()
        else
            focusRail()
    }
    // whether focus was last on a page rather than the rail, for a control that vanished
    property bool lastInPage: false
    onActiveFocusItemChanged: {
        const f = activeFocusItem
        if (rail.visible && Nav.within(f, rail)) {
            lastInPage = false
        } else if (currentPage) {
            const o = Nav.owner(f, currentPage)
            if (o) {
                lastInPage = true
                currentPage.navItem = o
                currentPage.navPos = o.mapToItem(currentPage.contentItem, o.width / 2, o.height / 2)
            }
        }
        Qt.callLater(ensureFocus)
    }
    onCurrentIndexChanged: Qt.callLater(ensureFocus)
    Component.onCompleted: Qt.callLater(ensureFocus)

    Connections {
        target: Host
        function onNavKey(window, key) {
            if (window === root)
                root.navigate(key)
        }
        function onKeyNavigationChanged() {
            if (Host.keyNavigation)
                Qt.callLater(root.ensureFocus)
        }
    }
    Connections {
        target: Nav
        function onTopSheetChanged() {
            Qt.callLater(root.ensureFocus)
        }
    }

    // The button map: what the d-pad and the face buttons do where focus is now.
    readonly property var hints: {
        const f = activeFocusItem
        const sheet = Nav.topSheet
        const move = { button: "dpad", text: qsTr("Move") }
        const select = { button: "south", text: f && f.holdToConfirm ? qsTr("Hold to confirm") : qsTr("Select") }
        if (sheet)
            return [move, select].concat(sheet.backHint ? [{ button: "east", text: sheet.backHint }] : [])
        if (rail.visible && Nav.within(f, rail))
            return [{ button: "dpad", text: qsTr("Pages") }, { button: "south", text: qsTr("Open") }]
        return [move, select].concat(rail.visible ? [{ button: "east", text: qsTr("Back") }] : [])
    }

    RowLayout {
        anchors.fill: parent
        anchors.bottomMargin: Theme.hintBarHeight
        spacing: 0

        NavRail {
            id: rail
            Layout.fillHeight: true
            visible: root.tabPages.length > 1
            pages: root.tabPages.map(p => ({ title: p.title, icon: p.icon }))
        }

        StackLayout {
            id: stack
            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: rail.currentIndex
            // Monochrome theme icons take Kirigami's text colour.
            Kirigami.Theme.inherit: false
            Kirigami.Theme.textColor: Theme.text
            Kirigami.Theme.backgroundColor: Theme.background
            Kirigami.Theme.highlightColor: Theme.accent
        }
    }

    // in the overlay, over the dimming: a sheet's own hints must stay readable
    HintBar {
        parent: QQC2.Overlay.overlay
        z: 1000
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        hints: root.hints
    }

    ConfirmSheet {
        id: askSheet
        property var yes: null
        onAccepted: {
            const f = yes
            yes = null
            if (f)
                f()
        }
    }

    Toast {
        id: toaster
        // centred on the pages, not the whole window
        x: (rail.visible ? rail.width : 0) + (root.width - (rail.visible ? rail.width : 0) - width) / 2
    }
}
