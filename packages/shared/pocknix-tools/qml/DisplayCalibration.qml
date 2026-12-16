import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import Pocknix.Ui

// The Calibration tab's display section: hidden on panels without frame_len_<rate>.
ColumnLayout {
    id: section
    property var app
    readonly property string cli: "/usr/bin/pocknix-panel-calibration"
    // pocknix-panel-calibration status --json
    property var status: ({})
    // idle | working | review
    property string phase: "idle"
    property int rate: 0
    property var before: null
    property var hz: null
    property var value: null
    property var start: null
    property var perUnit: null
    property string outcome: ""
    readonly property bool busy: sessionJob.running || resetJob.running || discardJob.running

    visible: status.supported === true
    Layout.fillWidth: true
    Layout.topMargin: Theme.spacing
    spacing: Theme.spacing

    function refresh() {
        statusJob.start([cli, "status", "--json"])
    }
    function begin(r, args) {
        rate = r
        before = null
        hz = null
        value = null
        start = null
        perUnit = null
        outcome = ""
        phase = "working"
        sessionJob.start([cli].concat(args), { root: true, input: true })
    }
    function calibrate(r) {
        begin(r, ["calibrate", String(r)])
    }
    function step(r, direction) {
        if (sessionJob.running) {
            phase = "working"
            sessionJob.send(direction)
        } else {
            begin(r, ["step", String(r), direction])
        }
    }
    // Closing stdin is the discard: the CLI puts back the value the session started with.
    function stop() {
        sessionJob.closeInput()
    }
    function reset(r) {
        app.ask({
            title: qsTr("Reset display calibration?"),
            text: qsTr("Your saved %1 Hz calibration is deleted and the display goes back to its default.").arg(r),
            confirmText: qsTr("Reset"),
            danger: true,
            yes: () => resetJob.start([cli, "reset", String(r)], { root: true })
        })
    }
    function hzText(v) {
        return v === null || v === undefined ? "…" : qsTr("%1 Hz").arg(Number(v).toFixed(3))
    }

    Job {
        id: statusJob
        onFinished: code => {
            if (code !== 0)
                return
            try {
                section.status = JSON.parse(output)
            } catch (e) {
                section.status = ({})
                return
            }
            if (section.status.stale)
                discardJob.start([section.cli, "discard"], { root: true })
        }
    }
    Job {
        id: discardJob
        // no refresh on failure: a stale status would start this job again straight away
        onFinished: code => {
            if (code !== 0) {
                section.app.notice(qsTr("Could not put the display back"), error)
                return
            }
            section.app.toast(qsTr("Display back to normal"),
                              qsTr("A calibration that stopped early had left an unsaved setting in use."))
            section.refresh()
        }
    }
    Job {
        id: sessionJob
        onEvent: data => {
            if (data.phase === "measuring") {
                section.before = data.hz
                section.start = data.value
            } else if (data.phase === "result") {
                section.before = data.before
                section.hz = data.hz
                section.value = data.value
                section.start = data.start
                section.perUnit = data.hz_per_unit
                section.phase = "review"
            } else if (data.phase === "stepped") {
                if (section.before === null)
                    section.before = data.hz
                section.hz = data.hz
                section.value = data.value
                section.start = data.start
                section.phase = "review"
                if (data.limit)
                    section.app.toast(qsTr("That is as far as it goes"),
                                      qsTr("The display can't go any further in this direction."))
            } else if (data.phase) {
                section.outcome = data.phase
            }
        }
        onFinished: code => {
            section.phase = "idle"
            if (code === 0 && section.outcome === "saved")
                section.app.toast(qsTr("Display calibration saved"),
                                  qsTr("It stays in use after a restart."))
            else if (code === 3)
                section.app.notice(qsTr("Display calibration is already running"),
                                   qsTr("Finish it first, or restart the device."))
            else if (code !== 0)
                section.app.notice(qsTr("Display calibration stopped"),
                                   error + "\n\n" + qsTr("The display is back to how it was."))
            section.refresh()
        }
    }
    // Without this the CLI takes Tools for frozen and puts the old value back.
    Timer {
        interval: 1000
        repeat: true
        running: sessionJob.running
        onTriggered: sessionJob.send("ping")
    }
    Job {
        id: resetJob
        onFinished: code => {
            if (code === 0)
                section.app.toast(qsTr("Display back to its default"), qsTr("The saved calibration is gone."))
            else
                section.app.notice(qsTr("Could not reset display calibration"), error)
            section.refresh()
        }
    }

    QQC2.Label {
        text: qsTr("Display")
        font.bold: true
        font.pointSize: Theme.titleFontSize
    }

    Repeater {
        model: section.phase === "idle" ? (section.status.rates || []) : []
        delegate: ActionRow {
            required property var modelData
            title: qsTr("%1 Hz").arg(modelData.rate)
            description: (modelData.saved !== null && modelData.live === modelData.saved
                ? qsTr("Using your saved calibration (setting %1).").arg(modelData.saved)
                : qsTr("Using the default (setting %1).").arg(modelData.live))
                + " " + qsTr("Calibrate fine-tunes your display for %1 Hz. Nothing is kept until you save.").arg(modelData.rate)
            Button {
                text: qsTr("Calibrate")
                kind: Button.Primary
                enabled: !section.busy && !section.status.running
                onClicked: section.calibrate(modelData.rate)
            }
            Button {
                text: qsTr("Faster")
                enabled: !section.busy && !section.status.running
                onClicked: section.step(modelData.rate, "faster")
            }
            Button {
                text: qsTr("Slower")
                enabled: !section.busy && !section.status.running
                onClicked: section.step(modelData.rate, "slower")
            }
            Button {
                text: qsTr("Reset")
                kind: Button.Danger
                enabled: modelData.saved !== null && !section.busy && !section.status.running
                onClicked: section.reset(modelData.rate)
            }
        }
    }

    ColumnLayout {
        visible: section.phase !== "idle"
        Layout.fillWidth: true
        spacing: Theme.smallSpacing

        QQC2.Label {
            Layout.fillWidth: true
            text: section.phase === "working" ? qsTr("Measuring the display at %1 Hz… keep the screen on.").arg(section.rate)
                : qsTr("In use now, but not saved yet. Save keeps it after a restart. Discard, or leaving this page, puts back what you had.")
            color: Theme.textMuted
            wrapMode: Text.WordWrap
        }
        QQC2.Label {
            Layout.fillWidth: true
            text: qsTr("Before: %1 · Now: %2").arg(section.hzText(section.before)).arg(section.hzText(section.hz))
            font.pointSize: Theme.titleFontSize
            wrapMode: Text.WordWrap
        }
        QQC2.Label {
            Layout.fillWidth: true
            visible: section.value !== null
            text: qsTr("Setting %1 (was %2)").arg(section.value).arg(section.start)
                + (section.perUnit ? " · " + qsTr("each step is about %1 Hz").arg(Number(section.perUnit).toFixed(3)) : "")
            color: Theme.textMuted
            wrapMode: Text.WordWrap
        }
        QQC2.Label {
            Layout.fillWidth: true
            visible: section.phase === "review"
            text: qsTr("If the picture looks washed out or gray, press Slower until it clears.")
            color: Theme.textMuted
            wrapMode: Text.WordWrap
        }
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: Theme.smallSpacing
            spacing: Theme.spacing
            Button {
                text: qsTr("Save")
                kind: Button.Primary
                enabled: section.phase === "review"
                onClicked: {
                    section.phase = "working"
                    sessionJob.send("save")
                }
            }
            Button {
                text: qsTr("Faster")
                enabled: section.phase === "review"
                onClicked: section.step(section.rate, "faster")
            }
            Button {
                text: qsTr("Slower")
                enabled: section.phase === "review"
                onClicked: section.step(section.rate, "slower")
            }
            Button {
                text: section.phase === "working" ? qsTr("Cancel") : qsTr("Discard")
                onClicked: section.stop()
            }
        }
    }
}
