// Coloured triangle in a corner of the desktop with the number of parked windows.
import QtQuick
import QtQuick.Shapes
import org.kde.kirigami as Kirigami

Item {
    id: badge

    property int count: 0
    property string corner: "topRight"  // topLeft, topRight, bottomLeft, bottomRight
    property string customColor: ""     // empty: accent colour of the desktop
    readonly property color color: customColor !== "" ? customColor : Kirigami.Theme.highlightColor
    property int size: 72

    readonly property bool atLeft: corner.endsWith("Left")
    readonly property bool atTop: corner.startsWith("top")

    width: size
    height: size
    opacity: count > 0 ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 200 } }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: -1
            fillColor: badge.color
            // The right angle sits in the corner of the screen.
            startX: badge.atLeft ? 0 : badge.size
            startY: badge.atTop ? 0 : badge.size
            PathLine { x: badge.atLeft ? badge.size : 0; y: badge.atTop ? 0 : badge.size }
            PathLine { x: badge.atLeft ? 0 : badge.size; y: badge.atTop ? badge.size : 0 }
        }
    }
    Text {
        x: (badge.atLeft ? badge.size * 0.29 : badge.size * 0.71) - width / 2
        y: (badge.atTop ? badge.size * 0.29 : badge.size * 0.71) - height / 2
        text: badge.count
        color: badge.customColor === "" ? Kirigami.Theme.highlightedTextColor
            : Kirigami.ColorUtils.brightnessForColor(badge.color) === Kirigami.ColorUtils.Light ? "black" : "white"
        font.family: Kirigami.Theme.defaultFont.family
        font.pixelSize: badge.size * 0.32
        font.bold: true
    }
}
