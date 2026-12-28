#!/usr/bin/env bash
# Install / update the KWin script, the panel widget and the desktop layout, then (re)load the script.
set -euo pipefail
cd "$(dirname "$0")"

# KWin caches compiled QML by path until it restarts, so every install gets a
# new file name. That way updates work without logging out.
build=$(mktemp -d)
trap 'rm -rf "$build"' EXIT
cp -r kwin/. "$build"
stamp="-$(date +%s)"
mv "$build/contents/ui/shelf.qml" "$build/contents/ui/shelf$stamp.qml"
kwriteconfig6 --file kwinrc --group Script-windowbay --key Build -- "$stamp"

put() { # type, id, dir
    if kpackagetool6 --type="$1" --show "$2" >/dev/null 2>&1; then
        kpackagetool6 --type="$1" --upgrade "$3"
    else
        kpackagetool6 --type="$1" --install "$3"
    fi
}
put KWin/Script windowbay "$build"
put KWin/Effect windowbay_fly effect
put Plasma/Applet org.windowbay.switch plasmoid
put Plasma/Applet org.windowbay.desktop layout

kwriteconfig6 --file kwinrc --group Plugins --key windowbayEnabled true
kwriteconfig6 --file kwinrc --group Plugins --key windowbay_flyEnabled true
qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript windowbay >/dev/null || true
qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.unloadEffect windowbay_fly >/dev/null || true
qdbus6 org.kde.KWin /KWin org.kde.KWin.reconfigure
qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.loadEffect windowbay_fly >/dev/null || true
echo "Window Bay installed and loaded."
