/*
 * Window Bay - KWin script (Plasma 6, Wayland)
 *
 * The shelf monitor has two modes:
 *   1. one maximized window ("front")
 *   2. the shelf: the desktop with live previews of all parked windows
 *
 * There is no mode variable. A parked window is simply a minimized window on
 * the shelf monitor; the previews are drawn by the desktop layout in layout/,
 * which becomes visible as soon as no window is open there.
 */
import QtCore
import QtQuick
import org.kde.kwin as KWinComponents

Item {
    id: root

    readonly property var ws: KWinComponents.Workspace
    property string shelfName: ""   // empty: the last monitor
    property string mainName: ""    // empty: the monitor the window came from
    property string rightClick: "none"  // with Meta: "shelf", "full" or "none"
    property string leftClick: "none"
    property bool restorePlaces: true
    property bool minimizeDown: false   // windows minimized on another monitor go to the shelf
    property var sunk: ({})             // ids of the windows that did
    property bool loggingIn: false      // the script started together with the session
    property var remembered: []         // places from before, not yet given back
    property var early: []              // windows that opened before both monitors were there
    property double restoredAt: 0
    property var restoredApps: ({})     // program -> when one of its windows was last put back
    property double byHandAt: 0         // the user was at a panel or in a launcher
    property double holdUntil: 0        // do not save right after windows closed: maybe a logout
    property bool debug: false
    function loadConfig() {
        shelfName = String(KWin.readConfig("ShelfOutput", "") || "");
        mainName = String(KWin.readConfig("MainOutput", "") || "");
        rightClick = String(KWin.readConfig("RightClick", "none"));
        leftClick = String(KWin.readConfig("LeftClick", "none"));
        restorePlaces = String(KWin.readConfig("RestorePlaces", true)) !== "false";
        minimizeDown = String(KWin.readConfig("MinimizeDown", false)) === "true";
        debug = String(KWin.readConfig("Debug", false)) === "true";
    }

    property var lastFront: null    // window that toggling brings back
    property var pending: []        // windows waiting to become the front window
    property var parking: []        // windows on their way to the shelf
    property var travelling: []     // windows changing monitor and size while hidden
    property double fetchUntil: 0   // the next window marked by the layout goes to the main monitor
    property double quietUntil: 0   // ignore window moves caused by monitor hotplug
    property var hooked: ({})
    property var origin: ({})       // window id -> monitor it came from
    property bool marking: false

    function log(m) { if (debug) console.info("[windowbay] " + m); }

    // ---- helpers --------------------------------------------------------
    function shelfScreen() {
        if (shelfName) return ws.screens.find(s => s.name === shelfName) || null;
        return ws.screens.length > 1 ? ws.screens[ws.screens.length - 1] : null;
    }
    function mainScreen(w) {
        const shelf = shelfScreen(), others = ws.screens.filter(s => s !== shelf);
        const wanted = mainName || origin[String(w.internalId)];
        return others.find(s => s.name === wanted) || others[0] || null;
    }
    // Without both monitors KWin piles all windows onto one: do nothing then.
    function ready() {
        return ws.screens.length > 1 && !!shelfScreen() && Date.now() >= quietUntil;
    }
    function onDesktop(w) {
        return w.onAllDesktops || w.desktops.some(d => d.id === ws.currentDesktop.id);
    }
    function onShelf(w) {
        const s = shelfScreen();
        return !!s && !!w.output && w.output.name === s.name && onDesktop(w);
    }
    // Windows we manage; dialogs and helper windows are left alone.
    function managed(w) {
        return !!w && !w.deleted && w.normalWindow && !w.transient
            && !w.skipTaskbar && !w.specialWindow && !plasmaDialog(w)
            && !(spectacle(w) && w.fullScreen);
    }
    // Screenshots: Spectacle covers every monitor with a fullscreen window to select
    // the area, then shows the result. Neither may push the open window away.
    function spectacle(w) { return /spectacle$/.test(String(w.resourceClass)); }
    // Maximized on the shelf monitor once, Spectacle would open like that everywhere.
    // KWin puts it into the corner then, and its size is only known afterwards.
    function unmaximize(w) {
        const center = () => {
            w.maximizedChanged.disconnect(center);
            const g = w.frameGeometry, a = ws.clientArea(KWinComponents.Workspace.PlacementArea, w);
            // Otherwise a tiling script has already given it a place.
            if (g.x !== a.x || g.y !== a.y || g.width >= a.width || g.height >= a.height) return;
            w.frameGeometry = { x: a.x + Math.max(0, (a.width - g.width) / 2), y: a.y + Math.max(0, (a.height - g.height) / 2), width: g.width, height: g.height };
        };
        w.maximizedChanged.connect(center);
        w.setMaximize(false, false);
    }
    // Many programs remember that they were maximized and open like that again, on any
    // monitor. If that comes from the shelf monitor, they open in normal size elsewhere,
    // so that a tiling script can arrange them. Maximized elsewhere by the user: kept.
    function lastBelow(w) {
        const app = String(w.resourceClass), shelf = shelfScreen();
        if (ws.windows.some(o => o.normalWindow && !o.deleted && String(o.resourceClass) === app && o.output === shelf)) return true;
        const closed = JSON.parse(store.closed);
        if (app in closed) return closed[app];
        return JSON.parse(store.windows).some(r => r.app === app && r.output === shelf.name);
    }
    function openNormal(w) {
        if (!ready() || !managed(w) || spectacle(w) || w.fullScreen || !isMaximized(w) || !lastBelow(w)) return;
        log("normal size: " + w.caption);
        // Later, once Krohnkite knows the window as well: otherwise it misses the change
        // and takes the window for maximized from then on.
        Qt.callLater(() => { if (managed(w) && isMaximized(w)) unmaximize(w); });
    }
    // Some programs maximize themselves only after opening, and right after logging in
    // the monitors may not be ready yet. So new windows are watched for a while.
    property var fresh: []          // { window, until }
    Timer {
        interval: 100
        repeat: true
        running: root.fresh.length > 0
        onTriggered: {
            root.fresh = root.fresh.filter(f => f.window && !f.window.deleted && Date.now() < f.until);
            root.fresh.forEach(f => {
                const w = f.window;
                if (w.minimized || !w.output || w.output === root.shelfScreen() || root.travelling.some(t => t.window === w)) return;
                root.openNormal(w);
            });
        }
    }
    // Below: true. Maximized elsewhere: the user wants that, false. Otherwise it stays as
    // it was, because the program may still remember the size from the shelf monitor.
    // Closed windows are already marked as deleted, so managed() does not work here.
    function rememberSize(windows) {
        const shelf = shelfScreen();
        if (!shelf || ws.screens.length < 2) return;
        const closed = JSON.parse(store.closed);
        const list = windows.filter(w => String(w.resourceClass) && w.normalWindow && !w.transient && w.output && !spectacle(w) && !plasmaDialog(w));
        list.forEach(w => { if (w.output !== shelf && isMaximized(w) && !fresh.some(f => f.window === w)) closed[String(w.resourceClass)] = false; });
        list.forEach(w => { if (w.output === shelf) closed[String(w.resourceClass)] = true; });
        const text = JSON.stringify(closed);
        if (text === store.closed) return;
        store.closed = text;
        store.sync();
    }
    // Settings of the desktop and of widgets: meant to be small, not maximized.
    function plasmaDialog(w) { return /plasmashell$/.test(String(w.resourceClass)); }
    // Plasma remembers their size, also one that filled the whole monitor.
    function shrinkDialog(w) {
        const g = w.frameGeometry, s = w.output && w.output.geometry;
        if (!s || !w.normalWindow || g.width < s.width * 0.95 || g.height < s.height * 0.9) return;
        w.setMaximize(false, false);
        const width = Math.min(900, s.width * 0.8), height = Math.min(700, s.height * 0.85);
        w.frameGeometry = { x: s.x + (s.width - width) / 2, y: s.y + (s.height - height) / 2, width: width, height: height };
    }
    function parked() {
        return ws.windows.filter(w => managed(w) && onShelf(w) && w.minimized);
    }
    function cursorOnShelf() {
        const s = shelfScreen(), p = ws.cursorPos;
        if (!s) return false;
        const g = s.geometry;
        return p.x >= g.x && p.x < g.x + g.width && p.y >= g.y && p.y < g.y + g.height;
    }
    function isMaximized(w) { return w.maximizeMode === 3; }

    // ---- animation ------------------------------------------------------
    // Tells the effect in effect/ what comes next, so that it can show one
    // flight instead of a move followed by minimizing. See its main.js.
    readonly property double markPark: 0.9871
    readonly property double markGo: 0.9873
    readonly property double markRestore: 0.9875
    function announce(w, mark) {
        if (!w) return;
        const opacity = w.opacity;
        marking = true;
        w.opacity = mark;
        w.opacity = opacity;
        marking = false;
    }
    // Some window is about to be restored. Which one carries the signal does not matter.
    function announceRestore() {
        announcedUntil = Date.now() + 400;
        announce(ws.windows.find(w => w.desktopWindow) || ws.windows[0], markRestore);
    }
    property double announcedUntil: 0
    property double ownUntil: 0     // the panel button was used, which may be on the main monitor
    property bool hiding: false     // minimized by this script, not by the user
    function hide(w) { hiding = true; w.minimized = true; hiding = false; }
    // The user minimized a window elsewhere. It has to be visible to move, which
    // happens before the next picture is drawn.
    function sink(w) {
        if (!minimizeDown || !ready() || !managed(w) || !w.minimized || onShelf(w) || !onDesktop(w) || travelling.some(t => t.window === w)) return;
        sunk[String(w.internalId)] = true;
        hiding = true;
        w.minimized = false;
        hiding = false;
        park(w);
    }
    function minimize(w) {
        announce(w, markPark);
        hide(w);
    }
    // A window restored from a task bar comes with KWin's own animation, which has
    // already started. A flight of the previous window at the same time looks messy,
    // so that one stays below until it is covered and then goes unnoticed.
    property var covered: []
    function cover(w) {
        if (covered.indexOf(w) < 0) covered.push(w);
        coverTimer.interval = animationTime() + 150;
        coverTimer.restart();
    }
    function hideCovered() {
        coverTimer.stop();
        const list = covered.filter(w => managed(w) && onShelf(w) && !w.minimized && w !== lastFront);
        covered = [];
        list.forEach(w => hide(w));
    }
    // How long KWin's animation takes: only read, never written.
    Settings {
        id: lamp
        location: StandardPaths.writableLocation(StandardPaths.ConfigLocation) + "/kwinrc"
        category: "Effect-magiclamp"
    }
    Settings {
        id: speed
        location: StandardPaths.writableLocation(StandardPaths.ConfigLocation) + "/kdeglobals"
        category: "KDE"
    }
    function animationTime() {
        lamp.sync();
        speed.sync();
        const factor = parseFloat(speed.value("AnimationDurationFactor", 1));
        return Math.min(10000, (Number(lamp.value("AnimationDuration", 0)) || 250) * (factor >= 0 ? factor : 1));
    }
    Timer {
        id: coverTimer
        onTriggered: root.hideCovered()
    }

    // ---- modes ----------------------------------------------------------
    function makeFront(w, fromTaskBar) {
        if (!ready() || !managed(w) || w.minimized || !onShelf(w)) return;
        log("front: " + w.caption);
        lastFront = w;
        covered = covered.filter(o => o !== w);
        delete sunk[String(w.internalId)];
        const keep = allBehind(w);
        ws.windows.forEach(o => {
            if (o === w || keep.indexOf(o) >= 0 || !managed(o) || !onShelf(o) || o.minimized) return;
            if (fromTaskBar || covered.indexOf(o) >= 0) cover(o); else minimize(o);
        });
        if (w.maximizable && !w.fullScreen && !isMaximized(w)) w.setMaximize(true, true);
        releaseAbove(w);
        ws.raiseWindow(w);
        // By touch the pointer is elsewhere: keep the keyboard focus there.
        if (cursorOnShelf()) ws.activeWindow = w;
    }

    // Krohnkite keeps floating windows above others, and it treats every window
    // on an ignored monitor as floating. That would cover an auto-hiding panel.
    function releaseAbove(w) {
        if (w.keepAbove && managed(w) && onShelf(w)) w.keepAbove = false;
    }

    // The layout only tells KWin where the tiles are when it is asked to. The answer
    // takes a few milliseconds.
    KWinComponents.DBusCall {
        id: askForTiles
        service: "org.kde.kglobalaccel"; path: "/component/kwin"
        dbusInterface: "org.kde.kglobalaccel.Component"; method: "invokeShortcut"
        arguments: ["WindowBayTiles"]
    }
    property var waiting: []        // what to do once the tiles are known
    function withTiles(action) {
        askForTiles.call();
        waiting.push(action);
        tilesTimer.restart();
    }
    Timer {
        id: tilesTimer
        interval: 50
        onTriggered: {
            const list = root.waiting;
            root.waiting = [];
            list.forEach(action => action());
        }
    }

    function toggleMode() {
        ownUntil = Date.now() + 450;
        withTiles(toggleNow);
    }
    function toggleNow() {
        hideCovered();
        const open = ws.windows.filter(w => managed(w) && onShelf(w) && !w.minimized);
        if (open.length > 0) {
            if (open.indexOf(lastFront) < 0) lastFront = open[open.length - 1];
            open.forEach(w => minimize(w));
        } else {
            const list = parked();
            if (list.length > 0) announceRestore();
            if (list.length > 0) {
                const w = list.indexOf(lastFront) >= 0 ? lastFront : list[0];
                hiding = true;
                allBehind(w).reverse().forEach(o => { if (list.indexOf(o) >= 0) o.minimized = false; });
                hiding = false;
                w.minimized = false;
            }
        }
    }

    // ---- moving between monitors ----------------------------------------
    function park(w) {
        log("park: " + w.caption);
        askForTiles.call();
        // Minimize only once the window has arrived: minimizing right away makes
        // it stay on the old monitor. Until then keep it behind the front window.
        const front = ws.stackingOrder.filter(o => managed(o) && onShelf(o) && !o.minimized).pop();
        origin[String(w.internalId)] = w.output.name;
        announce(w, markPark);
        parking.push({ window: w, until: Date.now() + 500 });
        ws.sendClientToScreen(w, shelfScreen());
        if (front) ws.raiseWindow(front);
        parkTimer.restart();
    }
    function within(w, s) {
        const g = w.frameGeometry;
        if (!s || !w.output || w.output.name !== s.name) return false;
        const x = g.x + g.width / 2, y = g.y + g.height / 2, r = s.geometry;
        return x >= r.x && x < r.x + r.width && y >= r.y && y < r.y + r.height;
    }
    Timer {
        id: parkTimer
        interval: 20
        repeat: true
        onTriggered: {
            const list = root.parking;
            root.parking = list.filter(p => {
                const w = p.window;
                if (!w || w.deleted) return false;
                if (root.within(w, root.shelfScreen())) {
                    root.hide(w);
                    // Done now, so that opening it later is a single movement as well.
                    if (w.maximizable && !w.fullScreen && !root.isMaximized(w)) w.setMaximize(true, true);
                    return false;
                }
                return Date.now() < p.until;
            });
            if (root.parking.length === 0) stop();
        }
    }

    // Moves a window to another monitor and changes its size while it is hidden.
    // Meanwhile the effect keeps showing its picture, which then flies over once.
    function travel(w, screen, maximize) {
        if (!screen || travelling.some(t => t.window === w)) return;
        announce(w, markGo);
        const max = maximize && w.maximizable;
        travelling.push({ window: w, screen: screen, maximize: max, until: Date.now() + 350 });
        hide(w);
        if (w.fullScreen) w.fullScreen = false;
        if (!max) w.setMaximize(false, false);
        ws.sendClientToScreen(w, screen);
        if (max) w.setMaximize(true, true);
        travelTimer.restart();
    }
    Timer {
        id: travelTimer
        interval: 16
        repeat: true
        onTriggered: {
            const landed = [];
            root.travelling = root.travelling.filter(t => {
                const w = t.window;
                if (!w || w.deleted) return false;
                const ready = root.within(w, t.screen) && root.isMaximized(w) === t.maximize;
                if (!ready && Date.now() < t.until) return true;
                landed.push(w);
                return false;
            });
            if (root.travelling.length === 0) stop();
            landed.forEach(w => {
                w.minimized = false;
                if (root.onShelf(w)) root.makeFront(w); else root.ws.activeWindow = w;
            });
        }
    }

    function sendUp(w) {
        log("up: " + w.caption);
        delete sunk[String(w.internalId)];
        travel(w, mainScreen(w), false);
    }

    // ---- mouse ----------------------------------------------------------
    // Scripts cannot see mouse buttons, so window signals stand in for them.

    // Meta + right click: KWin's window action "Decrease opacity" is bound to it
    // (see README) and only used as a signal.
    // Meta + left click: Meta + left button starts moving a window at once, so a
    // click is a move that ends quickly and without the pointer having moved.
    function click(w, action) {
        if (action === "shelf") toShelf(w);
        else if (action === "full") toOtherScreen(w);
    }

    // "shelf": always to the shelf.
    function toShelf(w) {
        if (!ready() || !managed(w) || w.minimized) return;
        if (!onShelf(w)) { park(w); return; }
        lastFront = w;
        withTiles(() => { if (managed(w) && onShelf(w) && !w.minimized) { parkBehind(w); minimize(w); } });
    }

    // "full": maximized on the shelf monitor, or back up again.
    function toOtherScreen(w) {
        if (!ready() || !managed(w) || w.minimized) return;
        log("click: " + w.caption);
        if (onShelf(w)) { sendUp(w); return; }
        origin[String(w.internalId)] = w.output.name;
        travel(w, shelfScreen(), true);
    }
    function onTitlebar(w, p) {
        // A long press there starts a move, too.
        return p.y >= w.frameGeometry.y && p.y < w.clientGeometry.y;
    }
    property var clicked: null
    Timer {
        id: clickTimer      // lets Krohnkite finish handling the move first
        interval: 80
        onTriggered: { const w = root.clicked; root.clicked = null; if (w) root.click(w, root.leftClick); }
    }

    function parkOrFetch() {
        const w = ws.activeWindow;
        if (!ready() || !managed(w)) return;
        if (onShelf(w)) sendUp(w); else park(w);
    }

    // ---- task bar of the main monitor -------------------------------------
    // A click there on a window that is down here brings it up, if its program never
    // opens a second window. The layout knows which ones that are (SingleWindows.qml).
    Settings {
        id: singles
        location: StandardPaths.writableLocation(StandardPaths.ConfigLocation) + "/windowbay-programs.ini"
    }
    function isSingle(w) {
        singles.sync();     // reads what the layout wrote
        return String(singles.value("windows", "")).includes(String(w.internalId).replace(/[{}]/g, ""));
    }
    function contains(g, p) { return p.x >= g.x && p.x < g.x + g.width && p.y >= g.y && p.y < g.y + g.height; }
    // Panels, and what opens from them.
    function plasmaPart(w) { return !!w && !w.normalWindow && !w.desktopWindow && /(plasmashell|krunner)$/.test(String(w.resourceClass)); }
    function onMainPanel() {
        return !cursorOnShelf() && ws.windows.some(w => plasmaPart(w) && !w.deleted && !w.minimized && contains(w.frameGeometry, ws.cursorPos));
    }
    function clickedAbove(w) {
        return ready() && !hiding && Date.now() > ownUntil && managed(w) && onShelf(w) && !travelling.some(t => t.window === w) && onMainPanel()
            && (sunk[String(w.internalId)] === true || isSingle(w));
    }
    property var active: null       // last window with the focus, also if it is gone by now
    property var parts: null        // geometry of the active window, if it is a part of Plasma
    function activated(w) {
        const before = active, part = parts;
        active = w;
        parts = plasmaPart(w) ? Object.assign({}, { x: w.x, y: w.y, width: w.width, height: w.height }) : null;
        // The window behind takes over, or was picked in the task bar.
        const top = lastFront;
        if (top !== w && allBehind(top).indexOf(w) >= 0) {
            Qt.callLater(() => { if (ws.activeWindow === w) makeFront(w, true); });
            if (top.deleted || top.minimized) return;
        }
        if (!clickedAbove(w) || w.minimized) return;
        // The focus also comes here by itself when the window that had it goes away.
        let gone = false;
        try { gone = !!before && (before.deleted || before.minimized); } catch (e) { gone = true; }
        if (part ? !contains(part, ws.cursorPos) : gone) return;
        Qt.callLater(sendUp, w);
    }

    // ---- where programs open -------------------------------------------------
    // KWin opens windows on the monitor with the pointer, which may have moved on by
    // then. The layout reports when a program is started (Launches.qml): what counts
    // is the panel, start menu or KRunner that was used at that moment.
    property var launches: []       // { app, output, until }
    property var closedPart: null   // start menu or KRunner that just closed
    function partUsed(w) { return plasmaPart(w) && (w === active || contains(w.frameGeometry, ws.cursorPos)); }
    function launched() {
        singles.sync();
        const app = String(singles.value("launched", ""));
        const part = ws.windows.find(w => plasmaPart(w) && !w.deleted && !w.minimized && w.output && contains(w.frameGeometry, ws.cursorPos));
        const output = part ? part.output.name : closedPart && Date.now() - closedPart.time < 1000 ? closedPart.output : "";
        log("launch: " + app + " from " + (output || "elsewhere"));
        if (!app || !output) return;
        launches.push({ app: app, output: output, until: Date.now() + 30000 });
        // A fast program may have been quicker than the report.
        const early = opened.filter(o => Date.now() - o.time < 1500 && isApp(o.window, app)).pop();
        if (early) {
            delete behind[String(early.window.internalId)];
            openAtPanel(early.window);
        }
    }
    property var opened: []         // { window, time }, the last few
    function plain(name) { return String(name).toLowerCase().replace(/^.*[\/:]/, "").replace(/\.desktop$/, ""); }
    function isApp(w, app) { return [w.desktopFileName, w.resourceClass, w.resourceName].some(name => plain(name) === plain(app)); }
    // Returns whether the window was started from there.
    function openAtPanel(w) {
        launches = launches.filter(l => Date.now() < l.until);
        if (launches.length === 0 || !managed(w) || spectacle(w) || !ready()) return false;
        // Some programs call their windows differently: then the first one that was not running yet.
        const known = ws.windows.some(o => o !== w && o.resourceClass === w.resourceClass);
        const launch = launches.find(l => isApp(w, l.app)) || (known ? null : launches[0]);
        const screen = launch && ws.screens.find(s => s.name === launch.output);
        if (!screen) return false;
        launch.until = Math.min(launch.until, Date.now() + 3000);   // a splash screen may come first
        if (screen !== shelfScreen()) openNormal(w);
        if (w.output === screen) return true;
        log("open at panel: " + w.caption + " on " + screen.name);
        ws.sendClientToScreen(w, screen);
        return true;
    }

    // ---- windows behind -------------------------------------------------
    // When a window opens on top of another one, e.g. a picture opened in the file
    // manager, that one stays open behind it and is there again when it is closed.
    property var behind: ({})       // window id -> window it opened on top of
    function openedOnTop(w) {
        if (!ready() || !managed(w)) return;
        const below = ws.stackingOrder.filter(o => o !== w && managed(o) && !spectacle(o) && onShelf(o) && !o.minimized).pop();
        if (below) behind[String(w.internalId)] = below;
    }
    // All windows behind this one, the nearest first.
    function allBehind(w) {
        const list = [];
        for (let o = w && behind[String(w.internalId)]; o && list.indexOf(o) < 0; o = behind[String(o.internalId)]) list.push(o);
        return list;
    }
    // Closed or moved away: what was on top of it now has the next one behind it.
    function leave(w) {
        const id = String(w.internalId), below = behind[id];
        delete behind[id];
        for (const other in behind) {
            if (behind[other] !== w) continue;
            if (below) behind[other] = below; else delete behind[other];
        }
    }
    // The shelf is wanted, not the window behind.
    function parkBehind(w) {
        allBehind(w).forEach(o => { if (managed(o) && onShelf(o) && !o.minimized) minimize(o); });
    }

    // ---- places ---------------------------------------------------------
    // KWin opens windows on the active monitor, which after logging in is often
    // not the one they were on. So their places are written down all the time.
    Settings {
        id: store
        location: StandardPaths.writableLocation(StandardPaths.ConfigLocation) + "/windowbay-places.ini"
        property string windows: "[]"
        property string closed: "{}"    // program -> whether its size comes from the shelf monitor
    }
    function savePlaces() {
        // Not while logging out, or without both monitors.
        if (Date.now() < holdUntil || !ready()) return;
        rememberSize(ws.windows.filter(w => managed(w)));
        // While logging in, programs with windows still on their way keep their old places.
        // Everything else is saved already, so that a restart soon after finds it.
        const unsettled = !loggingIn ? [] : early.map(w => String(w.resourceClass)).concat(remembered
            .filter(r => Date.now() - (restoredApps[r.app] || 0) < 15000).map(r => r.app));
        const now = ws.windows.filter(w => managed(w) && w.output && String(w.resourceClass) && unsettled.indexOf(String(w.resourceClass)) < 0).map(w => ({
            app: String(w.resourceClass), title: String(w.caption), output: w.output.name,
            hidden: w.minimized, desktop: w.desktops.length ? w.desktops[0].id : "" }));
        // Programs that are not running keep their last places.
        const old = JSON.parse(store.windows).filter(r => r.app && !now.some(n => n.app === r.app));
        const text = JSON.stringify(old.concat(now).slice(-200));
        if (text === store.windows) return;
        store.windows = text;
        store.sync();
    }
    Timer {
        interval: 3000
        repeat: true
        running: true
        onTriggered: root.savePlaces()
    }
    // Puts a window that just opened back to where its program had it. That happens
    // the moment it opens, or as soon as both monitors are there. Programs the user
    // starts meanwhile are left alone, so nobody has to wait for the login to end.
    function restore(w) {
        if (!restorePlaces || !loggingIn || !managed(w)) return false;
        if (Date.now() - byHandAt < 8000) { log("started by hand: " + w.caption); return false; }
        if (!ready()) { if (early.indexOf(w) < 0) early.push(w); return true; }
        const app = String(w.resourceClass);
        let i = remembered.findIndex(r => r.app === app && r.title === String(w.caption));
        if (i < 0) i = remembered.findIndex(r => r.app === app);
        if (i < 0) return false;
        const place = remembered.splice(i, 1)[0];
        restoredAt = Date.now();
        restoredApps[app] = restoredAt;
        const screen = ws.screens.find(s => s.name === place.output);
        if (!screen) return false;
        log("restore: " + w.caption + " on " + place.output + (place.hidden ? ", hidden" : ""));
        const desktop = ws.desktops.find(d => d.id === place.desktop);
        if (desktop) w.desktops = [desktop];
        if (screen === shelfScreen() && place.hidden) {
            if (onShelf(w)) minimize(w); else park(w);
        } else {
            if (screen !== shelfScreen()) openNormal(w);
            if (w.output !== screen) ws.sendClientToScreen(w, screen);
            if (place.hidden) hide(w);
            else if (screen === shelfScreen()) queueFront(w);
        }
        return true;
    }

    Timer {
        interval: 100
        repeat: true
        running: root.loggingIn
        onTriggered: {
            if (root.onMainPanel() && root.moved) root.byHandAt = Date.now();
            if (root.early.length > 0 && root.ready()) {
                const list = root.early;
                root.early = [];
                list.forEach(w => { if (root.managed(w) && !root.restore(w) && root.onShelf(w)) root.queueFront(w); });
            }
            // Everything is back, or the rest does not start by itself.
            if (root.remembered.length === 0 || Date.now() - root.restoredAt > 90000) {
                root.log("login done");
                root.loggingIn = false;
            }
        }
    }
    property bool moved: false      // the pointer, since the start
    Connections {
        target: root.ws
        enabled: root.loggingIn
        function onCursorPosChanged() { root.moved = true; }
    }

    // ---- window events --------------------------------------------------
    // Delayed, so a monitor change can cancel the moves it caused.
    function queueFront(w) {
        if (parking.some(p => p.window === w)) return;
        if (pending.indexOf(w) < 0) pending.push(w);
        askForTiles.call();
        pendingTimer.restart();
    }
    Timer {
        id: pendingTimer
        interval: 150
        onTriggered: {
            const list = root.pending;
            root.pending = [];
            list.forEach(w => { if (root.managed(w) && !w.move) root.makeFront(w); });
        }
    }

    function hook(w) {
        const id = String(w.internalId);
        if (hooked[id]) return;
        const links = [];
        hooked[id] = links;
        const on = (signal, handler) => { signal.connect(handler); links.push([signal, handler]); };
        let opacity = w.opacity;
        on(w.opacityChanged, () => {
            if (marking) return;
            if (w.opacity >= opacity) { opacity = w.opacity; return; }
            if (rightClick === "none") { opacity = w.opacity; return; }
            w.opacity = opacity;
            Qt.callLater(click, w, rightClick);
        });
        on(w.keepAboveChanged, () => {
            // The layout points out the window to fetch this way.
            if (w.keepAbove && w.minimized && Date.now() < fetchUntil && managed(w) && onShelf(w)) {
                fetchUntil = 0;
                w.keepAbove = false;
                Qt.callLater(sendUp, w);
            } else {
                aboveTimer.restart();
            }
        });
        on(w.outputChanged, () => {
            const s = shelfScreen();
            if (ready() && w.output && w.output.name !== s.name) leave(w);
            if (!w.minimized && onShelf(w)) queueFront(w);
        });
        on(w.minimizedChanged, () => {
            if (hiding) return;
            if (w.minimized && !loggingIn && !onShelf(w)) { Qt.callLater(sink, w); return; }
            if (clickedAbove(w)) { Qt.callLater(sendUp, w); return; }
            if (w.minimized && w === lastFront) hideCovered();
            if (w.minimized && onShelf(w)) parkBehind(w);
            if (w.minimized || !onShelf(w) || travelling.some(t => t.window === w)) return;
            const fromTaskBar = Date.now() > announcedUntil;
            Qt.callLater(() => makeFront(w, fromTaskBar));
        });
        let press = null;
        on(w.interactiveMoveResizeStarted, () => {
            const p = ws.cursorPos;
            press = w.resize || onTitlebar(w, p) ? null : { x: p.x, y: p.y, time: Date.now() };
        });
        on(w.interactiveMoveResizeFinished, () => {
            const p = ws.cursorPos, start = press;
            press = null;
            if (leftClick !== "none" && start && Date.now() - start.time < 300
                && Math.abs(p.x - start.x) < 4 && Math.abs(p.y - start.y) < 4) {
                clicked = w;
                clickTimer.restart();
            } else if (onShelf(w)) {
                queueFront(w);      // dropped on the shelf monitor
            }
        });
        on(w.maximizedChanged, () => {
            if (managed(w) && !spectacle(w) && !w.minimized && onShelf(w) && !isMaximized(w)) queueFront(w);
        });
    }
    // Delayed, so it does not interfere while Krohnkite is still arranging.
    Timer {
        id: aboveTimer
        interval: 100
        onTriggered: root.ws.windows.forEach(w => root.releaseAbove(w))
    }
    // KWin keeps the handlers alive after unloading the script.
    Component.onDestruction: {
        for (const id in hooked)
            hooked[id].forEach(l => { try { l[0].disconnect(l[1]); } catch (e) { /* window is gone */ } });
    }

    Connections {
        target: root.ws
        function onWindowAdded(w) {
            if (!w) return;
            root.hook(w);
            if (root.managed(w)) root.fresh = root.fresh.concat({ window: w, until: Date.now() + (root.loggingIn ? 15000 : 5000) });
            // Start menu or KRunner: what opens next was started by hand.
            if (root.loggingIn && root.plasmaPart(w) && (w.appletPopup || w.popupWindow || /krunner$/.test(String(w.resourceClass)))
                && !w.notification && !w.criticalNotification && !w.onScreenDisplay && !w.tooltip) root.byHandAt = Date.now();
            if (root.plasmaDialog(w) && root.onShelf(w)) root.shrinkDialog(w);
            if (root.spectacle(w) && !w.fullScreen && root.isMaximized(w)) root.unmaximize(w);
            if (root.restore(w)) return;
            root.opened = root.opened.slice(-4).concat({ window: w, time: Date.now() });
            const fromPanel = root.openAtPanel(w);
            if (root.onShelf(w) && !root.spectacle(w)) {
                if (!fromPanel) root.openedOnTop(w);
                root.queueFront(w);
            } else if (!fromPanel) {
                root.openNormal(w);
            }
        }
        function onWindowActivated(w) {
            if (!w) return;
            root.activated(w);
            // Back to the previous window before it was hidden.
            if (root.covered.indexOf(w) >= 0) Qt.callLater(() => {
                if (root.covered.indexOf(w) >= 0 && root.ws.activeWindow === w && root.lastFront && !root.lastFront.minimized) root.makeFront(w, true);
            });
        }
        function onWindowRemoved(w) {
            if (!w) return;
            root.rememberSize([w]);
            root.fresh = root.fresh.filter(f => f.window !== w);
            if (root.partUsed(w) && w.output) root.closedPart = { output: w.output.name, time: Date.now() };
            root.early = root.early.filter(o => o !== w);
            if (w.normalWindow) root.holdUntil = Date.now() + 20000;
            delete root.hooked[String(w.internalId)];
            delete root.origin[String(w.internalId)];
            delete root.sunk[String(w.internalId)];
            root.pending = root.pending.filter(o => o !== w);
            root.parking = root.parking.filter(p => p.window !== w);
            root.covered = root.covered.filter(o => o !== w);
            root.opened = root.opened.filter(o => o.window !== w);
            if (root.clicked === w) root.clicked = null;
            root.travelling = root.travelling.filter(t => t.window !== w);
            root.leave(w);
            if (root.lastFront === w) root.lastFront = null;
        }
        function onScreensChanged() {
            root.log("screens changed");
            root.quietUntil = Date.now() + (root.loggingIn ? 600 : 3000);
            root.pending = [];
        }
    }

    KWinComponents.ShortcutHandler {
        name: "WindowBayPark"
        text: "Window Bay: Park window / bring it back"
        sequence: "Meta+Y"
        onActivated: root.parkOrFetch()
    }
    // Triggered by the panel button, no key by default.
    KWinComponents.ShortcutHandler {
        name: "WindowBayToggle"
        text: "Window Bay: Switch between window and shelf"
        onActivated: root.toggleMode()
    }

    // Used by the desktop layout before it restores a window.
    KWinComponents.ShortcutHandler {
        name: "WindowBayOpen"
        text: "Window Bay: Announce that a window is restored (internal)"
        onActivated: root.announceRestore()
    }
    KWinComponents.ShortcutHandler {
        name: "WindowBayFetch"
        text: "Window Bay: Fetch the window marked by the layout (internal)"
        onActivated: root.fetchUntil = Date.now() + 1500
    }

    KWinComponents.ShortcutHandler {
        name: "WindowBayTiles"
        text: "Window Bay: Ask the layout where the tiles are (internal)"
    }
    KWinComponents.ShortcutHandler {
        name: "WindowBayLaunch"
        text: "Window Bay: A program is being started (internal)"
        onActivated: root.launched()
    }

    Connections {
        target: KWinComponents.Options
        function onConfigChanged() { root.loadConfig(); }
    }

    Component.onCompleted: {
        loadConfig();
        if (!ws.windows.some(w => w.normalWindow)) {
            restoredAt = Date.now();
            store.sync();
            remembered = JSON.parse(String(store.value("windows", "[]")));
            log("logging in, places known: " + remembered.length);
            loggingIn = true;
        }
        ws.windows.forEach(w => hook(w));
        active = ws.activeWindow;
        const open = ws.stackingOrder.filter(w => managed(w) && onShelf(w) && !w.minimized);
        if (open.length > 0) queueFront(open[open.length - 1]);
        log("loaded on " + (shelfScreen() ? shelfScreen().name : "no monitor"));
    }
}
