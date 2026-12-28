// Works around a crash of Plasma (seen with 6.7.4) on the first opening of
// "Desktop and Wallpaper": the page reads the metadata of all pictures in several
// threads at once, and libexiv2 does not survive being initialized that way.
// Reading them once, one after another, initializes it safely beforehand.
import QtQuick
import org.kde.plasma.wallpapers.image as Wallpaper

Item {
    id: fix
    signal finished()
    property int row: 0

    Wallpaper.ImageBackend {
        id: backend
        renderingMode: Wallpaper.ImageBackend.SingleImage
        targetSize: Qt.size(1920, 1080)
    }
    Timer {
        interval: 100       // far longer than reading one picture takes
        repeat: true
        running: !backend.loading
        onTriggered: {
            const model = backend.wallpaperModel;
            if (fix.row >= model.rowCount()) { stop(); fix.finished(); return; }
            // The first custom role is the author. Asking for it starts the reading.
            model.data(model.index(fix.row++, 0), Qt.UserRole);
        }
    }
}
