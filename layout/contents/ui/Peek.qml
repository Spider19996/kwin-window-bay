// What is inside a folder of the dock. Files open with a click, folders are shown
// right here, the button in the title opens them in the file manager.
import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.ksvg as KSvg
import org.kde.plasma.plasmoid
import org.kde.private.desktopcontainment.folder as Folder

Item {
    id: peek

    property bool leaves: false     // closes when the pointer leaves
    readonly property bool list: Plasmoid.configuration.folderView === "list"
    property rect area              // the popup stays in there
    property Item icon: null        // icon it belongs to
    property var trail: []          // folders from the one in the dock to the one shown: { url, name }
    readonly property var here: trail.length ? trail[trail.length - 1] : null
    readonly property bool shown: icon !== null
    readonly property bool inside: pointer.hovered
    readonly property bool german: Qt.locale().name.startsWith("de")

    function open(from, url, name) {
        closing.stop();
        if (icon === from) return;
        icon = from;
        trail = [{ url: String(url), name: name }];
        const at = from.mapToItem(parent, from.width / 2, 0);
        below = at.y < parent.height / 2;
        middle = at.x;
        edge = below ? at.y + from.height + 14 : at.y - 14;
    }
    function leave() { if (leaves && !asking) closing.restart(); }     // the pointer may be on its way into the popup
    function stay() { closing.stop(); }
    function close() { closing.stop(); icon = null; }
    Timer { id: closing; interval: 350; onTriggered: if (!pointer.hovered) peek.close() }

    property bool asking: false     // a context menu is open
    property bool below: false
    property real middle: 0
    property real edge: 0
    readonly property int cell: Kirigami.Units.gridUnit * 6
    readonly property int line: Kirigami.Units.iconSizes.smallMedium + 10
    readonly property int columns: list ? 1 : Math.max(3, Math.min(6, Math.ceil(Math.sqrt(files.count * 1.6))))
    readonly property int lines: Math.max(1, Math.ceil(files.count / columns))
    readonly property real room: (below ? area.y + area.height - edge : edge - area.y) - 12

    visible: opacity > 0
    enabled: shown
    opacity: shown && dir.status !== Folder.FolderModel.Listing ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
    width: (list ? Kirigami.Units.gridUnit * 20 : columns * cell) + 24
    height: Math.min(room, title.height + lines * (list ? line : cell) + 28)
    x: Math.round(Math.max(area.x + 8, Math.min(area.x + area.width - width - 8, middle - width / 2)))
    y: Math.round(below ? edge : edge - height)

    HoverHandler {
        id: pointer
        onHoveredChanged: { if (hovered) peek.asking = false; else peek.leave(); }
    }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onWheel: event => event.accepted = true }

    Folder.FolderModel {
        id: dir
        url: peek.here ? peek.here.url : ""
        sortMode: 0
        sortDirsFirst: true
        parseDesktopFiles: true
        previews: true
        previewPlugins: ["imagethumbnail", "jpegthumbnail", "svgthumbnail"]
        viewAdapter: Folder.ItemViewAdapter {
            adapterView: files
            adapterModel: dir
            adapterIconSize: Kirigami.Units.iconSizes.huge
            adapterVisibleArea: Qt.rect(files.contentX, files.contentY, files.width, files.height)
        }
    }

    KSvg.FrameSvgItem { anchors.fill: parent; imagePath: "solid/dialogs/background" }

    Item {
        id: title
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
        height: 36
        QQC2.ToolButton {
            id: back
            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
            visible: peek.trail.length > 1
            width: visible ? implicitWidth : 0
            icon.name: "go-previous"
            display: QQC2.AbstractButton.IconOnly
            text: peek.german ? "Zurück" : "Back"
            onClicked: peek.trail = peek.trail.slice(0, -1)
        }
        QQC2.Label {
            anchors { left: back.right; leftMargin: 8; right: mode.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
            text: peek.here ? peek.here.name : ""
            textFormat: Text.PlainText
            elide: Text.ElideRight
            font.bold: true
        }
        QQC2.ToolButton {
            id: mode
            anchors { right: whole.left; verticalCenter: parent.verticalCenter }
            icon.name: peek.list ? "view-list-icons" : "view-list-details"
            display: QQC2.AbstractButton.IconOnly
            text: peek.list ? (peek.german ? "Als Symbole" : "As icons") : (peek.german ? "Als Liste" : "As a list")
            onClicked: Plasmoid.configuration.folderView = peek.list ? "grid" : "list"
        }
        QQC2.ToolButton {
            id: whole
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            icon.name: "document-open-folder"
            text: peek.german ? "Ordner öffnen" : "Open folder"
            onClicked: { Qt.openUrlExternally(dir.resolvedUrl); peek.close(); }
        }
    }

    GridView {
        id: files
        anchors { left: parent.left; right: parent.right; top: title.bottom; bottom: parent.bottom; margins: 12; topMargin: 4; bottomMargin: 10 }
        model: dir
        cellWidth: peek.list ? width : peek.cell
        cellHeight: peek.list ? peek.line : peek.cell
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        QQC2.ScrollBar.vertical: QQC2.ScrollBar {}

        delegate: Item {
            id: entry
            required property int index
            required property string display
            required property var decoration
            required property var url
            required property bool isDir
            required property bool selected
            width: files.cellWidth
            height: files.cellHeight
            KSvg.FrameSvgItem {
                anchors { fill: parent; margins: 1 }
                imagePath: "widgets/viewitem"
                prefix: entry.selected ? "selected" : "hover"
                visible: over.containsMouse || entry.selected
            }
            Kirigami.Icon {
                id: picture
                x: peek.list ? 8 : (parent.width - width) / 2
                y: peek.list ? (parent.height - height) / 2 : 8
                width: peek.list ? Kirigami.Units.iconSizes.smallMedium : Kirigami.Units.iconSizes.large; height: width
                source: entry.decoration
            }
            QQC2.Label {
                x: peek.list ? picture.x + picture.width + 8 : 4
                y: peek.list ? 0 : picture.y + picture.height + 4
                width: parent.width - x - 4
                height: parent.height - y - (peek.list ? 0 : 4)
                verticalAlignment: peek.list ? Text.AlignVCenter : Text.AlignTop
                text: entry.display
                textFormat: Text.PlainText
                horizontalAlignment: peek.list ? Text.AlignLeft : Text.AlignHCenter
                wrapMode: Text.Wrap
                maximumLineCount: peek.list ? 1 : 2
                elide: Text.ElideRight
                font: peek.list ? Kirigami.Theme.defaultFont : Kirigami.Theme.smallFont
            }
            MouseArea {
                id: over
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: event => {
                    dir.clearSelection();
                    if (event.button === Qt.RightButton) {
                        peek.asking = true;
                        dir.setSelected(entry.index);
                        dir.openContextMenu(entry, event.modifiers);
                        return;
                    }
                    if (entry.isDir) { peek.trail = peek.trail.concat([{ url: String(entry.url), name: entry.display }]); return; }
                    dir.run(entry.index);
                    peek.close();
                }
            }
        }
    }
    QQC2.Label {
        anchors.centerIn: files
        visible: files.count === 0
        text: peek.german ? "Dieser Ordner ist leer" : "This folder is empty"
        opacity: 0.7
    }
}
