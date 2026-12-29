// Grid of live previews for all minimized windows on one monitor.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Effects
import QtQuick.Shapes
import org.kde.kirigami as Kirigami
import org.kde.pipewire as PipeWire
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.workspace.dbus as DBus
import org.kde.taskmanager as TaskManager
import "arrange.js" as Arrange

Item {
    id: shelf

    property alias screenGeometry: tasks.screenGeometry
    readonly property alias parked: tasks.count
    property int sideMargin: 90     // keeps the left panel and desktop widgets free

    readonly property bool german: Qt.locale().name.startsWith("de")
    function tr(en, de) { return german ? de : en; }

    property real tileOpacity: 0.9
    property real previewOpacity: 1
    property int previewRadius: 10
    property int tileRadius: 12
    property int maxTileWidth: 560
    property int gap: 20
    property bool wobble: true
    // Buttons: "always", "hover" or "never"
    property string upButton: "always"
    property string openButton: "always"
    property string closeButton: "hover"
    property string mediaButtons: "always"
    property string mediaPlace: "auto"      // or "topLeft", "top", "topRight", "left", "middle", ...
    property string workspaceButtons: "hover"       // of Vivaldi windows
    property var hiddenWorkspaces: []               // ids without a button
    property var buttonOrder: ["close", "open", "up"]   // from left to right
    property string dragWith: "left"    // moves tiles: "left", "meta" or "none"
    // Clicks on a tile: "open", "fetch", "close", "menu" or "none"
    property string leftAction: "fetch"
    property string middleAction: "close"
    property string rightAction: "menu"
    property string ctrlRightAction: "fetch"
    // With split, the preview has two halves: the one towards the main monitor sends
    // the window there, the other one opens it here. The bar below keeps its buttons.
    property bool split: true
    property rect mainGeometry
    readonly property string mainSide: Arrange.side(screenGeometry, mainGeometry)
    readonly property string mainIcon: ({ up: "go-up", down: "go-down", left: "go-previous", right: "go-next" })[mainSide]
    readonly property point mainWay: ({ up: Qt.point(0, -1), down: Qt.point(0, 1), left: Qt.point(-1, 0), right: Qt.point(1, 0) })[mainSide]
    function towardsMain(tile, x, y) {      // a point of the shelf
        return (x - tile.x - tile.width / 2) * mainWay.x + (y - tile.y - (tile.height - header) / 2) * mainWay.y > 0;
    }
    property string align: "center"     // or "top", "bottom", "left", "right", "topLeft", ...
    property bool finger: false     // a touch is no hover
    property string arrangement: "triangleDown"     // see arrange.js
    property int spaceAbove: 0      // taken by the folders
    property int spaceBelow: 0
    readonly property int topMargin: 30
    readonly property int header: 52
    readonly property int inset: 8      // between tile and preview

    // Places for any number of tiles; x and y are coordinates of the parent.
    function grid(count) {
        const found = Arrange.arrange(arrangement, count, { width: parent.width - 2 * sideMargin,
            height: parent.height - spaceAbove - spaceBelow - 2 * topMargin, gap: gap, header: header, largest: maxTileWidth });
        found.x = /left/i.test(align) ? sideMargin : /right/i.test(align) ? parent.width - found.width - sideMargin
            : Math.round((parent.width - found.width) / 2);
        found.y = /^top/.test(align) ? spaceAbove + topMargin : /^bottom/.test(align) ? parent.height - spaceBelow - found.height - topMargin
            : Math.round((parent.height + spaceAbove - spaceBelow - found.height) / 2);
        return found;
    }
    readonly property var layout: grid(tasks.count)

    // Only as large as the tiles, so the desktop around them stays usable.
    x: layout.x
    y: layout.y
    width: layout.width
    height: layout.height

    // ---- where windows land ---------------------------------------------
    // KWin gets the place of the tile for windows on other monitors, so that they can
    // fly straight into it. For those on this monitor only for a moment, when the KWin
    // script or a click here is about to move them: KWin's own animation would
    // otherwise lead to the tile, too, and not to the icon in the task bar.
    property var flying: ({})       // window -> until when its tile is needed
    property double allFlying: 0    // the same for all windows
    DBus.SignalWatcher {
        busType: DBus.BusType.Session
        service: "org.kde.kglobalaccel"
        path: "/component/kwin"
        iface: "org.kde.kglobalaccel.Component"
        function dbusglobalShortcutPressed(component, name, time) {
            if (String(name) !== "WindowBayTiles") return;
            shelf.allFlying = Date.now() + 500;
            settle.restart();
            shelf.publishAll();
        }
    }
    function isHere(index) {
        const g = all.data(index, TaskManager.AbstractTasksModel.ScreenGeometry);
        return !!g && g.x === screenGeometry.x && g.y === screenGeometry.y;
    }
    function windowAt(model, index) { return String((model.data(index, TaskManager.AbstractTasksModel.WinIdList) || [])[0]); }
    function needsTile(window) {
        flying[window] = Date.now() + 500;
        settle.restart();
    }
    Timer { id: settle; interval: 520; onTriggered: shelf.publishAll() }
    TaskManager.TasksModel {
        id: all
        groupMode: TaskManager.TasksModel.GroupDisabled
        sortMode: TaskManager.TasksModel.SortDisabled
        onCountChanged: publish.restart()
        onDataChanged: { shelf.titles++; publish.restart(); }
    }
    onLayoutChanged: publish.restart()
    Timer {
        id: publish
        interval: 60
        onTriggered: shelf.publishAll()
    }
    function publishAll() {
        const slots = {};
        order.forEach((window, place) => slots[window] = place);
        const now = layout, next = grid(tasks.count + 1);
        for (let i = 0; i < all.count; i++) {
            const index = all.index(i, 0);
            if (!all.data(index, TaskManager.AbstractTasksModel.IsWindow)) continue;
            const window = windowAt(all, index), slot = slots[window];
            const l = slot === undefined ? next : now;
            const place = slot === undefined ? tasks.count : slot;
            const spot = l.places[Math.min(place, l.places.length - 1)];
            const empty = (slot !== undefined || isHere(index)) && !(flying[window] > Date.now()) && allFlying < Date.now();
            landing.x = l.x + spot.x + inset;
            landing.y = l.y + spot.y + inset;
            landing.width = empty ? 0 : spot.width - 2 * inset;
            landing.height = empty ? 0 : spot.height - header - inset;
            all.requestPublishDelegateGeometry(index, Qt.rect(0, 0, 0, 0), landing);
        }
    }
    Item {
        x: -shelf.x; y: -shelf.y
        Item { id: landing }
    }

    TaskManager.VirtualDesktopInfo { id: desktop }
    TaskManager.TasksModel {
        id: tasks
        filterByScreen: true
        filterNotMinimized: true
        filterByVirtualDesktop: true
        virtualDesktop: desktop.currentDesktop
        groupMode: TaskManager.TasksModel.GroupDisabled
        sortMode: TaskManager.TasksModel.SortDisabled
        onCountChanged: { shelf.arrange(); publish.restart(); }
    }

    // ---- order of the tiles ---------------------------------------------
    property var order: []      // windows by place, a new one always comes last
    function arrange() {
        const now = [];
        for (let i = 0; i < tasks.count; i++)
            now.push(windowAt(tasks, tasks.index(i, 0)));
        order = order.filter(window => now.includes(window)).concat(now.filter(window => !order.includes(window)));
    }
    function moveTo(window, place) {
        const next = order.filter(other => other !== window);
        next.splice(place, 0, window);
        order = next;
        publish.restart();
    }
    // Place under a point of the shelf, or the one closest to it.
    function placeAt(x, y) {
        let best = 0, least = Infinity;
        layout.places.slice(0, tasks.count).forEach((spot, i) => {
            const away = Math.hypot(Math.max(spot.x - x, 0, x - spot.x - spot.width), Math.max(spot.y - y, 0, y - spot.y - spot.height));
            if (away < least) { least = away; best = i; }
        });
        return best;
    }

    // ---- start ------------------------------------------------------------
    // While Plasma starts, it is busy and every animation would stutter. So the
    // tiles wait until it is calm, and then their live pictures start one by one.
    property bool calm: false
    property int live: 0            // that many tiles may show their live picture
    property bool warm: false       // all of them run, new tiles need not wait
    Timer {
        property double last: Date.now()
        readonly property double begin: Date.now()
        property int punctual: 0
        interval: 80
        repeat: true
        running: !shelf.calm
        onTriggered: {
            const now = Date.now();
            punctual = now - last < interval + 25 ? punctual + 1 : 0;
            last = now;
            if (punctual >= 5 || now - begin > 6000) shelf.calm = true;
        }
    }
    Timer {
        interval: 140
        repeat: true
        running: shelf.calm && !shelf.warm
        onTriggered: if (++shelf.live >= tasks.count) shelf.warm = true
    }

    // Announces to the KWin script what comes next, then acts on the window.
    function announce(row, shortcut, action) {
        const index = tasks.makePersistentModelIndex(row);
        needsTile(windowAt(tasks, tasks.index(row, 0)));
        publishAll();
        const reply = DBus.SessionBus.asyncCall({
            service: "org.kde.kglobalaccel", path: "/component/kwin",
            iface: "org.kde.kglobalaccel.Component", member: "invokeShortcut",
            arguments: [new DBus.string(shortcut)]
        });
        reply.finished.connect(() => action(index));
    }
    // A shortcut cannot name a window, so "keep above" marks it. The script
    // takes that back and sends the window to the other monitor.
    function fetch(row) { announce(row, "WindowBayFetch", index => tasks.requestToggleKeepAbove(index)); }
    function open(row) { announce(row, "WindowBayOpen", index => tasks.requestToggleMinimized(index)); }
    function close(row) { tasks.requestClose(tasks.makeModelIndex(row)); }

    // ---- media ------------------------------------------------------------
    Loader { id: media; source: "Players.qml" }
    property int titles: 0      // counts changes of window titles
    // A browser has one player for all its windows. If one of them names the
    // track in its title, only that one gets the buttons.
    function playsIn(player, title, pid, titles) {
        if (!player.track || title.includes(player.track)) return true;
        const role = TaskManager.AbstractTasksModel;
        for (let i = 0; i < all.count; i++) {
            const index = all.index(i, 0);
            if (all.data(index, role.AppPid) === pid && String(all.data(index, Qt.DisplayRole)).includes(player.track)) return false;
        }
        return true;
    }

    Vivaldi { id: vivaldi }
    function isVivaldi(index) { return /vivaldi/i.test(String(all.data(index, TaskManager.AbstractTasksModel.AppId))); }
    function vivaldiActive() {
        for (let i = 0; i < all.count; i++) {
            const index = all.index(i, 0);
            if (all.data(index, TaskManager.AbstractTasksModel.IsActive) && isVivaldi(index)) return true;
        }
        return false;
    }

    // A finger cannot hover. Its first tap on the title shows the hidden buttons instead.
    property string touched: ""     // that window shows them now
    readonly property bool hides: [upButton, openButton, closeButton, workspaceButtons].includes("hover")
    Timer { id: untouch; interval: 5000; onTriggered: shelf.touched = "" }
    function touch(window) { touched = window; untouch.restart(); }
    function shown(mode, hovered) { return mode === "always" || (mode === "hover" && hovered); }
    function act(action, tile, x, y) {
        if (action === "open") open(tile.index);
        else if (action === "fetch") fetch(tile.index);
        else if (action === "close") close(tile.index);
        else if (action === "menu") {
            menu.row = tile.index;
            menu.visualParent = tile;
            menu.open(x, y);
        }
    }

    PlasmaExtras.Menu {
        id: menu
        property int row: -1
        PlasmaExtras.MenuItem { text: shelf.tr("Open here", "Hier öffnen"); icon: "window"; onClicked: shelf.open(menu.row) }
        PlasmaExtras.MenuItem { text: shelf.tr("Send to main monitor", "Auf den Hauptmonitor"); icon: shelf.mainIcon; onClicked: shelf.fetch(menu.row) }
        PlasmaExtras.MenuItem { separator: true }
        PlasmaExtras.MenuItem { text: shelf.tr("Close", "Schließen"); icon: "window-close"; onClicked: shelf.close(menu.row) }
    }

    // A regular button, so the application style of the desktop draws it.
    component TileButton: QQC2.Button {
        property string hint
        property string mode
        width: 40
        height: 40
        display: QQC2.AbstractButton.IconOnly
        text: hint
        focusPolicy: Qt.NoFocus
        QQC2.ToolTip.text: hint
        QQC2.ToolTip.visible: hover.hovered && !shelf.finger
        QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
        HoverHandler { id: hover; acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad; cursorShape: Qt.PointingHandCursor }
    }

    Repeater {
        model: tasks
        Rectangle {
            id: tile
            required property var model
            required property int index
            readonly property string window: String((model.WinIdList || [])[0])
            readonly property int place: { const at = shelf.order.indexOf(window); return at < 0 ? index : at; }
            property bool dragged: false
            property point dragAt
            property bool raised: false     // stays above the others until it has settled
            readonly property var spot: shelf.layout.places[Math.min(place, shelf.layout.places.length - 1)]
            readonly property bool over: tileHover.hovered && !shelf.finger
            readonly property bool pointed: tile.over || shelf.touched === window
            x: dragged ? dragAt.x : spot.x
            y: dragged ? dragAt.y : spot.y
            z: dragged ? 2 : raised || over ? 1 : 0
            // Measured on the shelf, which stays in place, or the tile would flicker at its middle.
            readonly property point pointer: {
                const at = tileHover.point.scenePosition;
                return Qt.point(at.x - shelf.x, at.y - shelf.y);
            }
            readonly property bool splitting: shelf.split && over && !dragged && pointer.y < y + height - shelf.header
            readonly property bool towards: shelf.towardsMain(tile, pointer.x, pointer.y)
            // A little larger under the mouse.
            scale: over && !dragged ? 1.04 : 1
            Behavior on scale { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic } }
            width: spot.width
            height: spot.height
            radius: shelf.tileRadius
            // Colours of a normal window instead of those of the desktop.
            Kirigami.Theme.inherit: false
            Kirigami.Theme.colorSet: Kirigami.Theme.Window
            function mix(other, amount) { return Kirigami.ColorUtils.linearInterpolation(Kirigami.Theme.backgroundColor, other, amount); }
            // At least slightly visible while the pointer is on it.
            readonly property real strength: tile.over ? Math.min(1, Math.max(0.3, shelf.tileOpacity + 0.04)) : shelf.tileOpacity
            color: Qt.alpha(mix(Kirigami.Theme.highlightColor, tap.pressed ? 0.3 : tile.over ? 0.12 : 0), strength)
            border.width: tile.over ? 2 : 1
            border.color: tile.over ? Kirigami.Theme.highlightColor : Qt.alpha(mix(Kirigami.Theme.textColor, 0.25), Math.min(1, shelf.tileOpacity * 2))

            // Make room for new tiles smoothly. A new tile itself appears in place,
            // once the window has flown in.
            property bool settled: false
            // Not if animations are turned off in the system settings.
            readonly property bool wobbles: shelf.wobble && Kirigami.Units.longDuration > 1
            readonly property bool slides: settled && !wobbles && !dragged
            Wobble {
                id: wobbly
                enabled: tile.settled && tile.wobbles
                x: shelf.x + tile.x
                y: shelf.y + tile.y
                width: tile.width
                height: tile.height
                onActiveChanged: if (!active && !tile.dragged) tile.raised = false
            }
            layer.enabled: wobbly.active
            layer.smooth: true
            layer.effect: wobbly.effect
            opacity: 0
            property bool early: true       // there since the start
            Component.onCompleted: early = !shelf.warm
            Timer {
                running: shelf.calm
                interval: tile.early ? 60 : 220
                onTriggered: { tile.settled = true; appear.start(); }
            }
            // Runs apart from the busy main thread, unlike a NumberAnimation.
            OpacityAnimator { id: appear; target: tile; from: 0; to: 1; duration: tile.early ? 350 : 160; easing.type: Easing.OutCubic }
            Behavior on x { enabled: tile.slides; NumberAnimation { duration: 220; easing.type: Easing.InOutCubic } }
            Behavior on y { enabled: tile.slides; NumberAnimation { duration: 220; easing.type: Easing.InOutCubic } }
            Behavior on width { enabled: tile.slides; NumberAnimation { duration: 220; easing.type: Easing.InOutCubic } }
            Behavior on height { enabled: tile.slides; NumberAnimation { duration: 220; easing.type: Easing.InOutCubic } }

            HoverHandler { id: tileHover; acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad }
            MouseArea {
                id: tap
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                cursorShape: tile.dragged ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                preventStealing: true
                property point grip
                property bool ready: false      // this press may become a drag
                property bool moved: false      // and did, so it is no click
                onPressed: mouse => {
                    grip = Qt.point(mouse.x, mouse.y);
                    moved = false;
                    ready = mouse.button === Qt.LeftButton && (shelf.dragWith === "left"
                        || (shelf.dragWith === "meta" && (mouse.modifiers & Qt.MetaModifier)));
                }
                onPositionChanged: mouse => {
                    if (!ready) return;
                    if (!moved && Math.hypot(mouse.x - grip.x, mouse.y - grip.y) < Qt.styleHints.startDragDistance) return;
                    const at = mapToItem(shelf, mouse.x, mouse.y);
                    if (!moved) wobbly.grab = Qt.point(grip.x / tile.width, grip.y / tile.height);
                    tile.dragAt = Qt.point(at.x - grip.x, at.y - grip.y);
                    moved = tile.dragged = tile.raised = true;
                    const place = shelf.placeAt(at.x, at.y);
                    if (place !== tile.place) shelf.moveTo(tile.window, place);
                }
                function drop() { ready = tile.dragged = false; wobbly.grab = null; }
                onReleased: drop()
                onCanceled: drop()
                onClicked: mouse => {
                    if (moved) return;
                    if (mouse.source !== Qt.MouseEventNotSynthesized && mouse.button === Qt.LeftButton && shelf.hides
                        && mouse.y > height - shelf.header && shelf.touched !== tile.window) { shelf.touch(tile.window); return; }
                    shelf.touched = "";
                    if (shelf.split && mouse.button === Qt.LeftButton && mouse.y < height - shelf.header) {
                        const at = mapToItem(shelf, mouse.x, mouse.y);
                        shelf.act(shelf.towardsMain(tile, at.x, at.y) ? "fetch" : "open", tile, mouse.x, mouse.y);
                        return;
                    }
                    shelf.act(
                    mouse.button === Qt.MiddleButton ? shelf.middleAction
                    : mouse.button === Qt.LeftButton ? shelf.leftAction
                    : (mouse.modifiers & Qt.ControlModifier) ? shelf.ctrlRightAction : shelf.rightAction,
                    tile, mouse.x, mouse.y);
                }
            }
            Item {
                anchors { left: parent.left; right: parent.right; top: parent.top; bottom: bar.top; margins: shelf.inset; bottomMargin: 0 }
                opacity: shelf.previewOpacity
                // Shown until the live picture arrives, or if there is none.
                Kirigami.Icon {
                    anchors.centerIn: parent
                    width: 64; height: 64
                    source: tile.model.decoration
                    opacity: 1 - video.opacity
                    visible: opacity > 0
                }
                PipeWire.PipeWireSourceItem {
                    id: video
                    anchors.fill: parent
                    nodeId: cast.nodeId
                    opacity: ready ? 1 : 0
                    Behavior on opacity { enabled: tile.early; NumberAnimation { duration: 250 } }
                    layer.enabled: shelf.previewRadius > 0
                    layer.effect: MultiEffect {
                        maskEnabled: true
                        maskSource: mask
                        maskThresholdMin: 0.5
                        maskSpreadAtMin: 1
                    }
                    TaskManager.ScreencastingRequest {
                        id: cast
                        uuid: (!tile.early || shelf.warm || shelf.live > tile.place) && tile.model.WinIdList && tile.model.WinIdList.length ? tile.model.WinIdList[0] : ""
                    }
                }
            }
            // Covers just the picture, which rarely fills the whole area.
            Item {
                id: mask
                width: video.width; height: video.height
                visible: false
                layer.enabled: shelf.previewRadius > 0
                Rectangle {
                    x: video.paintedRect.x; y: video.paintedRect.y
                    width: video.paintedRect.width; height: video.paintedRect.height
                    radius: shelf.previewRadius
                }
            }
            // The two halves: the arrow sends the window to the main monitor, the other one opens it here.
            Item {
                id: halves
                anchors { left: parent.left; right: parent.right; top: parent.top; bottom: bar.top; margins: shelf.inset; bottomMargin: 0 }
                readonly property bool sideways: shelf.mainWay.x !== 0
                opacity: tile.splitting ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
                Repeater {
                    model: [true, false]        // towards the main monitor, and away from it
                    Rectangle {
                        id: half
                        required property bool modelData
                        readonly property bool pointed: tile.towards === modelData && !controlsHover.hovered && !tile.workspacesPointed
                        readonly property int sign: modelData ? 1 : -1
                        width: halves.sideways ? halves.width / 2 - 2 : halves.width
                        height: halves.sideways ? halves.height : halves.height / 2 - 2
                        x: halves.sideways && shelf.mainWay.x * sign > 0 ? halves.width - width : 0
                        y: !halves.sideways && shelf.mainWay.y * sign > 0 ? halves.height - height : 0
                        radius: shelf.previewRadius
                        color: Qt.alpha(pointed ? Kirigami.Theme.highlightColor : Kirigami.Theme.backgroundColor, pointed ? 0.35 : 0.25)
                        border.width: pointed ? 2 : 1
                        border.color: pointed ? Kirigami.Theme.highlightColor : Qt.alpha(Kirigami.Theme.textColor, 0.3)
                        // The arrow keeps clear of the media buttons: it uses the larger part
                        // of its half above or below them.
                        readonly property real centre: halves.x + x + width / 2
                        readonly property bool covered: controls.visible && controls.x < centre + 36 && controls.x + controls.width > centre - 36
                        readonly property int edge: tile.showsWorkspaces && !halves.sideways ? 56 : 0
                        readonly property real upper: y + (shelf.mainWay.y * sign < 0 ? edge : 0)
                        readonly property real lower: y + height - (shelf.mainWay.y * sign > 0 ? edge : 0)
                        readonly property real bandTop: covered ? controls.y - halves.y - 4 : lower
                        readonly property real bandBottom: covered ? bandTop + controls.height + 8 : lower
                        readonly property real above: Math.max(0, Math.min(lower, bandTop) - upper)
                        readonly property real below: Math.max(0, lower - Math.max(upper, bandBottom))
                        readonly property real free: Math.max(above, below)
                        readonly property real from: above >= below ? upper - y : lower - below - y
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: Math.max(22, Math.min(64, half.width * 0.6, half.free * 0.8))
                            y: Math.max(half.from + 2, Math.min(half.from + half.free - height - 2, (half.height - height) / 2))
                            height: width
                            radius: width / 2
                            color: half.pointed ? Kirigami.Theme.highlightColor : Qt.alpha(Kirigami.Theme.backgroundColor, 0.85)
                            border.width: 2
                            border.color: half.pointed ? Kirigami.Theme.highlightedTextColor : Qt.alpha(Kirigami.Theme.textColor, 0.5)
                            Shape {
                                anchors.centerIn: parent
                                width: 36; height: 36
                                scale: parent.width / 72
                                rotation: half.modelData ? ({ up: 0, right: 90, down: 180, left: 270 })[shelf.mainSide] : 0
                                preferredRendererType: Shape.CurveRenderer
                                ShapePath {
                                    strokeColor: half.pointed ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                                    strokeWidth: 6
                                    fillColor: "transparent"
                                    capStyle: ShapePath.RoundCap
                                    joinStyle: ShapePath.RoundJoin
                                    // An arrow to the main monitor, or "full screen": the window stays on this one.
                                    PathSvg { path: half.modelData ? "M6 23 L18 11 L30 23" : "M7 13 V7 H13 M23 7 H29 V13 M29 23 V29 H23 M13 29 H7 V23" }
                                }
                            }
                        }
                    }
                }
            }
            Rectangle {
                id: controls
                readonly property var player: media.item && shelf.mediaButtons !== "never"
                    ? media.item.of(tile.model.LauncherUrlWithoutIcon, tile.model.AppPid, media.item.revision) : null
                visible: player !== null && media.item.active(player) && shelf.shown(shelf.mediaButtons, tile.pointed)
                    && shelf.playsIn(player, String(tile.model.display), tile.model.AppPid, shelf.titles)
                // "auto": with halves above each other on the line between them, else at the bottom.
                // A small preview has room for both arrows only in the middle of its height.
                readonly property bool stacked: shelf.split && shelf.mainWay.x === 0
                readonly property string at: shelf.mediaPlace !== "auto" ? shelf.mediaPlace : stacked ? "middle" : "bottom"
                readonly property string row: /^bottom/.test(at) ? "bottom" : /^top/.test(at) ? "top" : "middle"
                x: /left$/i.test(at) ? shelf.inset + 8 : /right$/i.test(at) ? parent.width - width - shelf.inset - 8 : Math.round((parent.width - width) / 2)
                y: row === "middle" || (stacked && bar.y - shelf.inset < 180) ? Math.round((shelf.inset + bar.y - height) / 2)
                    : row === "top" ? shelf.inset + 8 : bar.y - height - 8
                // A normal button with an own symbol, as those of most icon themes have a circle.
                component MediaButton: TileButton {
                    id: button
                    property string glyph
                    readonly property var glyphs: ({       // on a field of 24 x 24
                        play: "M7 3.5 L7 20.5 L21 12 Z",
                        pause: "M5.5 4 H10 V20 H5.5 Z M14 4 H18.5 V20 H14 Z",
                        previous: "M3.5 4 H7 V20 H3.5 Z M21 4 V20 L8 12 Z",
                        next: "M17 4 H20.5 V20 H17 Z M3 4 V20 L16 12 Z" })
                    Shape {
                        anchors.centerIn: parent
                        width: 24; height: 24
                        scale: 0.8
                        preferredRendererType: Shape.CurveRenderer
                        opacity: button.enabled ? 1 : 0.35
                        ShapePath {
                            fillColor: Kirigami.Theme.textColor
                            strokeWidth: -1
                            PathSvg { path: button.glyphs[button.glyph] }
                        }
                    }
                }
                width: mediaRow.width + 12
                height: mediaRow.height + 12
                radius: shelf.tileRadius
                color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.8)    // readable on any picture
                HoverHandler { id: controlsHover }
                MouseArea { anchors.fill: parent }      // a click beside a button or on a disabled one is no click on the tile
                Row {
                    id: mediaRow
                    anchors.centerIn: parent
                    spacing: 6
                    MediaButton {
                        enabled: controls.player !== null && controls.player.canGoPrevious
                        glyph: "previous"
                        hint: shelf.tr("Previous", "Vorheriger Titel")
                        onClicked: controls.player.Previous()
                    }
                    MediaButton {
                        readonly property bool playing: controls.player !== null && media.item.playing(controls.player)
                        enabled: controls.player !== null && (playing ? controls.player.canPause : controls.player.canPlay)
                        glyph: playing ? "pause" : "play"
                        hint: playing ? shelf.tr("Pause", "Pause") : shelf.tr("Play", "Wiedergabe")
                        onClicked: controls.player.PlayPause()
                    }
                    MediaButton {
                        enabled: controls.player !== null && controls.player.canGoNext
                        glyph: "next"
                        hint: shelf.tr("Next", "Nächster Titel")
                        onClicked: controls.player.Next()
                    }
                }
            }
            // The workspaces of a Vivaldi window, in the half under the pointer: a click switches, and the
            // window goes to the main monitor or opens here, as that half says.
            readonly property bool browser: shelf.workspaceButtons !== "never" && /vivaldi/i.test(String(model.AppId))
            readonly property var workspaces: browser
                ? vivaldi.workspaces.filter(space => !Array.from(shelf.hiddenWorkspaces).includes(space.id)) : []
            onPointedChanged: if (pointed && browser) vivaldi.refresh()     // they may have changed
            onBrowserChanged: if (browser) vivaldi.refresh()                // just parked
            readonly property bool showsWorkspaces: workspaces.length > 0 && shelf.shown(shelf.workspaceButtons, pointed)
            property int workspacesPointed: 0
            Repeater {
                model: [true, false]        // towards the main monitor, and away from it
                Rectangle {
                    id: spaces
                    required property bool modelData
                    readonly property bool sideways: shelf.mainWay.x !== 0
                    readonly property int sign: modelData ? 1 : -1
                    // Only in the half under the pointer, so they are never there twice.
                    visible: tile.showsWorkspaces && modelData === (tile.over && tile.towards)
                    // At the outer edge of its half.
                    x: !sideways ? Math.round((parent.width - width) / 2)
                        : shelf.mainWay.x * sign < 0 ? shelf.inset + 8 : parent.width - width - shelf.inset - 8
                    y: sideways ? Math.round((shelf.inset + parent.height - shelf.header - height) / 2)
                        : shelf.mainWay.y * sign < 0 ? shelf.inset + 8 : parent.height - shelf.header - height - 8
                    width: spaceRow.width + 12
                    height: spaceRow.height + 12
                    radius: shelf.tileRadius
                    color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.8)
                    HoverHandler { onHoveredChanged: tile.workspacesPointed += hovered ? 1 : -1 }
                    MouseArea { anchors.fill: parent }
                    Grid {
                        id: spaceRow
                        anchors.centerIn: parent
                        spacing: 6
                        columns: spaces.sideways ? 1 : tile.workspaces.length
                        Repeater {
                            model: tile.workspaces
                            TileButton {
                                id: space
                                required property var modelData
                                width: 36
                                height: 36
                                hint: (modelData.name || shelf.tr("Without workspace", "Ohne Arbeitsbereich")) + " – "
                                    + (spaces.modelData ? shelf.tr("on the main monitor", "auf den Hauptmonitor")
                                        : shelf.tr("open here", "hier öffnen"))
                                onClicked: {
                                    vivaldi.switchTo(modelData, shelf.vivaldiActive);
                                    if (spaces.modelData) shelf.fetch(tile.index);
                                    else shelf.open(tile.index);
                                }
                                // Vivaldi draws its icons in the text colour.
                                Image {
                                    anchors.centerIn: parent
                                    width: 20; height: 20
                                    sourceSize: Qt.size(40, 40)
                                    visible: space.modelData.icon !== "" && space.modelData.emoji === ""     // an emoji wins
                                    source: visible ? "data:image/svg+xml;utf8," + encodeURIComponent(
                                        space.modelData.icon.replace(/currentColor/g, String(Kirigami.Theme.textColor))) : ""
                                }
                                Text {
                                    anchors.centerIn: parent
                                    visible: text !== ""
                                    text: space.modelData.emoji
                                    font.pixelSize: 18
                                }
                                Kirigami.Icon {
                                    anchors.centerIn: parent
                                    width: 20; height: 20
                                    visible: space.modelData.icon === "" && space.modelData.emoji === ""
                                    source: "window"
                                }
                            }
                        }
                    }
                }
            }
            Item {
                id: bar
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: shelf.header
                readonly property var buttons: ({ close: closeButton, open: openHere, up: up })
                // Every button has its fixed place, so none moves under the pointer.
                function marginOf(name) {
                    return shelf.buttonOrder.slice(shelf.buttonOrder.indexOf(name) + 1).reduce(
                        (sum, other) => sum + (buttons[other].mode === "never" ? 0 : buttons[other].width + 6), 6);
                }
                readonly property int used: Math.max(0, ...shelf.buttonOrder.map(
                    name => buttons[name].visible ? marginOf(name) + buttons[name].width : 0))
                Kirigami.Icon {
                    id: icon
                    anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                    width: 26; height: 26
                    source: tile.model.decoration
                }
                Text {
                    anchors { left: icon.right; leftMargin: 10; right: parent.right; rightMargin: bar.used + 8; verticalCenter: parent.verticalCenter }
                    text: tile.model.display || ""
                    textFormat: Text.PlainText
                    color: Kirigami.Theme.textColor
                    style: Text.Outline     // readable on any wallpaper
                    styleColor: Qt.alpha(Kirigami.Theme.backgroundColor, 0.5)
                    font: Kirigami.Theme.defaultFont
                    elide: Text.ElideRight
                }
                TileButton {
                    id: closeButton
                    anchors { right: parent.right; rightMargin: bar.marginOf("close"); verticalCenter: parent.verticalCenter }
                    mode: shelf.closeButton
                    visible: shelf.shown(mode, tile.pointed)
                    icon.name: "window-close"
                    hint: shelf.tr("Close", "Schließen")
                    onClicked: shelf.close(tile.index)
                }
                TileButton {
                    id: openHere
                    anchors { right: parent.right; rightMargin: bar.marginOf("open"); verticalCenter: parent.verticalCenter }
                    mode: shelf.openButton
                    visible: shelf.shown(mode, tile.pointed)
                    icon.name: "view-fullscreen"
                    hint: shelf.tr("Open here", "Hier öffnen")
                    onClicked: shelf.open(tile.index)
                }
                TileButton {
                    id: up
                    anchors { right: parent.right; rightMargin: bar.marginOf("up"); verticalCenter: parent.verticalCenter }
                    mode: shelf.upButton
                    visible: shelf.shown(mode, tile.pointed)
                    icon.name: shelf.mainIcon
                    hint: shelf.tr("Send to main monitor", "Auf den Hauptmonitor")
                    onClicked: shelf.fetch(tile.index)
                }
            }
        }
    }
}
