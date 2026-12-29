// Workspaces of Vivaldi, through the two small programs of the folder vivaldi/:
// one lists them, the other one presses Vivaldi's shortcut for one of them.
// Without them there is simply nothing to show.
import QtQuick
import org.kde.plasma.plasma5support as P5Support

Item {
    id: vivaldi
    property var workspaces: []     // [{ id, number, name, icon, emoji }], id "0": no workspace
    readonly property string folder: "\"${XDG_DATA_HOME:-$HOME/.local/share}/windowbay/vivaldi\"/"
    readonly property string list: folder + "windowbay-vivaldi"

    function refresh() { shell.connectSource(list); }

    // The keys go to the window with the focus. So this waits until ready() says
    // that it is a Vivaldi window, and gives up if that does not happen.
    property var wanted
    property var ready
    property int tries: 0
    function switchTo(space, check) {
        wanted = space;
        ready = check;
        tries = 0;
        wait.restart();
    }
    Timer {
        id: wait
        interval: 300       // for the window to arrive
        onTriggered: {
            if (vivaldi.ready()) shell.connectSource(vivaldi.folder + "windowbay-keys " + Number(vivaldi.wanted.number));
            else if (++vivaldi.tries < 8) restart();
        }
    }

    P5Support.DataSource {
        id: shell
        engine: "executable"
        onNewData: (source, data) => {
            disconnectSource(source);
            if (source !== vivaldi.list) return;
            let found = [];
            try { found = JSON.parse(data.stdout); } catch (error) {}
            if (JSON.stringify(found) !== JSON.stringify(vivaldi.workspaces)) vivaldi.workspaces = found;
        }
    }
    Component.onCompleted: refresh()
}
