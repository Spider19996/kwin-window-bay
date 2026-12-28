// Settings of the panel button.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami
import org.kde.kquickcontrols as KQuickControls

KCM.SimpleKCM {
    id: page
    property string cfg_look
    property string cfg_corner
    property string cfg_color
    property alias cfg_showCount: showCount.checked
    property alias cfg_showZero: showZero.checked
    property alias cfg_size: size.value

    function tr(en, de) { return Qt.locale().name.startsWith("de") ? de : en; }

    component Choice: QQC2.ComboBox {
        property string chosen
        signal picked(string name)
        textRole: "text"
        valueRole: "value"
        Layout.preferredWidth: Kirigami.Units.gridUnit * 16
        onActivated: picked(currentValue)
        Component.onCompleted: currentIndex = Math.max(0, indexOfValue(chosen))
        onChosenChanged: currentIndex = Math.max(0, indexOfValue(chosen))
    }

    Kirigami.FormLayout {
        Choice {
            Kirigami.FormData.label: page.tr("Show as:", "Anzeigen als:")
            model: [{ text: page.tr("Button", "Knopf"), value: "button" },
                    { text: page.tr("Only the number, in a circle", "Nur die Anzahl, im Kreis"), value: "circle" },
                    { text: page.tr("Only the number, in a triangle", "Nur die Anzahl, im Dreieck"), value: "triangle" }]
            chosen: page.cfg_look
            onPicked: value => page.cfg_look = value
        }
        QQC2.CheckBox {
            id: showCount
            visible: page.cfg_look === "button"
            text: page.tr("Show the number of windows on the shelf", "Anzahl der Fenster im Regal zeigen")
        }
        QQC2.CheckBox {
            id: showZero
            visible: page.cfg_look !== "button"
            text: page.tr("Also show it if the shelf is empty", "Auch zeigen, wenn das Regal leer ist")
        }
        Choice {
            visible: page.cfg_look === "triangle"
            Kirigami.FormData.label: page.tr("Corner:", "Ecke:")
            model: [{ text: page.tr("Top left", "Oben links"), value: "topLeft" }, { text: page.tr("Top right", "Oben rechts"), value: "topRight" },
                    { text: page.tr("Bottom left", "Unten links"), value: "bottomLeft" }, { text: page.tr("Bottom right", "Unten rechts"), value: "bottomRight" }]
            chosen: page.cfg_corner
            onPicked: value => page.cfg_corner = value
        }
        QQC2.SpinBox {
            id: size
            visible: page.cfg_look !== "button"
            from: 30; to: 100; stepSize: 5
            Kirigami.FormData.label: page.tr("Size:", "Größe:")
            textFromValue: v => v + " %"
            valueFromText: t => parseInt(t) || 70
        }
        QQC2.CheckBox {
            Kirigami.FormData.label: page.tr("Colour:", "Farbe:")
            text: page.tr("Use the accent colour", "Akzentfarbe verwenden")
            checked: page.cfg_color === ""
            onToggled: page.cfg_color = checked ? "" : String(Kirigami.Theme.highlightColor)
        }
        KQuickControls.ColorButton {
            visible: page.cfg_color !== ""
            color: page.cfg_color
            onAccepted: picked => page.cfg_color = String(picked)
        }
        QQC2.Label {
            text: page.tr("A click switches between window and shelf in any case.", "Ein Klick wechselt in jedem Fall zwischen Fenster und Regal.")
            font: Kirigami.Theme.smallFont
            opacity: 0.7
        }
    }
}
