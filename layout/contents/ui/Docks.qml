// The desktop icons of this monitor as one or two docks. All docks share the model
// of Plasma's own Folder View, so icons can be dragged from and to its desktops.
import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import org.kde.private.desktopcontainment.folder as Folder

Item {
    id: docks

    property string position: "bottom"      // "top", "bottom" or "both"
    property int iconSize: 48
    property bool finger: false             // a touch is no hover
    property real maxWidth: 800
    property real strength: 0.9
    property rect area                      // screen without panels
    property var topItems: []               // with two docks: file names in the upper one

    readonly property bool both: position === "both"
    readonly property bool listing: dir.status === Folder.FolderModel.Listing
    readonly property int spaceAbove: position === "bottom" ? 0 : upper.height + 12
    readonly property int spaceBelow: position === "top" ? 0 : lower.height + 12

    // Names of the icons, kept up to date for both docks.
    property var names: []
    function nameOf(url) { return decodeURIComponent(String(url).replace(/\/+$/, "").split("/").pop()); }

    Folder.FolderModel {
        id: dir
        url: "desktop:/"
        usedByContainment: true     // shows only what belongs to this monitor
        applet: Plasmoid
        parseDesktopFiles: true
        sortMode: 0
        sortDirsFirst: true
        previews: false
        viewAdapter: Folder.ItemViewAdapter {       // the model starts drags from its parent
            id: adapter
            adapterView: lower.view
            adapterModel: dir
            adapterIconSize: docks.iconSize
            adapterVisibleArea: Qt.rect(0, 0, adapterView.width, adapterView.height)
        }
    }

    // ---- content of folders, while the pointer is on them -----------------
    property string peeks: "click"          // "click", "hover" or "none"
    readonly property bool peeking: peek.visible
    readonly property Item peeked: peek.icon
    function peekAt(icon) { peek.open(icon, icon.url, icon.display); }
    function peekStay() { peek.stay(); }
    function peekLeave() { peek.leave(); }
    function peekClose() { peek.close(); }
    Peek { id: peek; z: 2; area: docks.area; leaves: docks.peeks === "hover" }

    // An icon stays selected until something else is clicked, so that the keys below work on it.
    function pressedAt(target, point) {
        const inside = item => { const at = item.mapFromItem(target, point.x, point.y); return item.visible && item.contains(at); };
        if (inside(peek) || [upper, lower].some(d => inside(d) && d.iconAt(target, point))) return;
        dir.clearSelection();
        peek.close();
    }
    Keys.onPressed: event => {
        const chosen = dir.hasSelection();
        if (event.key === Qt.Key_Escape) { dir.clearSelection(); peek.close(); }
        else if (event.matches(StandardKey.Paste)) dir.paste();
        else if (!chosen) return;
        else if (event.matches(StandardKey.Copy)) dir.copy();
        else if (event.matches(StandardKey.Cut)) dir.cut();
        else if (event.matches(StandardKey.Delete)) { const trash = dir.action("trash"); if (trash && trash.enabled) trash.trigger(); }
        else if (event.key === Qt.Key_F2) { const rename = dir.action("rename"); if (rename && rename.enabled) rename.trigger(); }
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) dir.runSelected();
        else return;
        event.accepted = true;
    }

    // Puts files that were dropped on a dock where they belong.
    function assign(dropped, dock) {
        if (!both) return;
        const rest = topItems.filter(n => !dropped.includes(n));
        topItems = dock === upper ? rest.concat(dropped) : rest;
        Plasmoid.configuration.topItems = topItems;
    }
    function dockAt(target, event) {
        return [upper, lower].find(d => {
            const at = d.mapFromItem(target, event.x, event.y);
            return d.visible && at.x >= -d.cell && at.x < d.width + d.cell && at.y >= -12 && at.y < d.height + 12;
        }) || null;
    }
    // Files dropped on the desktop: on a folder, into a dock, or next to them.
    function drop(target, event) {
        const dropped = event.mimeData.urls.map(nameOf);
        const dock = dockAt(target, event);
        dir.clearSelection();
        const item = dock ? dock.iconAt(target, event) : null;
        if (item && item.isDir && !dropped.includes(item.fileName)) {
            dir.drop(target, event, item.index, false);
            return;
        }
        if (dock) assign(dropped, dock);
        if (dropped.every(n => names.includes(n))) event.accept(Qt.IgnoreAction);  // only moved between docks
        else dir.drop(target, event, -1, false);
    }

    // Drawing a frame on the free space around the docks selects the icons in it.
    component Around: MouseArea {
        id: around
        required property Item dock
        property point start
        property bool drawing: false
        visible: dock.visible
        x: dock.x - 64
        y: dock.y - 64
        width: dock.width + 128
        height: dock.height + 128
        preventStealing: true
        onPressed: event => {
            if (event.source !== Qt.MouseEventNotSynthesized) { event.accepted = false; return; }
            start = mapToItem(docks, event.x, event.y);
            docks.forceActiveFocus();
        }
        onPositionChanged: event => {
            const to = mapToItem(docks, event.x, event.y);
            if (!drawing && Math.hypot(to.x - start.x, to.y - start.y) < Qt.styleHints.startDragDistance) return;
            drawing = true;
            frame.x = Math.min(start.x, to.x);
            frame.y = Math.min(start.y, to.y);
            frame.width = Math.abs(to.x - start.x);
            frame.height = Math.abs(to.y - start.y);
            frame.visible = true;
            dir.clearSelection();
            for (const icon of dock.iconsIn(docks, Qt.rect(frame.x, frame.y, frame.width, frame.height))) dir.setSelected(icon.index);
        }
        onReleased: { drawing = false; frame.visible = false; }
        onCanceled: { drawing = false; frame.visible = false; }
    }
    Around { dock: upper }
    Around { dock: lower }
    Rectangle {
        id: frame
        visible: false
        z: 1
        color: Qt.alpha(Kirigami.Theme.highlightColor, 0.25)
        border { width: 1; color: Kirigami.Theme.highlightColor }
    }

    Dock {
        id: upper
        visible: docks.position !== "bottom"
        x: Math.round((docks.width - width) / 2)
        y: docks.area.y + 12
        model: dir
        host: docks
        adapter: adapter
        shows: name => !docks.both || docks.topItems.includes(name)
    }
    Dock {
        id: lower
        visible: docks.position !== "top"
        x: Math.round((docks.width - width) / 2)
        y: docks.area.y + docks.area.height - height - 12
        model: dir
        host: docks
        adapter: adapter
        shows: name => !docks.both || !docks.topItems.includes(name)
    }
}
