import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import Qt.labs.folderlistmodel
import org.kde.kirigami as Kirigami
import Pocknix.Ui

// Pick a folder, or a file when nameFilters is set: the app's places, each browsed from its own
// root (Up stops there, so the pick stays inside the user's storage). Qt's own dialogs fall back to
// a small desktop tree under gamescope and to a separate portal window, out of the pad's reach.
Sheet {
    id: sheet
    property string title
    // [{ label, detail, path, icon, browse }]: browse = open the folder, else pick it as it is
    property var places: []
    property string newFolderName: "ROMs"
    // e.g. ["*.conf"]: list matching files too, and pick one of them
    property var nameFilters: []
    readonly property bool picksFile: nameFilters.length > 0
    signal picked(string path)

    property var place: null
    property string folder: ""
    property bool naming: false
    readonly property bool browsing: place !== null
    // FolderListModel lists the working directory in place of a folder that is not there (a
    // card taken out), so check what it actually loaded.
    readonly property bool missing: dirs.status === FolderListModel.Ready
        && decodeURIComponent(dirs.folder.toString().replace("file://", "")) !== folder
    readonly property string shownPath: !place ? ""
        : [place.label].concat(folder.slice(place.path.length).split("/").filter(p => p)).join(" › ")

    function browse(path) {
        folder = path.length > 1 && path.endsWith("/") ? path.slice(0, -1) : path
        naming = false
    }
    // Folder before place, so the sheet never browses with no folder.
    function activate(e) {
        if (browsing && !e.dir) {
            choose(e.path)
        } else if (browsing) {
            browse(e.path)
        } else if (e.browse) {
            browse(e.path)
            place = e
        } else {
            choose(e.path)
        }
    }
    function up() {
        browse(folder.slice(0, folder.lastIndexOf("/")) || "/")
    }
    function choose(path) {
        close()
        picked(path)
    }
    // Back one level: the name field, then up to the place's root, then the places, then closed.
    function back() {
        if (naming)
            naming = false
        else if (place && folder === place.path)
            place = null
        else if (browsing)
            up()
        else
            close()
    }
    // The name field takes focus when it shows and gives it back when it hides.
    onNamingChanged: {
        if (naming)
            nameField.forceActiveFocus(Qt.TabFocusReason)
        else if (opened)
            (Nav.navigable(list) ? list : Nav.first(buttons, true) || list).forceActiveFocus(Qt.TabFocusReason)
    }
    height: areaHeight - Theme.spacing * 4
    backHint: browsing || naming ? qsTr("Back") : qsTr("Close")
    // Escape is back(), not close: one press must not throw away a deep browse
    closePolicy: QQC2.Popup.CloseOnPressOutside
    initialFocus: list
    onOpened: {
        place = null
        naming = false
    }

    FolderListModel {
        id: dirs
        folder: sheet.folder !== "" ? "file://" + sheet.folder : ""
        showFiles: sheet.picksFile
        showDirsFirst: true
        caseSensitive: false
        nameFilters: sheet.nameFilters
        showDotAndDotDot: false
        showHidden: false
        // lost+found and other root-only folders cannot be opened, let alone hold games
        showOnlyReadable: true
        sortCaseSensitive: false
        // An empty folder leaves nothing to focus in the list: the buttons below take it.
        onStatusChanged: {
            if (status === FolderListModel.Ready && list.activeFocus && list.count === 0) {
                const t = Nav.first(buttons, true)
                if (t)
                    t.forceActiveFocus(Qt.TabFocusReason)
            }
        }
    }

    Job {
        id: mkdirJob
        property string path
        onFinished: code => {
            if (code === 0)
                sheet.browse(path)
            else
                mkdirError.text = error
        }
    }

    contentItem: ColumnLayout {
        spacing: Theme.spacing
        Keys.onEscapePressed: sheet.back()

        QQC2.Label {
            Layout.fillWidth: true
            text: sheet.browsing ? sheet.shownPath : sheet.title
            font.bold: true
            font.pointSize: Theme.titleFontSize
            elide: Text.ElideLeft
        }

        ListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            spacing: Theme.smallSpacing
            model: !sheet.browsing ? sheet.places : sheet.missing ? [] : dirs
            QQC2.ScrollBar.vertical: QQC2.ScrollBar {}
            activeFocusOnTab: count > 0
            highlightMoveDuration: 0
            // same trap as the row's tap: activate() swaps the model, so nothing may follow it
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Select || event.key === Qt.Key_Space || event.key === Qt.Key_Return) {
                    event.accepted = true
                    if (currentItem)
                        sheet.activate(currentItem.entry)
                }
            }
            // a folder loads after the swap, so the first row arrives with no current one
            onCountChanged: if (count > 0 && currentIndex < 0) currentIndex = 0

            delegate: Rectangle {
                id: row
                required property var model
                readonly property var entry: sheet.browsing
                    ? { label: model.fileName, detail: "", path: model.filePath, dir: model.fileIsDir,
                        icon: model.fileIsDir ? "folder-symbolic" : "text-x-generic-symbolic" }
                    : model.modelData

                width: ListView.view.width
                height: Math.max(Theme.touchTarget, rowLayout.implicitHeight + Theme.smallSpacing * 2)
                radius: Theme.radius
                color: tap.pressed ? Theme.surfaceHigh : Theme.background

                RowLayout {
                    id: rowLayout
                    anchors.fill: parent
                    anchors.leftMargin: Theme.spacing
                    anchors.rightMargin: Theme.spacing
                    spacing: Theme.spacing

                    Kirigami.Icon {
                        implicitWidth: Theme.iconSize * 0.6
                        implicitHeight: implicitWidth
                        source: row.entry.icon || "folder-symbolic"
                        isMask: true
                        color: Theme.text
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        QQC2.Label {
                            Layout.fillWidth: true
                            text: row.entry.label
                            elide: Text.ElideRight
                        }
                        QQC2.Label {
                            Layout.fillWidth: true
                            visible: text !== ""
                            text: row.entry.detail || ""
                            color: Theme.textMuted
                            font.pointSize: Theme.smallFontSize
                            elide: Text.ElideMiddle
                        }
                    }
                    Kirigami.Icon {
                        visible: sheet.browsing ? row.entry.dir : row.entry.browse
                        implicitWidth: Theme.iconSize * 0.45
                        implicitHeight: implicitWidth
                        source: "go-next-symbolic"
                        isMask: true
                        color: Theme.textMuted
                    }
                }

                // inside the row: the list clips anything outside it
                FocusRing {
                    anchors.margins: 0
                    shown: row.ListView.isCurrentItem && list.activeFocus
                }
                TapHandler {
                    id: tap
                    // One call, nothing after it: the sheet swaps or reloads the model, which
                    // destroys this row mid-handler and its ids (sheet included) stop resolving.
                    onTapped: sheet.activate(row.entry)
                }
            }
        }

        QQC2.Label {
            Layout.fillWidth: true
            visible: sheet.browsing && dirs.status === FolderListModel.Ready && (sheet.missing || dirs.count === 0)
            text: sheet.missing ? qsTr("This folder no longer exists.")
                : sheet.picksFile ? qsTr("Nothing to pick in here.") : qsTr("No folders in here yet.")
            color: Theme.textMuted
        }

        // Steam's keyboard (Steam + X) types here in game mode.
        RowLayout {
            Layout.fillWidth: true
            visible: sheet.naming
            spacing: Theme.spacing

            QQC2.TextField {
                id: nameField
                Layout.fillWidth: true
                implicitHeight: Theme.touchTarget
                placeholderText: qsTr("Folder name")
                onAccepted: if (create.enabled) create.clicked()
            }
            Button {
                id: create
                enabled: !mkdirJob.running && /^[^/]+$/.test(nameField.text.trim()) && nameField.text.trim() !== "."
                    && nameField.text.trim() !== ".."
                text: qsTr("Create")
                onClicked: {
                    mkdirError.text = ""
                    mkdirJob.path = sheet.folder.replace(/\/$/, "") + "/" + nameField.text.trim()
                    mkdirJob.start(["/usr/bin/mkdir", "--", mkdirJob.path])
                }
            }
        }
        QQC2.Label {
            id: mkdirError
            Layout.fillWidth: true
            visible: sheet.naming && text !== ""
            color: Theme.negative
            wrapMode: Text.WordWrap
        }

        RowLayout {
            id: buttons
            Layout.fillWidth: true
            spacing: Theme.spacing

            Button {
                visible: sheet.browsing
                icon.name: "go-up-symbolic"
                text: sheet.place && sheet.folder === sheet.place.path ? qsTr("Places") : qsTr("Up")
                onClicked: sheet.place && sheet.folder === sheet.place.path ? sheet.place = null : sheet.up()
            }
            Button {
                visible: sheet.browsing && !sheet.naming && !sheet.missing && !sheet.picksFile
                icon.name: "folder-new-symbolic"
                text: qsTr("New folder")
                onClicked: {
                    nameField.text = sheet.newFolderName
                    mkdirError.text = ""
                    sheet.naming = true
                }
            }
            Item { Layout.fillWidth: true }
            Button {
                visible: !sheet.browsing || sheet.picksFile
                text: qsTr("Cancel")
                onClicked: sheet.close()
            }
            Button {
                visible: sheet.browsing && !sheet.picksFile
                enabled: !sheet.missing
                text: qsTr("Use this folder")
                kind: Button.Primary
                onClicked: sheet.choose(sheet.folder)
            }
        }
    }
}
