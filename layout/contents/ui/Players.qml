// Media players (MPRIS), as used by Plasma's own task manager. In a file of its
// own because the module is private: without it only the media buttons are missing.
import QtQuick
import org.kde.plasma.private.mpris as Mpris

Item {
    id: players
    property int revision: 0    // counts players that came or went

    // The player of a window, or null.
    function of(launcher, pid, revision) { return model.playerForLauncherUrl(launcher, pid); }
    function playing(player) { return player.playbackStatus === Mpris.PlaybackStatus.Playing; }
    // Playing or paused, so it can go on.
    function active(player) { return playing(player) || player.playbackStatus === Mpris.PlaybackStatus.Paused; }

    Mpris.Mpris2Model { id: model }
    Connections {
        target: model
        function onRowsInserted() { players.revision++; }
        function onRowsRemoved() { players.revision++; }
        function onModelReset() { players.revision++; }
    }
}
