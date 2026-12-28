// Keeps the settings of the KWin script and effect (kwinrc) and the settings
// page of this layout in sync.
import QtQuick
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as P5

Item {
    id: sync

    required property string monitor    // the one this layout is on
    property bool loaded: false
    readonly property var cfg: Plasmoid.configuration
    readonly property string shelf: cfg.shelfOutput || monitor
    // Any change here ends up in kwinrc.
    readonly property string state_: JSON.stringify([shelf, cfg.mainOutput, cfg.metaRight, cfg.metaLeft, cfg.duration, cfg.restorePlaces, cfg.minimizeDown])
    property string written: ""
    onState_Changed: if (loaded) save.restart()

    P5.DataSource {
        id: run
        engine: "executable"
        onNewData: (source, data) => {
            disconnectSource(source);
            if (sync.loaded) return;
            const v = data.stdout.split("\n");
            if (v.length < 7) return;
            sync.cfg.shelfOutput = v[0] === sync.monitor ? "" : v[0];
            sync.cfg.mainOutput = v[1];
            sync.cfg.metaRight = v[2];
            sync.cfg.metaLeft = v[3];
            sync.cfg.duration = parseInt(v[4]) || 0;
            sync.cfg.restorePlaces = v[5] !== "false";
            sync.cfg.minimizeDown = v[6] === "true";
            sync.written = sync.state_;
            sync.loaded = true;
            if (v[0] === "") { sync.written = ""; save.restart(); }
        }
    }
    function quote(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'"; }

    Component.onCompleted: {
        const get = (group, key, def) => "kreadconfig6 --file kwinrc --group " + group + " --key " + key + " --default '" + def + "'; ";
        run.connectSource(get("Script-windowbay", "ShelfOutput", "") + get("Script-windowbay", "MainOutput", "")
            + get("Script-windowbay", "RightClick", "none") + get("Script-windowbay", "LeftClick", "none") + get("Effect-windowbay_fly", "Duration", "280")
            + get("Script-windowbay", "RestorePlaces", "true") + get("Script-windowbay", "MinimizeDown", "false"));
    }
    Timer {
        id: save
        interval: 300
        onTriggered: {
            if (sync.state_ === sync.written || !sync.shelf) return;
            const before = sync.written === "" ? "none" : JSON.parse(sync.written)[2], now = sync.cfg.metaRight;
            sync.written = sync.state_;
            const set = (group, key, value) => "kwriteconfig6 --file kwinrc --group " + group + " --key " + key + " -- " + sync.quote(value) + "; ";
            let command = set("Script-windowbay", "ShelfOutput", sync.shelf)
                + set("Script-windowbay", "MainOutput", sync.cfg.mainOutput)
                + set("Script-windowbay", "RightClick", now)
                + set("Script-windowbay", "LeftClick", sync.cfg.metaLeft)
                + set("Script-windowbay", "RestorePlaces", sync.cfg.restorePlaces)
                + set("Script-windowbay", "MinimizeDown", sync.cfg.minimizeDown)
                + set("Effect-windowbay_fly", "Duration", sync.cfg.duration);
            // The right click is only seen through KWin's own action for it.
            if ((before === "none") !== (now === "none"))
                command += now !== "none" ? set("MouseBindings", "CommandAll3", "Decrease Opacity")
                                                 : "kwriteconfig6 --file kwinrc --group MouseBindings --key CommandAll3 --delete; ";
            run.connectSource(command + "qdbus6 org.kde.KWin /KWin org.kde.KWin.reconfigure; qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.reconfigureEffect windowbay_fly");
        }
    }
}
