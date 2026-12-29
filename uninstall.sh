#!/usr/bin/env bash
# Remove the KWin script the panel widget and the desktop layout.
# First pick another layout under "Desktop and Wallpaper" for the shelf monitor.
set -uo pipefail
qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript windowbay >/dev/null
kwriteconfig6 --file kwinrc --group Plugins --key windowbayEnabled --delete
kpackagetool6 --type=KWin/Script --remove windowbay
qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.unloadEffect windowbay_fly >/dev/null
kwriteconfig6 --file kwinrc --group Plugins --key windowbay_flyEnabled --delete
kpackagetool6 --type=KWin/Effect --remove windowbay_fly
kpackagetool6 --type=Plasma/Applet --remove org.windowbay.switch
kpackagetool6 --type=Plasma/Applet --remove org.windowbay.desktop
rm -f "${XDG_DATA_HOME:-$HOME/.local/share}/applications/org.windowbay.keys.desktop"
rm -rf "${XDG_DATA_HOME:-$HOME/.local/share}/windowbay"
echo "Removed. If Krohnkite should tile this monitor again, clear its ignoreScreen setting."
rm -f "${XDG_CONFIG_HOME:-$HOME/.config}/windowbay-places.ini"
rm -f "${XDG_CONFIG_HOME:-$HOME/.config}/windowbay-programs.ini"
