// Tells the KWin script which windows belong to programs that never open a second
// one: a click on them in the task bar of the main monitor brings them up. Scripts
// in KWin cannot find that out, so the ids of these windows go into a small file.
import QtCore
import QtQuick
import org.kde.plasma.plasmoid
import org.kde.taskmanager as TaskManager
import "programs.js" as Programs

Item {
    id: singles
    readonly property bool wanted: Plasmoid.configuration.taskbarFetch
    readonly property var changes: Array.from(Plasmoid.configuration.taskbarPrograms)
    onWantedChanged: write.restart()
    onChangesChanged: write.restart()

    TaskManager.TasksModel {
        id: tasks
        groupMode: TaskManager.TasksModel.GroupDisabled
        onCountChanged: write.restart()
        Component.onCompleted: write.restart()
    }
    Settings {
        id: file
        location: StandardPaths.writableLocation(StandardPaths.ConfigLocation) + "/windowbay-programs.ini"
        property string windows: ""
    }
    Timer {
        id: write
        interval: 400
        onTriggered: {
            const role = TaskManager.AbstractTasksModel, found = [];
            for (let i = 0; singles.wanted && i < tasks.count; i++) {
                const at = tasks.index(i, 0);
                if (tasks.data(at, role.IsWindow) && Programs.single(String(tasks.data(at, role.AppId)),
                        tasks.data(at, role.LauncherUrlWithoutIcon), tasks.data(at, role.CanLaunchNewInstance), singles.changes))
                    found.push(String((tasks.data(at, role.WinIdList) || [])[0]));
            }
            file.windows = found.join(" ");
            file.sync();
        }
    }
}
