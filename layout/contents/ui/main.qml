/*
 * Window Bay - Plasma desktop layout.
 * A plain desktop (wallpaper and widgets) with the shelf on it. The widget
 * handling follows Plasma's own org.kde.desktopcontainment (GPL-2.0-or-later).
 */
import QtQuick
import QtQuick.Window
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.draganddrop as DragDrop
import org.kde.plasma.private.containmentlayoutmanager as ContainmentLayoutManager
import "arrange.js" as Arrange

ContainmentItem {
    id: root

    DragDrop.DropArea {
        anchors.fill: parent
        preventStealing: true
        // Files are meant for the folders, if they are shown.
        function forFolders(event) { return folders.item !== null && event.mimeData.hasUrls; }
        onDragEnter: event => {
            if (forFolders(event) ? folders.item.listing : Plasmoid.immutable) event.ignore();
        }
        onDragMove: event => { if (!forFolders(event)) appletsLayout.showPlaceHolderAt(Qt.rect(
            event.x - appletsLayout.minimumItemWidth / 2, event.y - appletsLayout.minimumItemHeight / 2,
            appletsLayout.minimumItemWidth, appletsLayout.minimumItemHeight)); }
        onDragLeave: appletsLayout.hidePlaceHolder()
        onDrop: event => {
            if (forFolders(event)) { folders.item.drop(this, event); return; }
            root.processMimeData(event.mimeData, event.x - appletsLayout.placeHolder.width / 2,
                                 event.y - appletsLayout.placeHolder.height / 2);
            event.accept(event.proposedAction);
            appletsLayout.hidePlaceHolder();
        }

        Connections {
            target: Plasmoid.containment.corona
            ignoreUnknownSignals: true
            function onEditModeChanged() { appletsLayout.editMode = Plasmoid.containment.corona.editMode; }
        }

        ContainmentLayoutManager.AppletsLayout {
            id: appletsLayout
            anchors {
                fill: parent
                leftMargin: root.availableScreenRect.x
                topMargin: root.availableScreenRect.y
                rightMargin: Math.max(0, root.width - root.availableScreenRect.x - root.availableScreenRect.width)
                bottomMargin: Math.max(0, root.height - root.availableScreenRect.y - root.availableScreenRect.height)
            }
            relayoutLock: width !== root.availableScreenRect.width || height !== root.availableScreenRect.height
            configKey: "ItemGeometries-" + Math.round(root.screenGeometry.width) + "x" + Math.round(root.screenGeometry.height)
            fallbackConfigKey: root.availableScreenRect.width > root.availableScreenRect.height ? "ItemGeometriesHorizontal" : "ItemGeometriesVertical"
            containment: Plasmoid
            containmentItem: root
            editModeCondition: Plasmoid.immutable
                ? ContainmentLayoutManager.AppletsLayout.Locked
                : ContainmentLayoutManager.AppletsLayout.AfterPressAndHold
            onEditModeChanged: Plasmoid.containment.corona.editMode = editMode
            minimumItemWidth: Kirigami.Units.gridUnit * 3
            minimumItemHeight: minimumItemWidth
            cellWidth: Kirigami.Units.iconSizes.small
            cellHeight: cellWidth
            defaultItemWidth: cellWidth * 6
            defaultItemHeight: cellHeight * 6
            placeHolder: ContainmentLayoutManager.PlaceHolder {}
            appletContainerComponent: ContainmentLayoutManager.BasicAppletContainer {
                id: appletContainer
                editModeCondition: Plasmoid.immutable
                    ? ContainmentLayoutManager.ItemContainer.Locked
                    : ContainmentLayoutManager.ItemContainer.AfterPressAndHold
                configOverlaySource: "file:///usr/share/plasma/plasmoids/org.kde.desktopcontainment/contents/ui/ConfigOverlay.qml"
                onAppletChanged: applet.visible = true
                Connections {
                    target: appletsLayout
                    function onEditModeChanged() { if (!Plasmoid.containment.corona.editMode) appletContainer.cancelEdit(); }
                }
            }
        }

        CornerCount {
            visible: Plasmoid.configuration.showCount
            count: shelfView.parked
            corner: Plasmoid.configuration.countCorner
            customColor: Plasmoid.configuration.countColor
            size: Plasmoid.configuration.countSize
            x: atLeft ? root.availableScreenRect.x : root.availableScreenRect.x + root.availableScreenRect.width - width
            y: atTop ? root.availableScreenRect.y : root.availableScreenRect.y + root.availableScreenRect.height - height
        }

        Loader {
            id: desktops
            active: Plasmoid.configuration.desktops !== "none"
            source: "Desktops.qml"
            visible: !appletsLayout.editMode
            readonly property bool atTop: Plasmoid.configuration.desktops === "top"
            readonly property int space: item ? item.height + 12 : 0
            // What is left for the folders and tiles.
            readonly property rect area: Qt.rect(root.availableScreenRect.x, root.availableScreenRect.y + (atTop ? space : 0),
                                                 root.availableScreenRect.width, root.availableScreenRect.height - space)
            x: Math.round((root.width - width) / 2)
            y: atTop ? root.availableScreenRect.y + 12 : root.availableScreenRect.y + root.availableScreenRect.height - height - 12
            Binding { target: desktops.item; property: "finger"; value: glass.finger }
            Binding { target: desktops.item; property: "size"; value: Plasmoid.configuration.desktopSize }
            Binding { target: desktops.item; property: "maxWidth"; value: root.width - 2 * Plasmoid.configuration.sideMargin }
            Binding { target: desktops.item; property: "strength"; value: Plasmoid.configuration.tileOpacity / 100 }
            Binding { target: desktops.item; property: "fill"; value: Plasmoid.configuration.desktopOpacity / 100 }
            Binding { target: desktops.item; property: "countShape"; value: Plasmoid.configuration.desktopCount }
            Binding { target: desktops.item; property: "here"; value: root.screenGeometry }
            Binding { target: desktops.item; property: "mainOutput"; value: Plasmoid.configuration.mainOutput }
        }

        Loader {
            id: folders
            anchors.fill: parent
            active: Plasmoid.configuration.folders !== "none"
            source: "Docks.qml"
            visible: !appletsLayout.editMode
            z: item && item.peeking ? 1 : 0     // the content of a folder covers the tiles
            Binding { target: folders.item; property: "finger"; value: glass.finger }
            Binding { target: folders.item; property: "peeks"; value: Plasmoid.configuration.folderOpen }
            Binding { target: folders.item; property: "position"; value: Plasmoid.configuration.folders }
            Binding { target: folders.item; property: "area"; value: desktops.area }
            Binding { target: folders.item; property: "maxWidth"; value: root.width - 2 * Plasmoid.configuration.sideMargin }
            Binding { target: folders.item; property: "iconSize"; value: Plasmoid.configuration.folderSize }
            Binding { target: folders.item; property: "topItems"; value: Array.from(Plasmoid.configuration.topItems) }
            Binding { target: folders.item; property: "strength"; value: Plasmoid.configuration.tileOpacity / 100 }
        }

        ShelfView {
            id: shelfView
            finger: glass.finger
            screenGeometry: root.screenGeometry
            mainGeometry: Arrange.mainScreen(Qt.application.screens, root.screenGeometry, Plasmoid.configuration.mainOutput)
            visible: !appletsLayout.editMode    // do not cover widgets while arranging them
            tileOpacity: Plasmoid.configuration.tileOpacity / 100
            previewOpacity: Plasmoid.configuration.previewOpacity / 100
            previewRadius: Plasmoid.configuration.previewRadius
            tileRadius: Plasmoid.configuration.tileRadius
            maxTileWidth: Plasmoid.configuration.tileWidth
            wobble: Plasmoid.configuration.wobble
            gap: Plasmoid.configuration.tileGap
            upButton: Plasmoid.configuration.upButton
            buttonOrder: Plasmoid.configuration.buttonOrder.split(",")
            openButton: Plasmoid.configuration.openButton
            closeButton: Plasmoid.configuration.closeButton
            mediaButtons: Plasmoid.configuration.mediaButtons
            mediaPlace: Plasmoid.configuration.mediaPlace
            workspaceButtons: Plasmoid.configuration.workspaceButtons
            hiddenWorkspaces: Plasmoid.configuration.hiddenWorkspaces
            dragWith: Plasmoid.configuration.tileDrag
            leftAction: Plasmoid.configuration.tileLeft
            split: Plasmoid.configuration.tileSplit
            middleAction: Plasmoid.configuration.tileMiddle
            rightAction: Plasmoid.configuration.tileRight
            ctrlRightAction: Plasmoid.configuration.tileCtrlRight
            spaceAbove: desktops.area.y + (folders.item ? folders.item.spaceAbove : 0)
            spaceBelow: Math.max(0, root.height - desktops.area.y - desktops.area.height)
                + (folders.item ? folders.item.spaceBelow : 0)
            arrangement: Plasmoid.configuration.arrangement
            align: Plasmoid.configuration.align
            sideMargin: Plasmoid.configuration.sideMargin
        }

        // Sees every press without taking it. One beside the icons ends their selection.
        Item {
            id: glass
            anchors.fill: parent
            z: 2
            // Qt reports a tap as a short hover, too. Nothing should light up then.
            property bool finger: false
            Timer { id: lifted; interval: 400; onTriggered: glass.finger = false }
            PointHandler {
                acceptedButtons: Qt.AllButtons
                onActiveChanged: {
                    if (!active) { lifted.restart(); return; }
                    lifted.stop();
                    glass.finger = point.device.type === PointerDevice.TouchScreen;
                    if (active && folders.item) folders.item.pressedAt(glass, point.pressPosition);
                }
            }
        }
    }

    Loader {
        id: wallpaperFix
        asynchronous: true
        source: "WallpaperFix.qml"      // does nothing if Plasma changes its parts
        Connections {
            target: wallpaperFix.item
            function onFinished() { wallpaperFix.active = false; }
        }
    }
    SingleWindows {}
    Launches {}
    ScriptSettings { monitor: root.Screen.name }

    PlasmaCore.Action {
        id: configAction
        text: i18ndc("plasma_applet_org.kde.desktopcontainment", "@action:inmenu opens config dialog", "Desktop and Wallpaper")
        icon.name: "preferences-desktop-wallpaper"
        onTriggered: Plasmoid.containment.configureRequested(Plasmoid)
    }
    Component.onCompleted: Plasmoid.setInternalAction("configure", configAction)
}
