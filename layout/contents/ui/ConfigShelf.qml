// Settings page "Window Bay" in the "Desktop and Wallpaper" window.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami
import org.kde.kquickcontrols as KQuickControls
import org.kde.taskmanager as TaskManager
import "programs.js" as Programs

KCM.SimpleKCM {
    id: page

    property alias cfg_tileOpacity: tileOpacity.value
    property alias cfg_previewOpacity: previewOpacity.value
    property alias cfg_previewRadius: previewRadius.value
    property alias cfg_tileRadius: tileRadius.value
    property alias cfg_tileWidth: tileWidth.value
    property alias cfg_wobble: wobble.checked
    property alias cfg_tileGap: tileGap.value
    property string cfg_align
    property string cfg_arrangement
    property string cfg_folderOpen
    property string cfg_folderView
    property string cfg_desktops
    property alias cfg_desktopSize: desktopSize.value
    property alias cfg_desktopOpacity: desktopOpacity.value
    property string cfg_desktopCount
    property alias cfg_minimizeDown: minimizeDown.checked
    property alias cfg_openAtPanel: openAtPanel.checked
    property alias cfg_taskbarFetch: taskbarFetch.checked
    property var cfg_taskbarPrograms: []
    property alias cfg_sideMargin: sideMargin.value
    property alias cfg_duration: duration.value
    property string cfg_metaRight
    property string cfg_metaLeft
    property string cfg_buttonOrder
    property string cfg_mediaButtons
    property string cfg_mediaPlace
    property string cfg_workspaceButtons
    property var cfg_hiddenWorkspaces: []
    Vivaldi { id: vivaldi }
    property string cfg_upButton
    property string cfg_openButton
    property string cfg_closeButton
    property string cfg_tileLeft
    property alias cfg_tileSplit: tileSplit.checked
    property string cfg_tileMiddle
    property string cfg_tileRight
    property string cfg_tileCtrlRight
    property string cfg_tileDrag
    property alias cfg_showCount: showCount.checked
    property alias cfg_countSize: countSize.value
    property string cfg_countCorner
    property string cfg_countColor
    property string cfg_shelfOutput
    property string cfg_mainOutput
    property alias cfg_restorePlaces: restorePlaces.checked
    property string cfg_folders
    property alias cfg_folderSize: folderSize.value

    function tr(en, de) { return Qt.locale().name.startsWith("de") ? de : en; }
    property var programs: []
    function listPrograms() {
        const role = TaskManager.AbstractTasksModel, found = {};
        for (let i = 0; i < running.count; i++) {
            const at = running.index(i, 0), app = String(running.data(at, role.AppId));
            if (app && !/plasmashell/.test(app) && running.data(at, role.IsWindow))
                found[app] = { app: app, name: String(running.data(at, role.AppName) || app), launcher: String(running.data(at, role.LauncherUrlWithoutIcon)),
                               canLaunch: running.data(at, role.CanLaunchNewInstance) };
        }
        programs = Object.values(found).sort((a, b) => a.name.localeCompare(b.name));
    }
    Component.onCompleted: listPrograms()
    function monitors(first) {
        return [{ text: first, value: "" }].concat(Qt.application.screens.map(
            s => ({ text: s.name + (s.model ? " (" + s.model + ")" : ""), value: s.name })));
    }

    onCfg_buttonOrderChanged: {     // "Defaults" was pressed, or loaded
        const shown = [];
        for (let i = 0; i < buttonModel.count; ++i) shown.push(buttonModel.get(i).name);
        if (shown.join(",") !== cfg_buttonOrder) buttonList.load();
    }

    readonly property var buttonModes: [
        { text: tr("Always visible", "Immer sichtbar"), value: "always" },
        { text: tr("While the mouse is on the tile", "Nur wenn die Maus auf der Kachel ist"), value: "hover" },
        { text: tr("Hidden", "Ausgeblendet"), value: "never" }]
    readonly property var windowActions: [
        { text: tr("Put on the shelf", "Ins Regal legen"), value: "shelf" },
        { text: tr("Maximize on the shelf monitor, or bring back", "Unten im Vollbild öffnen, oder zurückholen"), value: "full" },
        { text: tr("Nothing (KWin decides)", "Nichts (KWin entscheidet)"), value: "none" }]
    readonly property var tileActions: [
        { text: tr("Open here", "Hier öffnen"), value: "open" },
        { text: tr("Send to main monitor", "Auf den Hauptmonitor holen"), value: "fetch" },
        { text: tr("Show menu", "Menü zeigen"), value: "menu" },
        { text: tr("Close window", "Fenster schließen"), value: "close" },
        { text: tr("Nothing", "Nichts"), value: "none" }]

    component PercentSlider: RowLayout {
        property alias value: slider.value
        QQC2.Slider { id: slider; from: 0; to: 100; stepSize: 5; Layout.preferredWidth: Kirigami.Units.gridUnit * 14 }
        QQC2.Label { text: Math.round(slider.value) + " %"; Layout.minimumWidth: Kirigami.Units.gridUnit * 3 }
    }
    component Choice: QQC2.ComboBox {
        property string chosen
        signal picked(string name)
        textRole: "text"
        valueRole: "value"
        Layout.preferredWidth: Kirigami.Units.gridUnit * 18
        onActivated: picked(currentValue)
        Component.onCompleted: currentIndex = Math.max(0, indexOfValue(chosen))
        onChosenChanged: currentIndex = Math.max(0, indexOfValue(chosen))
    }

    header: QQC2.TabBar {
        id: tabs
        Repeater {
            model: [page.tr("Look", "Aussehen"), page.tr("Buttons", "Knöpfe"), page.tr("Mouse", "Maus"),
                    page.tr("Monitors", "Monitore"), page.tr("Counter", "Zähler"), page.tr("Folders", "Ordner"), page.tr("Desktops", "Arbeitsflächen")]
            QQC2.TabButton { required property string modelData; text: modelData }
        }
    }

    ColumnLayout {
        Kirigami.FormLayout {
            visible: tabs.currentIndex === 0
            Layout.fillWidth: true
            PercentSlider { id: tileOpacity; Kirigami.FormData.label: page.tr("Tile background:", "Kachel-Hintergrund:") }
            PercentSlider { id: previewOpacity; Kirigami.FormData.label: page.tr("Window preview:", "Fenstervorschau:") }
            QQC2.Label {
                text: page.tr("0 % is fully transparent.", "0 % ist ganz durchsichtig.")
                font: Kirigami.Theme.smallFont
                opacity: 0.7
            }
            QQC2.SpinBox { id: tileRadius; from: 0; to: 60; Kirigami.FormData.label: page.tr("Rounded tile corners:", "Runde Ecken der Kacheln:") }
            QQC2.SpinBox { id: previewRadius; from: 0; to: 60; Kirigami.FormData.label: page.tr("Rounded preview corners:", "Runde Ecken der Vorschau:") }
            QQC2.SpinBox { id: tileWidth; from: 160; to: 1600; stepSize: 20; Kirigami.FormData.label: page.tr("Largest tile width:", "Größte Kachelbreite:") }
            QQC2.SpinBox { id: tileGap; from: 0; to: 100; stepSize: 2; Kirigami.FormData.label: page.tr("Space between tiles:", "Abstand der Kacheln:") }
            Choice {
                Kirigami.FormData.label: page.tr("Arrangement:", "Anordnung:")
                model: [{ text: page.tr("Wide rows on top (▽)", "Breite Reihen oben (▽)"), value: "triangleDown" },
                        { text: page.tr("Wide rows at the bottom (△)", "Breite Reihen unten (△)"), value: "triangleUp" },
                        { text: page.tr("Plain grid", "Einfaches Raster"), value: "grid" },
                        { text: page.tr("First one large", "Erstes Fenster groß"), value: "feature" },
                        { text: page.tr("One row", "Eine Zeile"), value: "row" },
                        { text: page.tr("One column", "Eine Spalte"), value: "column" }]
                chosen: page.cfg_arrangement
                onPicked: value => page.cfg_arrangement = value
            }
            Choice {
                Kirigami.FormData.label: page.tr("Position of the tiles:", "Lage der Kacheln:")
                model: [{ text: page.tr("Centered", "Mittig"), value: "center" },
                        { text: page.tr("Top", "Oben"), value: "top" }, { text: page.tr("Bottom", "Unten"), value: "bottom" },
                        { text: page.tr("Left", "Links"), value: "left" }, { text: page.tr("Right", "Rechts"), value: "right" },
                        { text: page.tr("Top left", "Oben links"), value: "topLeft" }, { text: page.tr("Top right", "Oben rechts"), value: "topRight" },
                        { text: page.tr("Bottom left", "Unten links"), value: "bottomLeft" }, { text: page.tr("Bottom right", "Unten rechts"), value: "bottomRight" }]
                chosen: page.cfg_align
                onPicked: value => page.cfg_align = value
            }
            QQC2.SpinBox { id: sideMargin; from: 0; to: 600; stepSize: 10; Kirigami.FormData.label: page.tr("Free space at the sides:", "Freier Rand an den Seiten:") }

            QQC2.CheckBox {
                id: wobble
                Kirigami.FormData.label: page.tr("Tiles that make room:", "Kacheln, die Platz machen:")
                text: page.tr("Wobble to their new place", "Wabbeln an ihren neuen Platz")
            }
            QQC2.SpinBox {
                id: duration
                from: 0; to: 2000; stepSize: 20
                Kirigami.FormData.label: page.tr("Length of the flight:", "Dauer des Flugs:")
                textFromValue: v => v + " ms"
                valueFromText: t => parseInt(t) || 0
            }
            QQC2.Label {
                Layout.maximumWidth: Kirigami.Units.gridUnit * 22
                wrapMode: Text.WordWrap
                text: page.tr("With Geometry Change Mod, its own settings apply instead.",
                              "Mit Geometry Change Mod gelten stattdessen dessen Einstellungen.")
                font: Kirigami.Theme.smallFont
                opacity: 0.7
            }
        }
        Kirigami.FormLayout {
            visible: tabs.currentIndex === 4
            Layout.fillWidth: true
            QQC2.CheckBox {
                id: showCount
                Kirigami.FormData.label: page.tr("Triangle in the corner:", "Dreieck in der Ecke:")
                text: page.tr("Show the number of windows on the shelf", "Anzahl der Fenster im Regal zeigen")
            }
            QQC2.CheckBox {
                enabled: showCount.checked
                Kirigami.FormData.label: page.tr("Colour:", "Farbe:")
                text: page.tr("Use the accent colour", "Akzentfarbe verwenden")
                checked: page.cfg_countColor === ""
                onToggled: page.cfg_countColor = checked ? "" : String(Kirigami.Theme.highlightColor)
            }
            KQuickControls.ColorButton {
                visible: page.cfg_countColor !== ""
                enabled: showCount.checked
                color: page.cfg_countColor
                onAccepted: picked => page.cfg_countColor = String(picked)
            }
            Choice {
                enabled: showCount.checked
                Kirigami.FormData.label: page.tr("Corner:", "Ecke:")
                model: [{ text: page.tr("Top left", "Oben links"), value: "topLeft" },
                        { text: page.tr("Top right", "Oben rechts"), value: "topRight" },
                        { text: page.tr("Bottom left", "Unten links"), value: "bottomLeft" },
                        { text: page.tr("Bottom right", "Unten rechts"), value: "bottomRight" }]
                chosen: page.cfg_countCorner
                onPicked: value => page.cfg_countCorner = value
            }
            QQC2.SpinBox { id: countSize; enabled: showCount.checked; from: 40; to: 300; stepSize: 4; Kirigami.FormData.label: page.tr("Size:", "Größe:") }

        }
        Kirigami.FormLayout {
            visible: tabs.currentIndex === 5
            Layout.fillWidth: true
            Choice {
                Kirigami.FormData.label: page.tr("Desktop icons as docks:", "Desktop-Symbole als Dock:")
                model: [{ text: page.tr("Hidden", "Ausgeblendet"), value: "none" },
                        { text: page.tr("One dock at the top", "Ein Dock oben"), value: "top" }, { text: page.tr("One dock at the bottom", "Ein Dock unten"), value: "bottom" },
                        { text: page.tr("Two docks, top and bottom", "Zwei Docks, oben und unten"), value: "both" }]
                chosen: page.cfg_folders
                onPicked: value => page.cfg_folders = value
            }
            QQC2.SpinBox { id: folderSize; enabled: page.cfg_folders !== "none"; from: 24; to: 128; stepSize: 8; Kirigami.FormData.label: page.tr("Icon size:", "Symbolgröße:") }
            Choice {
                enabled: page.cfg_folders !== "none"
                Kirigami.FormData.label: page.tr("Show what is inside:", "Ordnerinhalt zeigen:")
                model: [{ text: page.tr("With a click", "Mit einfachem Linksklick"), value: "click" },
                        { text: page.tr("With the mouse on the folder", "Wenn die Maus darauf steht"), value: "hover" },
                        { text: page.tr("Never", "Nie"), value: "none" }]
                chosen: page.cfg_folderOpen
                onPicked: value => page.cfg_folderOpen = value
            }
            Choice {
                enabled: page.cfg_folders !== "none" && page.cfg_folderOpen !== "none"
                Kirigami.FormData.label: page.tr("Content as:", "Inhalt als:")
                model: [{ text: page.tr("Icons", "Symbole"), value: "grid" }, { text: page.tr("List", "Liste"), value: "list" }]
                chosen: page.cfg_folderView
                onPicked: value => page.cfg_folderView = value
            }
            QQC2.Label {
                Layout.maximumWidth: Kirigami.Units.gridUnit * 22
                wrapMode: Text.WordWrap
                text: page.tr("A double click opens the folder itself.", "Ein Doppelklick öffnet den Ordner selbst.")
                font: Kirigami.Theme.smallFont
                opacity: 0.7
            }
            QQC2.Label {
                Layout.maximumWidth: Kirigami.Units.gridUnit * 22
                wrapMode: Text.WordWrap
                text: page.tr("Drag folders and files here from the desktop of another monitor, and back the same way. With two docks also from one to the other.",
                              "Ordner und Dateien vom Desktop eines anderen Monitors hierher ziehen, zurück geht es genauso. Bei zwei Docks auch von einem ins andere.")
                font: Kirigami.Theme.smallFont
                opacity: 0.7
            }
        }
        Kirigami.FormLayout {
            visible: tabs.currentIndex === 6
            Layout.fillWidth: true
            Choice {
                Kirigami.FormData.label: page.tr("Show virtual desktops:", "Arbeitsflächen zeigen:")
                model: [{ text: page.tr("Off", "Aus"), value: "none" }, { text: page.tr("Top", "Oben"), value: "top" },
                        { text: page.tr("Bottom", "Unten"), value: "bottom" }]
                chosen: page.cfg_desktops
                onPicked: value => page.cfg_desktops = value
            }
            QQC2.SpinBox { id: desktopSize; enabled: page.cfg_desktops !== "none"; from: 32; to: 200; stepSize: 8; Kirigami.FormData.label: page.tr("Height:", "Höhe:") }
            PercentSlider { id: desktopOpacity; enabled: page.cfg_desktops !== "none"; Kirigami.FormData.label: page.tr("Grey in the pictures:", "Grau in den Bildern:") }
            Choice {
                enabled: page.cfg_desktops !== "none"
                Kirigami.FormData.label: page.tr("Number of parked windows:", "Anzahl geparkter Fenster:")
                model: [{ text: page.tr("Circle", "Kreis"), value: "circle" }, { text: page.tr("Triangle in the corner", "Dreieck in der Ecke"), value: "triangle" }]
                chosen: page.cfg_desktopCount
                onPicked: value => page.cfg_desktopCount = value
            }
            QQC2.Label {
                Layout.maximumWidth: Kirigami.Units.gridUnit * 22
                wrapMode: Text.WordWrap
                text: page.tr("Click or turn the wheel to switch, right click to rename or remove. The shelf shows the windows of the current desktop, the number tells how many are on the shelf of each.",
                              "Klick oder Mausrad wechselt, Rechtsklick benennt um oder entfernt. Das Regal zeigt die Fenster der aktuellen Arbeitsfläche, die Zahl sagt, wie viele jeweils im Regal liegen.")
                font: Kirigami.Theme.smallFont
                opacity: 0.7
            }
        }
        Kirigami.FormLayout {
            visible: tabs.currentIndex === 3
            Layout.fillWidth: true
            Choice {
                Kirigami.FormData.label: page.tr("Windows are put on:", "Fenster ablegen auf:")
                model: page.monitors(page.tr("The monitor with this layout", "Monitor mit diesem Layout"))
                chosen: page.cfg_shelfOutput
                onPicked: name => page.cfg_shelfOutput = name
            }
            Choice {
                Kirigami.FormData.label: page.tr("Windows return to:", "Fenster zurückholen auf:")
                model: page.monitors(page.tr("The monitor they came from", "Monitor, von dem sie kamen"))
                chosen: page.cfg_mainOutput
                onPicked: name => page.cfg_mainOutput = name
            }
            QQC2.CheckBox {
                id: minimizeDown
                Kirigami.FormData.label: page.tr("Minimizing elsewhere:", "Minimieren woanders:")
                text: page.tr("Puts the window on the shelf", "Legt das Fenster ins Regal")
            }
            QQC2.Label {
                Layout.maximumWidth: Kirigami.Units.gridUnit * 22
                wrapMode: Text.WordWrap
                text: page.tr("A click in the task bar brings such a window back up.", "Ein Klick in der Taskleiste holt so ein Fenster wieder hoch.")
                font: Kirigami.Theme.smallFont
                opacity: 0.7
            }
            QQC2.CheckBox {
                id: openAtPanel
                Kirigami.FormData.label: page.tr("Starting programs:", "Programme starten:")
                text: page.tr("Opens them on the monitor of the panel used", "Öffnet sie auf dem Monitor der benutzten Leiste")
            }
            QQC2.CheckBox {
                id: restorePlaces
                Kirigami.FormData.label: page.tr("After login:", "Nach dem Anmelden:")
                text: page.tr("Put windows back where they were", "Fenster wieder an ihren alten Platz legen")
            }
            QQC2.Label {
                Layout.maximumWidth: Kirigami.Units.gridUnit * 22
                wrapMode: Text.WordWrap
                text: page.tr("Monitor, virtual desktop and whether it was parked, as before shutting down.",
                              "Monitor, virtueller Desktop und ob es geparkt war, wie vor dem Herunterfahren.")
                font: Kirigami.Theme.smallFont
                opacity: 0.7
            }
            QQC2.Label {
                visible: page.cfg_shelfOutput !== ""
                Layout.maximumWidth: Kirigami.Units.gridUnit * 22
                wrapMode: Text.WordWrap
                text: page.tr("The tiles are drawn by the desktop layout, so select “Window Bay” on that monitor as well.",
                              "Die Kacheln zeichnet das Layout, wähle „Window Bay“ deshalb auch auf diesem Monitor aus.")
                font: Kirigami.Theme.smallFont
                opacity: 0.7
            }

        }
        Kirigami.FormLayout {
            visible: tabs.currentIndex === 1
            Layout.fillWidth: true
            ListView {
                id: buttonList
                implicitWidth: Kirigami.Units.gridUnit * 30
                implicitHeight: contentHeight
                interactive: false
                Kirigami.FormData.label: page.tr("From left to right:", "Von links nach rechts:")
                Kirigami.FormData.labelAlignment: Qt.AlignTop
                model: ListModel { id: buttonModel }
                moveDisplaced: Transition { YAnimator { duration: Kirigami.Units.longDuration; easing.type: Easing.InOutQuad } }
                function load() {
                    buttonModel.clear();
                    for (const name of page.cfg_buttonOrder.split(",")) buttonModel.append({ name: name });
                }
                Component.onCompleted: load()
                delegate: Item {
                    id: slot
                    required property string name
                    required property int index     // read by the handle
                    width: ListView.view.width
                    height: row.implicitHeight
                    QQC2.ItemDelegate {
                        id: row
                        width: slot.width
                        hoverEnabled: false
                        down: false
                        contentItem: RowLayout {
                            Kirigami.ListItemDragHandle {
                                listItem: row
                                listView: buttonList
                                onMoveRequested: (from, to) => buttonModel.move(from, to, 1)
                                onDropped: {
                                    const order = [];
                                    for (let i = 0; i < buttonModel.count; ++i) order.push(buttonModel.get(i).name);
                                    page.cfg_buttonOrder = order.join(",");
                                }
                            }
                            Kirigami.Icon {
                                source: ({ close: "window-close", open: "view-fullscreen", up: "go-up" })[slot.name]
                                implicitWidth: Kirigami.Units.iconSizes.small
                                implicitHeight: implicitWidth
                            }
                            QQC2.Label {
                                Layout.fillWidth: true
                                text: ({ close: page.tr("Close", "Schließen"), open: page.tr("Open here", "Hier öffnen"),
                                         up: page.tr("To main monitor", "Auf den Hauptmonitor") })[slot.name]
                            }
                            Choice {
                                model: page.buttonModes
                                chosen: page["cfg_" + slot.name + "Button"]
                                onPicked: value => page["cfg_" + slot.name + "Button"] = value
                            }
                        }
                    }
                }
            }
            QQC2.Label {
                Layout.maximumWidth: Kirigami.Units.gridUnit * 22
                wrapMode: Text.WordWrap
                text: page.tr("Drag the handles to change the order. By touch, hidden-until-hover buttons appear after a tap on the title.",
                              "Zum Umordnen am Griff ziehen. Per Finger erscheinen die übrigen, wenn du auf den Titel tippst.")
                font: Kirigami.Theme.smallFont
                opacity: 0.7
            }
            Choice {
                Kirigami.FormData.label: page.tr("Vivaldi workspaces:", "Vivaldi-Arbeitsbereiche:")
                model: page.buttonModes
                chosen: page.cfg_workspaceButtons
                onPicked: value => page.cfg_workspaceButtons = value
            }
            Column {
                visible: page.cfg_workspaceButtons !== "never" && vivaldi.workspaces.length > 0
                Kirigami.FormData.label: page.tr("Buttons for:", "Knöpfe für:")
                Kirigami.FormData.buddyFor: children[0]
                Repeater {
                    model: vivaldi.workspaces
                    QQC2.CheckBox {
                        required property var modelData
                        readonly property string key: modelData.id
                        text: modelData.name || page.tr("Without workspace", "Ohne Arbeitsbereich")
                        checked: !Array.from(page.cfg_hiddenWorkspaces).includes(key)
                        onToggled: {
                            const others = Array.from(page.cfg_hiddenWorkspaces).filter(id => id !== key);
                            page.cfg_hiddenWorkspaces = checked ? others : others.concat(key);
                        }
                    }
                }
            }
            Choice {
                Kirigami.FormData.label: page.tr("Previous, pause, next:", "Vorheriger, Pause, Nächster:")
                model: page.buttonModes
                chosen: page.cfg_mediaButtons
                onPicked: value => page.cfg_mediaButtons = value
            }
            Choice {
                enabled: page.cfg_mediaButtons !== "never"
                Kirigami.FormData.label: page.tr("Where on the preview:", "Wo auf der Vorschau:")
                model: [{ text: page.tr("Automatic (keeps the arrows visible)", "Automatisch (Pfeile bleiben sichtbar)"), value: "auto" },
                        { text: page.tr("Top left", "Oben links"), value: "topLeft" }, { text: page.tr("Top", "Oben"), value: "top" },
                        { text: page.tr("Top right", "Oben rechts"), value: "topRight" }, { text: page.tr("Left", "Links"), value: "left" },
                        { text: page.tr("Middle", "Mitte"), value: "middle" }, { text: page.tr("Right", "Rechts"), value: "right" },
                        { text: page.tr("Bottom left", "Unten links"), value: "bottomLeft" }, { text: page.tr("Bottom", "Unten"), value: "bottom" },
                        { text: page.tr("Bottom right", "Unten rechts"), value: "bottomRight" }]
                chosen: page.cfg_mediaPlace
                onPicked: value => page.cfg_mediaPlace = value
            }
            QQC2.Label {
                Layout.maximumWidth: Kirigami.Units.gridUnit * 22
                wrapMode: Text.WordWrap
                text: page.tr("On windows that play music or videos, if the program supports media keys.",
                              "Auf Fenstern, die Musik oder Videos abspielen, sofern das Programm Medientasten unterstützt.")
                font: Kirigami.Theme.smallFont
                opacity: 0.7
            }
        }
        Kirigami.FormLayout {
            visible: tabs.currentIndex === 2
            Layout.fillWidth: true
            Item { Kirigami.FormData.label: page.tr("On any window", "Auf jedem Fenster"); Kirigami.FormData.isSection: true }
            Choice {
                Kirigami.FormData.label: page.tr("Meta + right click:", "Meta + Rechtsklick:")
                model: page.windowActions
                chosen: page.cfg_metaRight
                onPicked: value => page.cfg_metaRight = value
            }
            Choice {
                Kirigami.FormData.label: page.tr("Meta + left click:", "Meta + Linksklick:")
                model: page.windowActions
                chosen: page.cfg_metaLeft
                onPicked: value => page.cfg_metaLeft = value
            }
            QQC2.Label {
                Layout.maximumWidth: Kirigami.Units.gridUnit * 22
                wrapMode: Text.WordWrap
                text: page.tr("Dragging with Meta + left button still moves windows. With an action, Meta + right button no longer resizes them.",
                              "Ziehen mit Meta + linker Taste verschiebt weiterhin. Mit einer Aktion ändert Meta + rechte Taste nicht mehr die Größe.")
                font: Kirigami.Theme.smallFont
                opacity: 0.7
            }
            Item { Kirigami.FormData.label: page.tr("In the task bar of the main monitor", "In der Taskleiste des Hauptmonitors"); Kirigami.FormData.isSection: true }
            QQC2.CheckBox {
                id: taskbarFetch
                Kirigami.FormData.label: page.tr("Click on a window down here:", "Klick auf ein Fenster von hier unten:")
                text: page.tr("Bring it up, if the program has only one window", "Hochholen, wenn das Programm nur ein Fenster hat")
            }
            Flow {
                Layout.maximumWidth: Kirigami.Units.gridUnit * 26
                Kirigami.FormData.label: page.tr("Applies to:", "Gilt für:")
                enabled: taskbarFetch.checked
                spacing: Kirigami.Units.largeSpacing
                TaskManager.TasksModel {
                    id: running
                    groupMode: TaskManager.TasksModel.GroupDisabled
                    onCountChanged: Qt.callLater(page.listPrograms)
                }
                Repeater {
                    model: page.programs
                    QQC2.CheckBox {
                        required property var modelData
                        text: modelData.name
                        checked: Programs.single(modelData.app, modelData.launcher, modelData.canLaunch, Array.from(page.cfg_taskbarPrograms))
                        onToggled: page.cfg_taskbarPrograms = Array.from(page.cfg_taskbarPrograms)
                            .filter(c => c && c.slice(1) !== modelData.app).concat((checked ? "+" : "-") + modelData.app)
                    }
                }
            }
            QQC2.Label {
                Layout.maximumWidth: Kirigami.Units.gridUnit * 22
                wrapMode: Text.WordWrap
                text: page.tr("Lists the programs that are running. Few of them tell whether they can open a second window, so correct it here if needed.",
                              "Zeigt die laufenden Programme. Nur wenige verraten, ob sie ein zweites Fenster öffnen können, also hier bei Bedarf korrigieren.")
                font: Kirigami.Theme.smallFont
                opacity: 0.7
            }
            Item { Kirigami.FormData.label: page.tr("On a tile", "Auf einer Kachel"); Kirigami.FormData.isSection: true }
            QQC2.CheckBox {
                id: tileSplit
                Kirigami.FormData.label: page.tr("Preview:", "Vorschau:")
                text: page.tr("Split into two halves: send away or open here", "In zwei Hälften teilen: wegschicken oder hier öffnen")
            }
            QQC2.Label {
                Layout.maximumWidth: Kirigami.Units.gridUnit * 22
                wrapMode: Text.WordWrap
                text: page.tr("A click in the half towards the main monitor sends the window there, in the other half it opens here. The bar with the title and buttons is not part of it.",
                              "Ein Klick in die Hälfte Richtung Hauptmonitor schickt das Fenster dorthin, in die andere öffnet er es hier. Die Leiste mit Titel und Knöpfen gehört nicht dazu.")
                font: Kirigami.Theme.smallFont
                opacity: 0.7
            }
            Choice {
                Kirigami.FormData.label: page.tr("Left click or tap:", "Linksklick oder Tippen:")
                model: page.tileActions
                chosen: page.cfg_tileLeft
                onPicked: value => page.cfg_tileLeft = value
            }
            Choice {
                Kirigami.FormData.label: page.tr("Middle click:", "Mittelklick:")
                model: page.tileActions
                chosen: page.cfg_tileMiddle
                onPicked: value => page.cfg_tileMiddle = value
            }
            Choice {
                Kirigami.FormData.label: page.tr("Right click:", "Rechtsklick:")
                model: page.tileActions
                chosen: page.cfg_tileRight
                onPicked: value => page.cfg_tileRight = value
            }
            Choice {
                Kirigami.FormData.label: page.tr("Ctrl + right click:", "Strg + Rechtsklick:")
                model: page.tileActions
                chosen: page.cfg_tileCtrlRight
                onPicked: value => page.cfg_tileCtrlRight = value
            }
            Choice {
                Kirigami.FormData.label: page.tr("Rearrange tiles:", "Kacheln umsortieren:")
                model: [{ text: page.tr("Drag with the left button or finger", "Mit linker Taste oder Finger ziehen"), value: "left" },
                        { text: page.tr("Drag with Meta + left button", "Mit Meta + linker Taste ziehen"), value: "meta" },
                        { text: page.tr("Off", "Aus"), value: "none" }]
                chosen: page.cfg_tileDrag
                onPicked: value => page.cfg_tileDrag = value
            }
        }
    }
}
