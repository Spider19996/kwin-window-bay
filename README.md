# KWin Window Bay (Plasma 6, Wayland)

Turns a secondary monitor into a parking place for windows. It has two modes:

1. **Window**: one window, always maximized.
2. **Shelf**: the desktop, showing live previews of the windows parked on the current virtual desktop.

![The shelf: live previews of parked windows, virtual desktops above, folders below](docs/screenshots/shelf.png)

Version 1.4.0. The settings pages are in English and German.

## Screenshots

Main monitor on the left, shelf monitor on the right:

![Both monitors](docs/screenshots/overview.png)

| Folder popup | Settings |
|---|---|
| ![Folder popup](docs/screenshots/folder.png) | ![Settings](docs/screenshots/settings.png) |

## Requirements

Plasma 6 on Wayland (developed on Plasma 6.7) and at least two monitors.

## Parts

| Folder | What it does |
|---|---|
| `kwin/` | KWin script: keeps one maximized window, parks the others, shortcuts |
| `effect/` | KWin effect: windows fly straight into their tile and back |
| `layout/` | Desktop layout "Window Bay" with the live previews |
| `plasmoid/` | Optional panel button that switches between the modes |
| `vivaldi/` | Optional: buttons that switch Vivaldi's workspaces on the shelf |

A parked window is a minimized window on the shelf monitor. There is no other state.

## Install

```bash
git clone https://github.com/Spider19996/kwin-window-bay.git
cd kwin-window-bay
./install.sh
```

Then:

1. Right-click the desktop of the shelf monitor → Desktop and Wallpaper → Layout → **Window Bay**.
2. Optional: add the widget **Window Bay Switch** to a panel, on any monitor. In its settings the
   button can be replaced by just the number of parked windows, in a circle or a triangle. As the
   first or last widget of a panel, the triangle sits exactly in its corner.
3. With Krohnkite: exclude the monitor, so that it does not tile it, then log out and in
   (replace `DP-5` with the name of your monitor):

   ```bash
   kwriteconfig6 --file kwinrc --group Script-krohnkite --key ignoreScreen DP-5
   ```

## Use

| Action | Result |
|---|---|
| Move or drag a window to the shelf monitor | It is maximized, the previous window is parked |
| `Meta+Y` | Park the active window, or send it back to the main monitor |
| `Meta` + right click (optional) | Put the window under the pointer on the shelf |
| `Meta` + left click (optional) | Open it maximized on the shelf monitor, or send it back up |
| Panel button | Switch between window and shelf |
| Click or tap a preview, half towards the main monitor | Send the window to the main monitor |
| Click or tap the other half | Open the window maximized on the shelf monitor |
| Arrow button, or click on the title | Send the window to the main monitor |
| “Open here” button on a tile | Open the window maximized on the shelf monitor |
| Tap the title of a tile with a finger | Show the hidden buttons first, a second tap acts like a click |
| Drag a tile | Rearrange the tiles |
| Click in the task bar of the main monitor | Bring the window up, if its program has only one window (or it was minimized elsewhere, see below) |
| Previous, pause, next on a tile | Control the music or video of that window |
| Middle click, or × on hover | Close the window |
| `Ctrl` + right click on a tile | Send the window to the main monitor |
| Right click on a tile | Menu with all actions |
| Minimize button of the window | Back to the shelf |

The clicks on tiles are the defaults, all of them can be changed.

With the mouse on a tile, it grows a little, and its preview is split into two halves: an arrow
points to the main monitor, the “full screen” symbol in the other half opens the window here. The halves follow the arrangement of your monitors: with the main monitor above, the upper half
sends the window up; with the main monitor on the right, the right half sends it to the right. With more
than two monitors, choose the main one in the settings (tab **Monitors**).

Play and pause sit on the line between the upper and lower half, or at the bottom beside each other, so
both symbols stay visible. Their place can be changed (tab Buttons): automatic, middle,
top, bottom, left, right or one of the corners. On very small tiles with halves above each other they
stay at half height.

The split can be turned off (tab Mouse, **Preview**), then **Left click or tap** applies to the whole tile.
The bar with the title and buttons is never part of the halves, so both work at the same time. The buttons
can be hidden as well (tab Buttons).

