// Entry point required by KPackage. install.sh stores shelf.qml under a new
// name each time, because KWin caches QML by path until it restarts.
import QtQuick

Item {
    Loader {
        source: "shelf" + KWin.readConfig("Build", "") + ".qml"
        onStatusChanged: if (status === Loader.Error) console.warn("[windowbay] failed to load " + source)
    }
}
