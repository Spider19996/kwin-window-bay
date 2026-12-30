// The programs a click in the main task bar brings up, as removable chips.
// The list starts with those that are known never to open a second window.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.private.kicker as Kicker
import org.kde.taskmanager as TaskManager
import "programs.js" as Programs

Flow {
    id: list
    property var changes: []            // "+program" and "-program"
    signal edited(var changes)
    function tr(en, de) { return Qt.locale().name.startsWith("de") ? de : en; }
    spacing: Kirigami.Units.smallSpacing

    property var installed: ({})
    property var running: ({})
    readonly property var all: Object.assign({}, running, installed)
    readonly property var chosen: {
        const changed = Array.from(changes);
        const ids = new Set(changed.filter(c => c.startsWith("+")).map(c => Programs.id(c.slice(1))));
        for (const app in all)
            if (Programs.single(app, all[app].launcher, all[app].canLaunch, changed)) ids.add(app);
        return Array.from(ids, app => all[app] || { app: app, name: app, icon: app }).sort(byName);
    }
    function byName(a, b) { return a.name.localeCompare(b.name); }
    function set(app, sign) {
        edited(Array.from(changes).filter(c => c && Programs.id(c.slice(1)) !== app).concat(sign + app));
    }

    Kicker.RootModel {
        id: menu
        autoPopulate: false
        flat: true
        sorted: true
        showAllApps: true
        showAllAppsCategorized: false
        showSeparators: false
        showRecentApps: false
        showRecentDocs: false
        showPowerSession: false
        showFavoritesPlaceholder: false
        onRefreshed: list.listInstalled()
        Component.onCompleted: refresh()
    }
    function listInstalled() {
        const apps = menu.modelForRow(0), found = {};
        for (let i = 0; apps && i < apps.count; i++) {
            const at = apps.index(i, 0), app = Programs.id(apps.data(at, Qt.UserRole + 3) || "");   // the desktop file
            if (app) found[app] = { app: app, name: String(apps.data(at, Qt.DisplayRole)), icon: apps.data(at, Qt.DecorationRole) };
        }
        installed = found;
    }
    // Running programs tell whether they can open a second window, and some have no menu entry.
    TaskManager.TasksModel {
        id: tasks
        groupMode: TaskManager.TasksModel.GroupDisabled
        onCountChanged: Qt.callLater(list.listRunning)
        Component.onCompleted: Qt.callLater(list.listRunning)
    }
    function listRunning() {
        const role = TaskManager.AbstractTasksModel, found = {};
        for (let i = 0; i < tasks.count; i++) {
            const at = tasks.index(i, 0), app = Programs.id(tasks.data(at, role.AppId));
            if (app && !/plasmashell/.test(app) && tasks.data(at, role.IsWindow))
                found[app] = { app: app, name: String(tasks.data(at, role.AppName) || app), icon: app,
                               launcher: String(tasks.data(at, role.LauncherUrlWithoutIcon)),
                               canLaunch: tasks.data(at, role.CanLaunchNewInstance) };
        }
        // keep the menu's name and icon, add what only the window knows
        for (const app in found)
            if (installed[app]) Object.assign(installed[app], { launcher: found[app].launcher, canLaunch: found[app].canLaunch });
        running = found;
    }
    onInstalledChanged: Qt.callLater(listRunning)

    Repeater {
        model: list.chosen
        Kirigami.Chip {
            required property var modelData
            text: modelData.name
            icon.name: modelData.icon
            checkable: false
            onRemoved: list.set(modelData.app, "-")
        }
    }
    QQC2.Button {
        id: add
        icon.name: "list-add"
        text: list.tr("Add…", "Hinzufügen…")
        onClicked: popup.open()

        QQC2.Popup {
            id: popup
            y: add.height
            margins: Kirigami.Units.smallSpacing       // stays inside the window
            width: Kirigami.Units.gridUnit * 18
            height: Kirigami.Units.gridUnit * 18
            onOpened: { search.clear(); search.forceActiveFocus(); }

            ColumnLayout {
                anchors.fill: parent
                Kirigami.SearchField { id: search; Layout.fillWidth: true }
                QQC2.ScrollView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    ListView {
                        clip: true
                        // running programs first
                        model: {
                            if (!popup.visible) return [];
                            const taken = new Set(list.chosen.map(p => p.app)), wanted = search.text.toLowerCase();
                            return Object.values(list.all)
                                .filter(p => !taken.has(p.app) && p.name.toLowerCase().includes(wanted))
                                .sort((a, b) => (b.app in list.running) - (a.app in list.running) || list.byName(a, b));
                        }
                        delegate: QQC2.ItemDelegate {
                            required property var modelData
                            width: ListView.view.width
                            text: modelData.name
                            icon.name: modelData.icon
                            onClicked: { list.set(modelData.app, "+"); popup.close(); }
                        }
                    }
                }
            }
        }
    }
}