Dialogs and Plasma's own settings windows are left alone, windows with a fixed size are not maximized.
When a window opens on top of another one, such as a picture opened in Dolphin, that one stays open
behind it and is there again when you close it. Programs started from a panel, the start menu or KRunner
park it instead. Going to the shelf parks both.
Spectacle opens on top: taking a screenshot does not park the open window. It always opens
in its normal size, even if it was maximized on the shelf monitor before.
The same goes for every program that was last closed on the shelf monitor: opened on another monitor it
gets its normal size, so a tiling script can arrange it. A window you maximized there yourself stays maximized.

## Mouse actions

KWin scripts cannot see mouse buttons, so the script uses window signals instead:

- **Right click:** reacts to KWin's "Decrease opacity" action and restores the opacity at
  once. This replaces resizing with `Meta` + right button.
- **Left click:** `Meta` + left button still moves windows. Only a short press without moving
  the pointer counts as a click. Clicks on the title bar are ignored.

Both are off by default. Choose their action in the settings of the layout, tab **Mouse**.

## Settings

Right-click the desktop of the shelf monitor → Desktop and Wallpaper → **Window Bay**:

| Tab | Settings |
|---|---|
| Look | Opacity of tiles and previews, rounded corners of both, tile width, spacing, arrangement, position (centered, at an edge or in a corner), side margin, wobbling, duration of the flight |
| Buttons | Arrow, “Open here” and ×: their order, and whether they are always visible, only under the mouse, or hidden. The same for the media buttons |
| Mouse | What `Meta` + left/right click do on any window, what clicks on a tile do, how tiles are rearranged, and for which programs a click in the main task bar brings the window up |
| Monitors | Where windows are parked, where they go when you send them back, whether minimizing a window elsewhere puts it on the shelf, whether programs open on the monitor of the panel used, and whether windows return to their old places after login |
| Folders | Desktop icons as docks: top, bottom, both or hidden, icon size, what opens the content of a folder (click, hover or never), icons or list |
| Counter | Triangle in a corner with the number of parked windows: on/off, colour (accent colour by default), corner, size |
| Desktops | Strip of virtual desktops: top (default), bottom or off, and its height |

The programs for the task bar click are listed as chips (tab Mouse): remove one with ×, or pick
any installed program with **Add…**. The list starts with programs known to have only one window.

To have a click do the same on the whole tile, turn off the split (tab Mouse) and set **Left click or
tap** to “Open here” or “Send to main monitor”. The buttons can be hidden (tab Buttons).

Arrangements: centered rows with the wide ones on top (three windows become 2 + 1, the default) or at
the bottom, a plain grid, the first window large with the others beside it, one row, or one column.
Row and column wrap before the tiles get too small.

Colours, font, icons and buttons follow your Plasma colour scheme, icon theme and application style.
The corner radius of window decorations is not available to the layout, so set the tile corners to match.

For debugging, set `Debug=true` in `~/.config/kwinrc`, group `[Script-windowbay]`. The script
then logs to the journal.

## Folders

The desktop icons of the shelf monitor can be shown as a dock at the top, at the bottom, or as two
docks (tab **Folders**, off by default). A dock never wraps: with many icons it scrolls, by wheel or
finger. It is drawn with the Plasma style.

- Files and folders dragged here from a file manager can be moved, copied or linked, as on any desktop.
- Drag icons here from the desktop of another monitor, and back the same way. This only changes the
  monitor they are shown on, the files stay where they are. With two docks, drag icons from one to
  the other. Dropping onto a folder moves or copies the file into it, as on any desktop.
- A click on a folder opens a popup that shows what is inside, a double click opens the folder itself
  in the file manager. The popup can instead open with the mouse on the folder (by touch after a long
  press), or not at all. Files open with a click, right click opens their context menu, folders are
  shown in the popup, and a button opens the folder in the file manager. The content is shown as icons
  or as a list, to be changed in the settings or with a button in the popup.
- Several icons are selected with `Ctrl` or `Shift` and a click, or by drawing a frame that starts
  beside the dock. They are dragged, copied and deleted together.
- A clicked icon stays selected until you click something else. `Ctrl+C`, `Ctrl+X`, `Ctrl+V`,
  `Delete`, `F2`, `Enter` and `Escape` work on it.
- The dock only holds what you put there, like desktop icons. It does not follow open windows.

## Virtual desktops

The shelf monitor shows a strip with a small picture of the main monitor for every virtual desktop
(tab **Desktops**, at the top by default). A click or the mouse wheel switches the desktop, the plus
adds one, and right click (or a long press) renames or removes one. A number tells how many windows
are on the shelf of that desktop, in a circle or in a triangle in the corner. The strip has the
same background transparency as the tiles, the grey of its pictures is set separately. The tiles and the counter in the panel only show the windows of the
current virtual desktop.

