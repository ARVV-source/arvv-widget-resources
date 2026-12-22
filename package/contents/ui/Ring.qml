// SPDX-FileCopyrightText: 2026 ARVV-source
// SPDX-License-Identifier: GPL-3.0-or-later
// Percentage ring with a name and temperature.
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC

ColumnLayout {
    id: ring
    required property string name
    property var value
    property var degrees

    readonly property bool hasValue: value !== undefined && value !== null && !isNaN(value)
    readonly property bool hasDegrees: degrees !== undefined && degrees !== null && degrees > 0
    readonly property int thickness: 5
    readonly property color tone: (hasValue && value >= 95) || (hasDegrees && degrees >= 92) ? Kirigami.Theme.negativeTextColor
        : (hasValue && value >= 80) || (hasDegrees && degrees >= 80) ? Kirigami.Theme.neutralTextColor : Kirigami.Theme.highlightColor

    // What is drawn; moves smoothly toward the real value
    property real fill: hasValue ? Math.max(0, Math.min(100, value)) : 0
    Behavior on fill { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic } }

    spacing: Kirigami.Units.smallSpacing

    Item {
        id: box
        Layout.fillWidth: true
        Layout.fillHeight: true
        readonly property real side: Math.min(width, height)
        readonly property real radius: Math.max(1, (side - ring.thickness) / 2)

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: ring.thickness
                strokeColor: Qt.alpha(Kirigami.Theme.textColor, 0.12)
                fillColor: "transparent"
                PathAngleArc { centerX: box.width / 2; centerY: box.height / 2; radiusX: box.radius; radiusY: box.radius; startAngle: 0; sweepAngle: 360 }
            }
            ShapePath {
                strokeWidth: ring.thickness
                strokeColor: ring.tone
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathAngleArc { centerX: box.width / 2; centerY: box.height / 2; radiusX: box.radius; radiusY: box.radius; startAngle: -90; sweepAngle: Math.max(0.1, ring.fill * 3.6) }
            }
        }
        PC.Label {
            anchors.centerIn: parent
            text: ring.hasValue ? Math.round(ring.value) + "%" : "–"
            font.weight: Font.DemiBold
            font.features: { "tnum": 1 }
        }
    }
    PC.Label {
        Layout.alignment: Qt.AlignHCenter
        text: ring.name + (ring.hasDegrees ? "  " + Math.round(ring.degrees) + "°" : "")
        font: Kirigami.Theme.smallFont
        opacity: 0.75
    }
}
