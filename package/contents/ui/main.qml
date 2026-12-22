// SPDX-FileCopyrightText: 2026 ARVV-source
// SPDX-License-Identifier: GPL-3.0-or-later
// Computer resources. Pauses when a maximized or full screen window covers the desktop.
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import org.kde.kirigami as Kirigami
import org.kde.ksysguard.process as Processes
import org.kde.ksysguard.sensors as Sensors
import org.kde.kwindowsystem
import org.kde.plasma.components as PC
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5
import org.kde.plasma.plasmoid
import org.kde.plasma.private.battery as Battery
import org.kde.taskmanager as TaskManager

PlasmoidItem {
    id: root

    readonly property int readInterval: 2000  // ms between readings
    readonly property int points: 30       // readings in the graph: 30 x 2 s = 1 minute
    readonly property bool live: ready && (KWindowSystem.showingDesktop || covering.covers === 0)

    // At startup the windows are not known yet: wait before reading
    property bool ready: false
    Timer { interval: 3000; running: true; onTriggered: root.ready = true }

    property var history: []
    property string heaviest: ""
    property real heaviestMem: 0

    Plasmoid.backgroundHints: PlasmaCore.Types.StandardBackground
    preferredRepresentation: fullRepresentation

    TaskManager.VirtualDesktopInfo { id: desktops }
    TaskManager.TasksModel { // visible windows on this desktop
        id: visibleWindows
        groupMode: TaskManager.TasksModel.GroupDisabled
        filterMinimized: true
        filterByVirtualDesktop: true
        virtualDesktop: desktops.currentDesktop
    }
    Instantiator { // the ones that cover the screen: maximized or full screen (videos, games)
        id: covering
        model: visibleWindows
        delegate: QtObject {
            required property var model
            readonly property bool covers: model.IsMaximized === true || model.IsFullScreen === true
        }
        readonly property int covers: {
            let n = 0;
            for (let i = 0; i < count; i++) { const w = objectAt(i); if (w && w.covers) n++; }
            return n;
        }
    }

    component Reading: Sensors.Sensor { enabled: root.live && sensorId !== ""; updateRateLimit: root.readInterval }

    Reading { id: cpu; sensorId: "cpu/all/usage" }
    Reading { id: cpuT; sensorId: "cpu/all/averageTemperature" }
    Reading { id: ram; sensorId: "memory/physical/usedPercent" }
    Reading { id: disk; sensorId: "disk/all/usedPercent"; updateRateLimit: 30000 } // changes slowly
    Reading { id: down; sensorId: "network/all/download" }
    Reading { id: up; sensorId: "network/all/upload" }

    // NVIDIA only when plugged in: reading it all the time keeps it from powering off and drains the battery
    Battery.BatteryControlModel { id: battery }
    Sensors.Sensor { id: gpu0; sensorId: "gpu/gpu0/name" }
    Sensors.Sensor { id: gpu1; sensorId: "gpu/gpu1/name" }
    readonly property string gpu: {
        const names = [String(gpu0.value || ""), String(gpu1.value || "")];
        if (!names[0]) return ""; // not known yet which is which
        const nv = names.findIndex(n => /nvidia|geforce|rtx|gtx/i.test(n));
        const other = names.findIndex((n, i) => n && i !== nv);
        if (nv >= 0 && (battery.pluggedIn || other < 0)) return "gpu/gpu" + nv;
        return "gpu/gpu" + Math.max(0, other);
    }
    Reading { id: gpuU; sensorId: root.gpu ? root.gpu + "/usage" : "" }
    Reading { id: gpuT; sensorId: root.gpu ? root.gpu + "/temperature" : "" }

    Timer {
        interval: root.readInterval; repeat: true; running: root.live
        onTriggered: root.history = root.history.concat(Number(cpu.value) || 0).slice(-root.points)
    }

    // The app using the most RAM. Checking all apps costs more, so it only looks briefly every 15 s
    Processes.ApplicationDataModel {
        id: apps
        enabledAttributes: ["appName", "memory"]
        enabled: false
    }
    Timer { interval: 15000; repeat: true; running: root.live; triggeredOnStart: true; onTriggered: { apps.enabled = true; readApps.start(); } }
    Timer {
        id: readApps
        interval: 3000
        onTriggered: {
            let name = "", mem = 0;
            for (let r = 0; r < apps.rowCount(); r++) {
                const m = Number(apps.data(apps.index(r, 1), Processes.ProcessDataModel.Value)) || 0;
                if (m > mem) { mem = m; name = String(apps.data(apps.index(r, 0), Processes.ProcessDataModel.Value) || ""); }
            }
            root.heaviest = name;
            root.heaviestMem = mem * 1024; // comes in KB
            apps.enabled = false;
        }
    }

    function formatBytes(b) { // bytes to short text
        const u = ["B", "KB", "MB", "GB"];
        let i = 0;
        b = Number(b) || 0;
        while (b >= 1000 && i < 3) { b /= 1024; i++; }
        return (i < 2 || b >= 100 ? Math.round(b) : b.toFixed(1)) + " " + u[i];
    }

    P5.DataSource {
        id: runner
        engine: "executable"
        onNewData: source => disconnectSource(source)
    }

    fullRepresentation: MouseArea {
        Layout.minimumWidth: Kirigami.Units.gridUnit * 16
        Layout.minimumHeight: Kirigami.Units.gridUnit * 10
        Layout.preferredWidth: Kirigami.Units.gridUnit * 22
        Layout.preferredHeight: Kirigami.Units.gridUnit * 13
        Accessible.role: Accessible.Button
        Accessible.name: i18n("Open System Monitor")
        onClicked: runner.connectSource("plasma-systemmonitor")

        ColumnLayout {
            anchors.fill: parent
            spacing: Kirigami.Units.largeSpacing

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredHeight: 3
                spacing: Kirigami.Units.largeSpacing
                uniformCellSizes: true
                Ring { name: i18n("CPU"); value: cpu.value; degrees: cpuT.value }
                Ring { name: i18n("RAM"); value: ram.value }
                Ring { name: i18n("GPU"); value: gpuU.value; degrees: gpuT.value }
                Ring { name: i18n("Disk"); value: disk.value }
            }

            Item {
                id: graph
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredHeight: 1.4
                // Graph top: 25% or the peak of the minute, so low usage still shows
                readonly property real maxValue: Math.max(25, ...root.history)
                // Readings to points; the newest is on the right
                readonly property var line: root.history.map((v, i) => Qt.point(
                    width * (root.points - root.history.length + i) / (root.points - 1), height - 2 - (height - 4) * v / maxValue))

                Shape {
                    anchors.fill: parent
                    visible: graph.line.length > 1
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeColor: "transparent"
                        fillColor: Qt.alpha(Kirigami.Theme.highlightColor, 0.18)
                        PathPolyline {
                            path: graph.line.length > 1 ? [Qt.point(graph.line[0].x, graph.height)].concat(graph.line, [Qt.point(graph.width, graph.height)]) : []
                        }
                    }
                    ShapePath {
                        strokeColor: Kirigami.Theme.highlightColor
                        strokeWidth: 1.5
                        fillColor: "transparent"
                        joinStyle: ShapePath.RoundJoin
                        PathPolyline { path: graph.line }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.largeSpacing
                component Small: PC.Label { font: Kirigami.Theme.smallFont; opacity: 0.75; textFormat: Text.PlainText }
                Small {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: root.heaviest ? root.heaviest + "  " + root.formatBytes(root.heaviestMem) : ""
                }
                Small { text: "↓ " + root.formatBytes(down.value) + "/s" }
                Small { text: "↑ " + root.formatBytes(up.value) + "/s" }
            }
        }
    }
}