## Task bar of the main monitor

A click on a window that is on the shelf monitor brings it up, but only for programs that never open a
second window. Desktop files can say so (`SingleMainWindow`), but few do, so there is also a list of
known programs in `layout/contents/ui/programs.js`. The tab **Mouse** lists the running programs, where
you can correct it. The layout writes the ids of these windows to `~/.config/windowbay-programs.ini`
for the KWin script. The script notices such a click because the pointer is on a panel at that moment.

With **Minimizing elsewhere: Puts the window on the shelf** (tab Monitors, off by default), windows
minimized on another monitor are moved to the shelf. A click in the task bar brings such a window back
up, whatever program it is.

## Where programs open

KWin opens windows on the monitor with the pointer. With **Starting programs: Opens them on the monitor
of the panel used** (tab Monitors, on by default) they open where the task bar, start menu or KRunner is
that started them, even if the pointer has moved on. This relies on Plasma's launch feedback; programs
without it open where KWin puts them.

## Media buttons

Windows that play music or videos get buttons for previous, pause and next on their preview. This
needs a program that supports media keys (MPRIS), as browsers and most players do. A browser has
only one player for all its windows: the buttons appear on the window that shows the title of the
track, or on all of them if none does.

## Vivaldi workspaces

A parked Vivaldi window gets a button for each workspace, with the workspace's icon and name. They
appear in the half of the preview under the mouse: on the side of the main monitor they switch and send
the window there, on the other side they switch and open it on the shelf monitor. The tab **Buttons**
can show them always or never, and leave out single workspaces.

`./install.sh` sets this up if Vivaldi is there. It needs a C compiler, `wayland-scanner` and
`libwayland-dev`. Nothing has to be added to Vivaldi.

Vivaldi offers no interface for its workspaces, so after bringing up the window, Window Bay presses
Vivaldi's own shortcut: `Ctrl+Shift+1` for the tabs outside any workspace, `2` to `9` for the workspaces.
A button only appears if Vivaldi still has that shortcut. The
keys are pressed only while a Vivaldi window has the focus. The program that presses them,
`windowbay-keys`, needs no special rights and can press nothing else; KWin allows it to by the file
`org.windowbay.keys.desktop`. Other browsers are not supported.

## Animation

Windows fly into their tile when they are parked and out of it when they are opened there. Switching
windows or minimizing them with a task bar only shows KWin's own animation (e.g. Magic Lamp), which
leads to the icon; the previous window stays below until it is covered. For this the layout tells KWin
where a tile is only when the script asks for it.

The effect needs nothing else. If a version of
[Geometry Change Mod](https://github.com/Spider19996/geometry-change-mod) with shelf support is
active, it takes over and the windows wobble into their tile. Its own settings apply then.

When tiles make room for each other, they wobble to their new place (tab Look). The layout does this
itself with a small shader in `layout/contents/shaders`. After changing a shader, compile it again with
the `qsb` command given in `layout/contents/ui/Wobble.qml`.

## Notes

- KWin opens windows on the active monitor, which after login is often not the one they were on. The
  script therefore writes down where every window is (`~/.config/windowbay-places.ini`: program,
  title, monitor, virtual desktop, minimized or not), also while the windows are still coming back after
  login, so that restarting right away keeps what you see. After login every window goes back there the moment it opens, or as soon as both monitors are there. Programs you start
  yourself meanwhile (pointer on a panel, start menu or KRunner within the last 8 seconds) stay where
  they open. It ends once everything is back, or 90 seconds after the last window that was put back.
  Turn it off in the tab Monitors. Position and size on the main monitor are up to KWin or a tiling script.
- Without a second monitor the script does nothing. After a monitor change it waits 3 seconds.
- Live previews use PipeWire screencasts of the windows, only within Plasma.

- Plasma 6.7.4 can crash when "Desktop and Wallpaper" is opened for the first time after login,
  because its wallpaper page reads the metadata of all pictures in several threads at once. The
  layout avoids this by reading them once, one after another, after the start (`WallpaperFix.qml`).

## Uninstall

Pick another desktop layout first, then run `./uninstall.sh`.

## License

GPL-3.0-or-later, see [LICENSE](LICENSE). The widget handling in `layout/` follows Plasma's
`org.kde.desktopcontainment` (GPL-2.0-or-later).

## License

[GPL-3.0-or-later](LICENSE)
