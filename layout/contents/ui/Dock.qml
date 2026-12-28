// One row of icons in the style of the Plasma panel. It never wraps, it scrolls.
import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.ksvg as KSvg
import org.kde.plasma.core as PlasmaCore

Item {
    id: dock

    required property var model
    required property var host
    required property var adapter
    property var shows: name => true

    readonly property alias view: flick
    readonly property int cell: host.iconSize + Kirigami.Units.gridUnit * 3
    readonly property bool scrolls: row.width > flick.width + 1
    readonly property bool empty: row.width <= 0
    property string renaming: ""
    property string anchorName: ""      // where a selection with Shift starts

    function entries() { return Array.from(row.children).filter(c => c.fileName !== undefined && c.visible); }
    // The icons under a rectangle, given in the coordinates of "target".
    function iconsIn(target, rect) {
        return entries().filter(c => {
            const at = c.mapToItem(target, 0, 0);
            return at.x < rect.x + rect.width && at.x + c.width > rect.x && at.y < rect.y + rect.height && at.y + c.height > rect.y;
        });
    }

    width: Math.min(host.maxWidth, (empty ? hint.implicitWidth + 40 : row.width) + 16)
    height: host.iconSize + labelMetrics.height + 36 + (scrolls ? scrollBar.height : 0)

    // The icon under a drop.
    function iconAt(target, event) {
        const at = row.mapFromItem(target, event.x, event.y);
        const found = row.childAt(at.x, at.y);
        return found && found.fileName !== undefined ? found : null;
    }

    FontMetrics { id: labelMetrics; font: Kirigami.Theme.defaultFont }

    KSvg.FrameSvgItem {
        anchors.fill: parent
        imagePath: "widgets/panel-background"
        opacity: dock.host.strength
    }
    QQC2.Label {
        id: hint
        anchors.centerIn: parent
        visible: dock.empty
        text: Qt.locale().name.startsWith("de") ? "Ordner und Dateien hierher ziehen" : "Drag folders and files here"
        opacity: 0.7
    }

    // What an icon looks like: hover and "is open" come from the Plasma style.
    component Entry: PlasmaCore.ToolTipArea {
        id: entry
        property string label
        property var picture
        property bool chosen: false
        readonly property bool hovered: pointer.hovered && !dock.host.finger
        width: dock.cell
        height: flick.height - (dock.scrolls ? scrollBar.height : 0)
        mainText: label
        textFormat: Text.PlainText

        HoverHandler { id: pointer; acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad; cursorShape: Qt.PointingHandCursor }
        KSvg.FrameSvgItem {
            anchors { fill: parent; margins: 1 }
            imagePath: "widgets/viewitem"
            // Keeps its look while it fades out.
            readonly property string look: entry.chosen ? (entry.hovered ? "selected+hover" : "selected") : entry.hovered ? "hover" : ""
            onLookChanged: if (look) prefix = look
            prefix: "hover"
            opacity: entry.chosen || entry.hovered ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
        }
        Column {
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
            spacing: 4
            Kirigami.Icon {
                anchors.horizontalCenter: parent.horizontalCenter
                width: dock.host.iconSize; height: width
                source: entry.picture
                active: entry.hovered
                scale: entry.hovered ? 1.12 : 1
                Behavior on scale { NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
            }
            QQC2.Label {
                width: parent.width
                leftPadding: 6; rightPadding: 6
                text: entry.label
                textFormat: Text.PlainText
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
            }
        }
    }

    Flickable {
        id: flick
        anchors { fill: parent; margins: 8 }
        contentWidth: row.width
        contentHeight: height
        flickableDirection: Flickable.HorizontalFlick
        boundsBehavior: Flickable.StopAtBounds
        acceptedButtons: Qt.NoButton    // a finger scrolls, the mouse drags icons
        interactive: dock.scrolls
        clip: true
        QQC2.ScrollBar.horizontal: QQC2.ScrollBar { id: scrollBar; policy: dock.scrolls ? QQC2.ScrollBar.AlwaysOn : QQC2.ScrollBar.AlwaysOff }

        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                const step = event.angleDelta.x || event.angleDelta.y;
                flick.contentX = Math.max(0, Math.min(Math.max(0, row.width - flick.width), flick.contentX - step));
            }
        }

        Row {
            id: row
            height: flick.height

            Repeater {
                model: dock.model
                onItemAdded: Qt.callLater(dock.recount)
                onItemRemoved: Qt.callLater(dock.recount)
                delegate: Entry {
                    id: icon
                    required property int index
                    required property string display
                    required property var decoration
                    required property var url
                    required property bool isDir
                    required property bool selected
                    readonly property string fileName: dock.host.nameOf(url)
                    visible: dock.shows(fileName)
                    onFileNameChanged: Qt.callLater(dock.recount)
                    label: display
                    picture: decoration
                    chosen: selected
                    readonly property bool peekable: isDir && dock.host.peeks !== "none"
                    readonly property bool peeksOnClick: peekable && dock.host.peeks === "click"
                    readonly property bool peeksOnHover: peekable && !peeksOnClick
                    active: !dock.host.finger && !mouse.pressed && !peeksOnHover && dock.host.peeked !== icon
                    onHoveredChanged: {
                        if (!peeksOnHover) return;
                        if (hovered) { dock.host.peekStay(); linger.restart(); }
                        else { linger.stop(); dock.host.peekLeave(); }
                    }
                    // Waits a moment, because a double click opens the folder itself.
                    Timer { id: second; interval: 220; onTriggered: dock.host.peekAt(icon) }
                    Timer { id: linger; interval: 350; onTriggered: if (icon.hovered && !mouse.pressed) dock.host.peekAt(icon) }

                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                        property point grip
                        property bool ready: false
                        property bool modified: false       // Ctrl or Shift was held
                        function selectOnly() {
                            dock.model.clearSelection();
                            dock.model.setSelected(icon.index);
                            dock.anchorName = icon.fileName;
                        }
                        // Keeps a selection of several icons if this is one of them.
                        function select() {
                            if (!icon.selected) selectOnly();
                            dock.host.forceActiveFocus();
                        }
                        function selectRange() {
                            const list = dock.entries(), to = list.indexOf(icon);
                            let from = list.findIndex(c => c.fileName === dock.anchorName);
                            if (from < 0) from = to;
                            dock.model.clearSelection();
                            for (let i = Math.min(from, to); i <= Math.max(from, to); ++i) dock.model.setSelected(list[i].index);
                        }
                        // The pictures that follow the pointer, of all selected icons.
                        function grab() {
                            for (const other of dock.entries()) {
                                if (!other.selected) continue;
                                const at = other.mapToItem(flick, 0, 0);
                                other.grabToImage(result => dock.model.addItemDragImage(other.index, at.x, at.y, other.width, other.height, result.image));
                            }
                        }
                        function start() {
                            second.stop();
                            dock.host.peekClose();
                            dock.model.run(icon.index);
                            dock.model.clearSelection();
                        }
                        property bool held: false
                        property bool shown: false      // the content, when the press came
                        onPressAndHold: event => {      // a finger cannot hover
                            if (event.source === Qt.MouseEventNotSynthesized || !icon.peeksOnHover) return;
                            held = true;
                            dock.host.peekAt(icon);
                        }
                        onPressed: event => {
                            held = false;
                            linger.stop();
                            shown = dock.host.peeked === icon;
                            if (!shown || !icon.peeksOnClick) dock.host.peekClose();
                            grip = Qt.point(event.x, event.y);
                            ready = event.button === Qt.LeftButton && event.source === Qt.MouseEventNotSynthesized;
                            modified = event.button === Qt.LeftButton && (event.modifiers & (Qt.ControlModifier | Qt.ShiftModifier)) !== 0;
                            if (!ready) return;
                            dock.adapter.adapterView = flick;
                            if (!modified) select();
                            else {
                                second.stop();
                                dock.host.peekClose();
                                if (event.modifiers & Qt.ShiftModifier) selectRange();
                                else { dock.model.toggleSelected(icon.index); dock.anchorName = icon.fileName; }
                                dock.host.forceActiveFocus();
                                ready = icon.selected;
                            }
                            grab();
                        }
                        onPositionChanged: event => {
                            if (!ready || Math.hypot(event.x - grip.x, event.y - grip.y) < Qt.styleHints.startDragDistance) return;
                            ready = false;
                            const at = mapToItem(flick, event.x, event.y);
                            dock.model.dragSelected(at.x, at.y);
                        }
                        onReleased: ready = false
                        onClicked: event => {
                            if (held || modified) return;
                            if (event.button === Qt.LeftButton) { dock.anchorName = icon.fileName; if (icon.selected) selectOnly(); }
                            if (event.button === Qt.MiddleButton) { dock.model.run(icon.index); return; }
                            if (event.button === Qt.LeftButton && icon.peeksOnClick) {
                                select();
                                if (shown) dock.host.peekClose(); else second.restart();
                                return;
                            }
                            if (event.button === Qt.RightButton) { select(); dock.model.openContextMenu(icon, event.modifiers); }
                            else if (Qt.styleHints.singleClickActivation || event.source !== Qt.MouseEventNotSynthesized) start();
                        }
                        onDoubleClicked: event => { if (!modified && event.button === Qt.LeftButton && (icon.peeksOnClick || !Qt.styleHints.singleClickActivation)) start(); }
                    }

                    Loader {
                        active: dock.renaming !== "" && dock.renaming === icon.fileName
                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                        sourceComponent: QQC2.TextField {
                            text: icon.display
                            onAccepted: { dock.model.rename(icon.index, text); dock.renaming = ""; }
                            onActiveFocusChanged: if (!activeFocus) dock.renaming = ""
                            Keys.onEscapePressed: dock.renaming = ""
                            Component.onCompleted: { forceActiveFocus(); select(0, dock.model.fileExtensionBoundary(icon.index)); }
                        }
                    }
                }
            }

        }
    }

    property int listed: 0      // icons that have a file
    function recount() {
        const names = [];
        let count = 0;
        for (const child of row.children)
            if (child.fileName !== undefined) {
                names.push(child.fileName);
                if (child.display !== undefined) names.push(child.display);
                if (dock.shows(child.fileName)) count++;
            }
        listed = count;
        // Both docks see all files, so either may tell.
        if (JSON.stringify(names) !== JSON.stringify(host.names)) host.names = names;
    }
    onShowsChanged: Qt.callLater(recount)

    Connections {
        target: dock.model
        // Asked for by the context menu; only the dock that shows the icon answers.
        function onRequestRename() {
            for (const child of row.children)
                if (child.selected && child.visible) dock.renaming = child.fileName;
        }
    }
}
