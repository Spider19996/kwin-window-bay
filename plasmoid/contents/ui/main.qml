// Panel button for the Window Bay KWin script. It triggers the script's
// global shortcut and reads the parked windows from the task manager model.
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as P5
import org.kde.taskmanager as TaskManager
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    property int parked: 0
    property bool windowOpen: false

    preferredRepresentation: fullRepresentation
    // The triangle belongs into the corner, without the margins of the panel.
    Plasmoid.constraintHints: Plasmoid.configuration.look === "triangle" ? Plasmoid.CanFillArea : Plasmoid.NoHint
    toolTipMainText: windowOpen ? tr("Show shelf", "Regal zeigen") : tr("Show window", "Fenster zeigen")
    toolTipSubText: tr("Parked windows: ", "Geparkte Fenster: ") + parked

    // The panel may be on any monitor, so ask which one the KWin script uses.
    readonly property string ask: "kreadconfig6 --file kwinrc --group Script-windowbay --key ShelfOutput"
    property string shelfName: ""
    readonly property rect shelf: {
        const s = Qt.application.screens.find(s => s.name === shelfName);
        if (s) return Qt.rect(s.virtualX, s.virtualY, s.width, s.height);
        return Plasmoid.containment ? Plasmoid.containment.screenGeometry : Qt.rect(0, 0, 0, 0);
    }

    function tr(en, de) { return Qt.locale().name.startsWith("de") ? de : en; }

    function recount() {
        let min = 0, open = false;
        for (let i = 0; i < tasks.count; i++) {
            const idx = tasks.index(i, 0);
            if (!tasks.data(idx, TaskManager.AbstractTasksModel.IsWindow)) continue;
            if (tasks.data(idx, TaskManager.AbstractTasksModel.IsMinimized)) min++; else open = true;
        }
        parked = min;
        windowOpen = open;
    }

    TaskManager.VirtualDesktopInfo { id: desktop }
    TaskManager.TasksModel {
        id: tasks
        filterByScreen: true
        filterByVirtualDesktop: true
        virtualDesktop: desktop.currentDesktop
        screenGeometry: root.shelf
        groupMode: TaskManager.TasksModel.GroupDisabled
        onCountChanged: root.recount()
        onDataChanged: root.recount()
    }

    P5.DataSource {
        id: run
        engine: "executable"
        onNewData: (source, data) => {
            disconnectSource(source);
            if (source === root.ask) root.shelfName = data.stdout.trim();
        }
        Component.onCompleted: connectSource(root.ask)
    }

    fullRepresentation: MouseArea {
        id: area
        readonly property var cfg: Plasmoid.configuration
        readonly property bool button: cfg.look === "button"
        readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
        // Without the button only as long as the panel is thick.
        readonly property int side: Math.round(vertical ? width : height)
        readonly property color fill: cfg.color !== "" ? cfg.color : Kirigami.Theme.highlightColor
        readonly property color ink: cfg.color === "" ? Kirigami.Theme.highlightedTextColor
            : Kirigami.ColorUtils.brightnessForColor(fill) === Kirigami.ColorUtils.Light ? "black" : "white"

        Layout.minimumWidth: button ? 40 : vertical ? 0 : side
        Layout.maximumWidth: button || vertical ? Infinity : side
        Layout.minimumHeight: button ? 48 : vertical ? side : 0
        Layout.preferredHeight: button ? 56 : vertical ? side : -1
        Layout.maximumHeight: button ? 64 : vertical ? side : Infinity
        hoverEnabled: true
        opacity: pressed ? 0.6 : 1
        onClicked: run.connectSource("qdbus6 org.kde.kglobalaccel /component/kwin org.kde.kglobalaccel.Component.invokeShortcut WindowBayToggle")

        Kirigami.Icon {
            id: icon
            visible: area.button
            anchors.centerIn: parent
            width: Math.min(parent.width, parent.height) * 0.7
            height: width
            source: root.windowOpen ? "view-grid" : "window"
            active: parent.containsMouse
        }
        Rectangle {
            visible: area.button && area.cfg.showCount && root.parked > 0
            anchors { right: icon.right; bottom: icon.bottom; rightMargin: -6; bottomMargin: -4 }
            width: Math.max(height, label.implicitWidth + 8)
            height: 18
            radius: 9
            color: area.fill
            Text { id: label; anchors.centerIn: parent; text: root.parked; color: area.ink; font.family: Kirigami.Theme.defaultFont.family; font.pixelSize: 12; font.bold: true }
        }

        // Panels keep some pixels free at their ends. As the first or last widget
        // the triangle reaches over them into the corner of the panel.
        QtObject {
            id: ends
            readonly property Item body: {
                let item = area;
                while (item && !(item instanceof ContainmentItem)) item = item.parent;
                return item;
            }
            readonly property Item slot: root.parent
            readonly property bool first: area.vertical ? badge.atTop : badge.atLeft
            readonly property real shift: {
                if (!body || !slot || !slot.parent) return 0;
                const start = area.vertical ? slot.y + slot.parent.y : slot.x + slot.parent.x;     // both can change
                const at = start >= 0 ? area.mapToItem(body, 0, 0) : Qt.point(0, 0);
                const gap = area.vertical ? (first ? at.y : body.height - at.y - area.height) : (first ? at.x : body.width - at.x - area.width);
                return gap <= 0 || gap > 12 ? 0 : first ? -gap : gap;
            }
            // A floating panel has round corners.
            readonly property real round: {
                const top = body && body.parent && body.parent.parent;
                return shift !== 0 && top && (body.width < top.width && body.height < top.height) ? 5 : 0;
            }
        }

        Item {
            id: badge
            readonly property bool triangle: area.cfg.look === "triangle"
            readonly property bool atLeft: area.cfg.corner.endsWith("Left")
            readonly property bool atTop: area.cfg.corner.startsWith("top")
            visible: !area.button && (root.parked > 0 || area.cfg.showZero)
            width: Math.round(area.side * area.cfg.size / 100)
            height: width
            // The triangle sits in its corner, the circle in the middle.
            x: !triangle ? (area.width - width) / 2 : (atLeft ? 0 : area.width - width) + (area.vertical ? 0 : ends.shift)
            y: !triangle ? (area.height - height) / 2 : (atTop ? 0 : area.height - height) + (area.vertical ? ends.shift : 0)
            opacity: root.parked > 0 ? (area.containsMouse ? 0.85 : 1) : 0.35

            Rectangle { visible: !badge.triangle; anchors.fill: parent; radius: width / 2; color: area.fill }
            Shape {
                visible: badge.triangle
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeWidth: -1
                    fillColor: area.fill
                    readonly property real cx: badge.atLeft ? 0 : badge.width
                    readonly property real cy: badge.atTop ? 0 : badge.height
                    startX: cx
                    startY: cy + (badge.atTop ? ends.round : -ends.round)
                    PathQuad {
                        x: badge.atLeft ? ends.round : badge.width - ends.round
                        y: badge.atTop ? 0 : badge.height
                        controlX: badge.atLeft ? 0 : badge.width
                        controlY: y
                    }
                    PathLine { x: badge.atLeft ? badge.width : 0; y: badge.atTop ? 0 : badge.height }
                    PathLine { x: badge.atLeft ? 0 : badge.width; y: badge.atTop ? badge.height : 0 }
                }
            }
            Text {
                x: badge.width * (!badge.triangle ? 0.5 : badge.atLeft ? 0.29 : 0.71) - width / 2
                y: badge.height * (!badge.triangle ? 0.5 : badge.atTop ? 0.29 : 0.71) - height / 2
                text: root.parked
                color: area.ink
                font { family: Kirigami.Theme.defaultFont.family; bold: true; pixelSize: Math.max(8, badge.width * (badge.triangle ? 0.4 : root.parked > 9 ? 0.5 : 0.6)) }
            }
        }
    }
}
