// The virtual desktops as a row of small pictures of the main monitor. A click
// switches, the plus adds one, the context menu renames or removes one.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Shapes
import org.kde.kirigami as Kirigami
import org.kde.ksvg as KSvg
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.workspace.dbus as DBus
import org.kde.taskmanager as TaskManager

Item {
    id: strip

    property int size: 64                   // height of a picture
    property real maxWidth: 800
    property bool finger: false             // a touch is no hover
    property real strength: 0.9
    property real fill: 0.5                 // the grey of the pictures and their windows
    property string countShape: "circle"    // or "triangle"
    property rect here                      // the monitor this is on
    property string mainOutput: ""
    readonly property bool german: Qt.locale().name.startsWith("de")
    property string renaming: ""

    // The pictures show the windows of the main monitor.
    readonly property rect main: {
        const others = Qt.application.screens.filter(s => s.virtualX !== here.x || s.virtualY !== here.y);
        const s = others.find(s => s.name === mainOutput) || others.sort((a, b) => b.width * b.height - a.width * a.height)[0];
        return s ? Qt.rect(s.virtualX, s.virtualY, s.width, s.height) : here;
    }
    readonly property real factor: size / Math.max(1, main.height)

    width: Math.min(maxWidth, row.width + 16)
    height: size + label.height + 24

    FontMetrics { id: label; font: Kirigami.Theme.smallFont }
    TaskManager.VirtualDesktopInfo { id: info }

    // ---- windows ----------------------------------------------------------
    property var windows: []
    function collect() {
        const role = TaskManager.AbstractTasksModel, found = [];
        for (let i = 0; i < tasks.count; i++) {
            const at = tasks.index(i, 0);
            if (!tasks.data(at, role.IsWindow)) continue;
            const g = tasks.data(at, role.Geometry), s = tasks.data(at, role.ScreenGeometry);
            found.push({
                x: g.x - main.x, y: g.y - main.y, width: g.width, height: g.height,
                icon: tasks.data(at, Qt.DecorationRole),
                active: tasks.data(at, role.IsActive) === true,
                minimized: tasks.data(at, role.IsMinimized) === true,
                shelf: s.x === here.x && s.y === here.y,
                order: tasks.data(at, role.StackingOrder) || 0,
                everywhere: tasks.data(at, role.IsOnAllVirtualDesktops) === true,
                desktops: Array.from(tasks.data(at, role.VirtualDesktops) || []).map(String)
            });
        }
        windows = found.sort((a, b) => a.order - b.order);
    }
    onMainChanged: soon.restart()
    TaskManager.TasksModel {
        id: tasks
        groupMode: TaskManager.TasksModel.GroupDisabled
        onCountChanged: soon.restart()
        onDataChanged: soon.restart()
    }
    Timer { id: soon; interval: 120; onTriggered: strip.collect() }

    // ---- actions ------------------------------------------------------------
    function call(iface, member, args) {
        DBus.SessionBus.asyncCall({ service: "org.kde.KWin", path: "/VirtualDesktopManager", iface: iface, member: member, arguments: args });
    }
    function manage(member, args) { call("org.kde.KWin.VirtualDesktopManager", member, args); }
    function show(id) {
        call("org.freedesktop.DBus.Properties", "Set", [new DBus.string("org.kde.KWin.VirtualDesktopManager"),
            new DBus.string("current"), new DBus.variant(String(id))]);
    }
    function step(by) {
        const at = info.desktopIds.map(String).indexOf(String(info.currentDesktop)) + by;
        if (at >= 0 && at < info.desktopIds.length) show(String(info.desktopIds[at]));
    }

    KSvg.FrameSvgItem {
        anchors.fill: parent
        imagePath: "widgets/panel-background"
        opacity: strip.strength
    }

    Flickable {
        id: flick
        anchors { fill: parent; margins: 8 }
        contentWidth: row.width
        contentHeight: height
        flickableDirection: Flickable.HorizontalFlick
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentWidth > width + 1
        clip: true

        WheelHandler {
            property real turned: 0
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                turned += event.angleDelta.y || event.angleDelta.x;
                if (Math.abs(turned) < 120) return;
                strip.step(turned > 0 ? -1 : 1);
                turned = 0;
            }
        }

        Row {
            id: row
            height: flick.height
            spacing: 6

            Repeater {
                model: info.desktopIds
                delegate: Item {
                    id: desktop
                    required property int index
                    required property var modelData
                    readonly property string key: String(modelData)
                    readonly property string name: info.desktopNames[index] || String(index + 1)
                    readonly property bool current: key === String(info.currentDesktop)
                    readonly property var own: strip.windows.filter(w => w.everywhere || w.desktops.includes(key))
                    readonly property int parked: own.filter(w => w.shelf && w.minimized).length
                    width: picture.width + 8
                    height: row.height

                    Rectangle {
                        id: picture
                        x: 4; y: 2
                        width: Math.round(strip.main.width * strip.factor)
                        height: strip.size
                        radius: 4
                        clip: true
                        color: Qt.alpha(Kirigami.Theme.textColor, (over.hovered && !strip.finger ? 0.14 : 0.07) * strip.fill)
                        Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }

                        Repeater {
                            model: desktop.own.filter(w => !w.shelf && !w.minimized)
                            delegate: Rectangle {
                                required property var modelData
                                x: Math.round(modelData.x * strip.factor)
                                y: Math.round(modelData.y * strip.factor)
                                width: Math.round(modelData.width * strip.factor)
                                height: Math.round(modelData.height * strip.factor)
                                radius: 3
                                color: Qt.alpha(Kirigami.ColorUtils.tintWithAlpha(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, modelData.active ? 0.3 : 0.16), strip.fill)
                                border { width: 1; color: Qt.alpha(Kirigami.Theme.textColor, 0.35) }
                                Kirigami.Icon {
                                    anchors.centerIn: parent
                                    width: Math.min(parent.width - 4, parent.height - 4, Kirigami.Units.iconSizes.medium)
                                    height: width
                                    source: parent.modelData.icon
                                }
                            }
                        }
                    }
                    Rectangle {     // around the picture, over its windows
                        anchors { fill: picture; margins: -2 }
                        radius: picture.radius + 2
                        color: "transparent"
                        border { width: 2; color: Kirigami.Theme.highlightColor }
                        opacity: desktop.current ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
                    }
                    Rectangle {     // windows on the shelf of that desktop
                        visible: desktop.parked > 0 && strip.countShape !== "triangle"
                        anchors { right: picture.right; top: picture.top; margins: 3 }
                        width: Math.max(height, number.implicitWidth + 8)
                        height: number.implicitHeight + 2
                        radius: height / 2
                        color: Kirigami.Theme.highlightColor
                        QQC2.Label { id: number; anchors.centerIn: parent; text: desktop.parked; font: Kirigami.Theme.smallFont; color: Kirigami.Theme.highlightedTextColor }
                    }
                    Item {      // the same as a triangle in the corner
                        id: corner
                        visible: desktop.parked > 0 && strip.countShape === "triangle"
                        width: Math.round(Math.max(22, picture.height * 0.45))
                        height: width
                        anchors { right: picture.right; top: picture.top }
                        Shape {
                            anchors.fill: parent
                            preferredRendererType: Shape.CurveRenderer
                            ShapePath {
                                strokeWidth: -1
                                fillColor: Kirigami.Theme.highlightColor
                                startX: 0; startY: 0
                                PathLine { x: corner.width - picture.radius; y: 0 }
                                PathQuad { x: corner.width; y: picture.radius; controlX: corner.width; controlY: 0 }
                                PathLine { x: corner.width; y: corner.width }
                                PathLine { x: 0; y: 0 }
                            }
                        }
                        QQC2.Label {
                            x: parent.width * 0.71 - width / 2
                            y: parent.height * 0.29 - height / 2
                            text: desktop.parked
                            font { family: Kirigami.Theme.smallFont.family; pointSize: Kirigami.Theme.smallFont.pointSize; bold: true }
                            color: Kirigami.Theme.highlightedTextColor
                        }
                    }
                    QQC2.Label {
                        anchors { left: picture.left; right: picture.right; bottom: parent.bottom }
                        text: desktop.name
                        textFormat: Text.PlainText
                        font: Kirigami.Theme.smallFont
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        opacity: desktop.current ? 1 : 0.7
                    }

                    HoverHandler { id: over; acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad; cursorShape: Qt.PointingHandCursor }
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: event => {
                            if (event.button === Qt.LeftButton) { strip.show(desktop.key); return; }
                            menu.desktop = desktop.key;
                            menu.visualParent = desktop;
                            menu.open(event.x, event.y);
                        }
                        onPressAndHold: event => {
                            if (event.source === Qt.MouseEventNotSynthesized) return;
                            menu.desktop = desktop.key;
                            menu.visualParent = desktop;
                            menu.open(event.x, event.y);
                        }
                    }
                    Loader {
                        active: strip.renaming === desktop.key
                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                        sourceComponent: QQC2.TextField {
                            text: desktop.name
                            onAccepted: {
                                if (text.trim()) strip.manage("setDesktopName", [new DBus.string(desktop.key), new DBus.string(text.trim())]);
                                strip.renaming = "";
                            }
                            onActiveFocusChanged: if (!activeFocus) strip.renaming = ""
                            Keys.onEscapePressed: strip.renaming = ""
                            Component.onCompleted: { forceActiveFocus(); selectAll(); }
                        }
                    }
                }
            }

            QQC2.ToolButton {
                y: 2 + (strip.size - height) / 2
                icon.name: "list-add"
                display: QQC2.AbstractButton.IconOnly
                text: strip.german ? "Neue Arbeitsfläche" : "New desktop"
                onClicked: strip.manage("createDesktop", [new DBus.uint32(info.numberOfDesktops),
                    new DBus.string((strip.german ? "Arbeitsfläche " : "Desktop ") + (info.numberOfDesktops + 1))])
            }
        }
    }

    PlasmaExtras.Menu {
        id: menu
        property string desktop: ""
        PlasmaExtras.MenuItem {
            text: strip.german ? "Umbenennen" : "Rename"
            icon: "edit-rename"
            onClicked: strip.renaming = menu.desktop
        }
        PlasmaExtras.MenuItem {
            text: strip.german ? "Entfernen" : "Remove"
            icon: "list-remove"
            enabled: info.numberOfDesktops > 1
            onClicked: strip.manage("removeDesktop", [new DBus.string(menu.desktop)])
        }
    }
}
