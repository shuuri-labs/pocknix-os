import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import Pocknix.Ui

TabPage {
    id: page
    property var app
    title: qsTr("System")
    icon: "system-software-update-symbolic"

    // null = not checked yet; else [[name, from, to], ...]
    property var updates: null
    property var snapshots: []
    property var internal: []
    property bool showAll: false
    // pocknix-fan-mode charging: PWM 0-255, -1 = not read yet
    property int chargingFan: -1
    // pocknix-speaker-dsp status: state=on|off, available=yes|no
    property var speakers: ({})
    readonly property var fanSteps: [[0, qsTr("Off")], [51, qsTr("Low")], [102, qsTr("Medium")], [153, qsTr("High")]]
    readonly property bool busy: app.logJobRunning || checkJob.running

    // newest first, as the list shows them
    function parseSnapshots(text) {
        try {
            return JSON.parse(text).map(s => ({ id: s.id, when: new Date(s.created), ok: s.ok, kernel: s.kernel,
                targets: s.targets.join(" ") + (s.more > 0 ? " " + qsTr("(+%1 more)").arg(s.more) : "") })).reverse()
        } catch (e) {
            return []
        }
    }
    function refresh() {
        app.refreshBase()
        snapJob.start(["/usr/bin/pocknix-rollback", "--list", "--json"])
    }
    function update() {
        app.run(qsTr("Updating"), ["/usr/bin/pocknix-update", "--gui"], { root: true, detached: true }, code => {
            refresh()
            if (code !== 0)
                return
            updates = []
            kernelJob.start(["/usr/bin/test", "-e", "/run/pocknix/reboot-required"])
        })
    }
    function rollback(s, flag) {
        app.ask({
            title: qsTr("Roll back to %1?").arg(s.when.toLocaleString(Qt.locale(), "d MMM, HH:mm")),
            text: qsTr("Everything that update changed is undone, including the kernel if the update included one. Games, saves, settings and logs are kept.")
                + "\n" + (flag ? qsTr("The internal install boots into that snapshot the next time you start from internal storage.")
                               : qsTr("Restart right after.")),
            confirmText: qsTr("Roll back"),
            hold: true,
            danger: true,
            yes: () => app.run(qsTr("Rolling back"),
                               ["/usr/bin/pocknix-rollback"].concat(flag ? [flag] : []).concat(["--to", s.id, "--yes"]),
                               { root: true }, code => {
                refresh()
                if (code === 0 && !flag)
                    app.askReboot(qsTr("Rolled back"), qsTr("A restart completes the rollback."))
                else if (code === 0)
                    app.toast(qsTr("Internal install rolled back"), qsTr("It starts in that state the next time you boot from internal storage."))
            })
        })
    }

    Component.onCompleted: {
        refresh()
        internalJob.start(["/usr/bin/pocknix-rollback", "--internal", "--list", "--json"], { root: true })
        updateState.start([app.jobRunner, "status", "update"])
        fanGetJob.start(["/usr/bin/pocknix-fan-mode", "charging"])
        speakerGetJob.start(["/usr/bin/pocknix-speaker-dsp", "status"])
    }

    // The snapshot hook marks an update that changed the kernel, Check run first or not.
    Job {
        id: kernelJob
        onFinished: code => {
            if (code === 0)
                page.app.askReboot(qsTr("Updated"), qsTr("The update includes a new kernel. Restart to use it."))
            else
                page.app.toast(qsTr("Updated"), qsTr("Pocknix is up to date."))
        }
    }
    Job {
        id: snapJob
        onFinished: code => page.snapshots = code === 0 ? page.parseSnapshots(output) : []
    }
    // Fails on a device booted from internal storage or without an internal install: no section.
    Job {
        id: internalJob
        onFinished: code => page.internal = code === 0 ? page.parseSnapshots(output) : []
    }
    // Reopened while an update runs: show it again.
    Job {
        id: updateState
        onFinished: code => {
            if (output.trim() === "running")
                page.app.run(qsTr("Finishing the update"), ["/usr/bin/pocknix-update", "--follow"],
                             { detached: true }, () => page.refresh())
        }
    }
    Job {
        id: fanGetJob
        onFinished: code => page.chargingFan = code === 0 ? parseInt(output) : -1
    }
    Job {
        id: fanSetJob
        onFinished: code => {
            if (code !== 0)
                page.app.notice(qsTr("Could not change the fan setting"), error)
            fanGetJob.start(["/usr/bin/pocknix-fan-mode", "charging"])
        }
    }
    Job {
        id: speakerGetJob
        onFinished: page.speakers = Util.kv(output)
    }
    Job {
        id: speakerSetJob
        onFinished: code => {
            if (code !== 0)
                page.app.notice(qsTr("Could not change the speaker setting"), error)
            speakerGetJob.start(["/usr/bin/pocknix-speaker-dsp", "status"])
        }
    }
    Job {
        id: checkJob
        onFinished: code => {
            if (code === 0)
                page.updates = JSON.parse(output).updates
            else
                page.app.notice(qsTr("Could not check for updates"), error)
        }
    }

    LoadState {
        loading: !page.app.baseLoaded
        error: page.app.baseError
        onRetry: {
            page.app.baseLoaded = false
            page.app.baseError = ""
            page.refresh()
        }
    }
    ActionRow {
        visible: page.app.baseLoaded && page.app.baseError === ""
        title: page.app.base.version ? qsTr("Pocknix %1").arg(page.app.base.version) : qsTr("Pocknix")
        description: page.app.base.mode === "locked" ? qsTr("Tested package base %1").arg(page.app.base.snapshot)
            : page.app.base.mode === "rolling" ? qsTr("Rolling: live Arch Linux ARM packages, unsupported")
            : ""
        StatusBadge {
            text: page.app.base.mode === "rolling" ? qsTr("Rolling") : qsTr("Locked")
            tone: page.app.base.mode === "rolling" ? "warning" : "positive"
            visible: !!page.app.base.mode
        }
    }
    ActionRow {
        visible: page.app.baseError === "" && !!page.app.base.blocked
        title: qsTr("Base update blocked")
        description: qsTr("Remove %1, then return to locked mode.").arg(page.app.base.blocked || "")
        StatusBadge { text: qsTr("Blocked"); tone: "negative" }
    }

    QQC2.Label {
        Layout.topMargin: Theme.spacing
        text: qsTr("Updates")
        font.bold: true
        font.pointSize: Theme.titleFontSize
    }
    ActionRow {
        title: page.updates === null ? qsTr("Not checked yet")
            : page.updates.length === 0 ? qsTr("Everything is up to date")
            : qsTr("%n update(s) available", "", page.updates.length)
        description: page.updates && page.updates.length > 0
            ? page.updates.slice(0, 6).map(u => u[0]).join(", ") + (page.updates.length > 6 ? " …" : "")
            : qsTr("A snapshot is taken before every update, so you can roll it back.")
        busy: checkJob.running

        Button {
            text: qsTr("Check")
            enabled: !page.busy
            onClicked: checkJob.start(["/usr/bin/pocknix-update", "--check"], { root: true })
        }
        Button {
            text: qsTr("Update now")
            enabled: !page.busy
            kind: page.updates && page.updates.length > 0 ? Button.Primary : Button.Secondary
            onClicked: page.update()
        }
    }

    QQC2.Label {
        Layout.topMargin: Theme.spacing
        text: qsTr("Roll back an update")
        font.bold: true
        font.pointSize: Theme.titleFontSize
    }
    QQC2.Label {
        Layout.fillWidth: true
        text: page.snapshots.length > 0
            ? qsTr("Each one is the system as it was before that update. Newest first.")
            : qsTr("No snapshots yet: one is taken before every update.")
        color: Theme.textMuted
        wrapMode: Text.WordWrap
    }
    Repeater {
        model: page.showAll ? page.snapshots : page.snapshots.slice(0, 5)
        ActionRow {
            required property var modelData
            title: modelData.when.toLocaleString(Qt.locale(), "d MMM yyyy, HH:mm")
            description: modelData.targets + (modelData.kernel ? " · " + qsTr("includes the kernel") : "")
            Button {
                text: qsTr("Roll back")
                enabled: !page.busy
                onClicked: page.rollback(modelData, "")
            }
        }
    }
    Button {
        visible: page.snapshots.length > 5
        text: page.showAll ? qsTr("Show fewer") : qsTr("Show all %1").arg(page.snapshots.length)
        onClicked: page.showAll = !page.showAll
    }

    QQC2.Label {
        visible: page.internal.length > 0
        Layout.topMargin: Theme.spacing
        text: qsTr("Internal install")
        font.bold: true
        font.pointSize: Theme.titleFontSize
    }
    Repeater {
        model: page.internal.slice(0, 5)
        ActionRow {
            required property var modelData
            title: modelData.when.toLocaleString(Qt.locale(), "d MMM yyyy, HH:mm")
            description: modelData.targets + (modelData.kernel ? " · " + qsTr("includes the kernel") : "")
            Button {
                text: qsTr("Roll back")
                enabled: !page.busy
                onClicked: page.rollback(modelData, "--internal")
            }
        }
    }

    QQC2.Label {
        Layout.topMargin: Theme.spacing
        text: qsTr("Charging")
        font.bold: true
        font.pointSize: Theme.titleFontSize
    }
    ActionRow {
        title: qsTr("Fan while charging")
        description: qsTr("The slowest the fan runs while plugged in, asleep too and once full. Off leaves it to the temperature alone.")
            + (page.chargingFan >= 0 && !page.fanSteps.some(s => s[0] === page.chargingFan)
               ? " " + qsTr("Now set to %1 of 255 from a terminal.").arg(page.chargingFan) : "")
        busy: fanGetJob.running || fanSetJob.running

        Repeater {
            model: page.fanSteps
            Button {
                required property var modelData
                text: modelData[1]
                enabled: page.chargingFan >= 0 && !fanSetJob.running
                kind: modelData[0] === page.chargingFan ? Button.Primary : Button.Secondary
                onClicked: fanSetJob.start(["/usr/bin/pocknix-fan-mode", "charging", String(modelData[0])], { root: true })
            }
        }
    }

    QQC2.Label {
        visible: speakerRow.visible
        Layout.topMargin: Theme.spacing
        text: qsTr("Sound")
        font.bold: true
        font.pointSize: Theme.titleFontSize
    }
    SwitchRow {
        id: speakerRow
        visible: page.speakers.available === "yes"
        title: qsTr("Speaker tuning")
        description: qsTr("Widens the stereo image of the built-in speakers and, on boards that have one, applies a tuned EQ. Headphones, Bluetooth and external displays are not affected by this setting. Turn it off if you run your own speaker EQ, e.g. JamesDSP.")
        checked: page.speakers.state === "on"
        toggleEnabled: !speakerSetJob.running && !speakerGetJob.running
        onToggled: speakerSetJob.start(["/usr/bin/pocknix-speaker-dsp", checked ? "off" : "on"], { root: true })
    }
}
