// Tells the KWin script that a program is being started, at the moment of the click.
// The script then looks which panel the pointer is on and opens the window there.
import QtCore
import QtQuick
import org.kde.plasma.plasmoid
import org.kde.plasma.workspace.dbus as DBus
import org.kde.taskmanager as TaskManager

Item {
    id: launches

    Settings {
        id: file
        location: StandardPaths.writableLocation(StandardPaths.ConfigLocation) + "/windowbay-programs.ini"
    }
    TaskManager.TasksModel {
        id: tasks
        groupMode: TaskManager.TasksModel.GroupDisabled
        sortMode: TaskManager.TasksModel.SortDisabled
    }
    Connections {
        target: tasks
        enabled: Plasmoid.configuration.openAtPanel
        function onRowsInserted(parent, first, last) {
            for (let i = first; i <= last; i++) {
                const at = tasks.index(i, 0);
                if (!tasks.data(at, TaskManager.AbstractTasksModel.IsStartup)) continue;
                file.setValue("launched", String(tasks.data(at, TaskManager.AbstractTasksModel.AppId)));    // at once, unlike a property
                file.sync();
                DBus.SessionBus.asyncCall({
                    service: "org.kde.kglobalaccel", path: "/component/kwin",
                    iface: "org.kde.kglobalaccel.Component", member: "invokeShortcut",
                    arguments: [new DBus.string("WindowBayLaunch")]
                });
            }
        }
    }
}
