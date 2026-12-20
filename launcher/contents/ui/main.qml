/*
    SPDX-FileCopyrightText: 2011 Martin Gräßlin <mgraesslin@kde.org>
    SPDX-FileCopyrightText: 2012 Gregor Taetzner <gregor@freenet.de>
    SPDX-FileCopyrightText: 2012 Marco Martin <mart@kde.org>
    SPDX-FileCopyrightText: 2013 David Edmundson <davidedmundson@kde.org>
    SPDX-FileCopyrightText: 2015 Eike Hein <hein@kde.org>
    SPDX-FileCopyrightText: 2021 Mikel Johnson <mikel5764@gmail.com>
    SPDX-FileCopyrightText: 2021 Noah Davis <noahadvs@gmail.com>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.ksvg as KSvg
import org.kde.plasma.components as PC3
import org.kde.plasma.private.kicker as Kicker
import org.kde.kirigami as Kirigami
import QtQuick.Dialogs as Dialogs

import "code/tools.js" as Tools

PlasmoidItem {
    id: kickoff

    width: Kirigami.Units.iconSizes.huge
    height: Kirigami.Units.iconSizes.huge

    switchWidth: fullRepresentationItem ? fullRepresentationItem.Layout.minimumWidth : Kirigami.Units.iconSizes.huge * 10
    switchHeight: fullRepresentationItem ? fullRepresentationItem.Layout.minimumHeight : Kirigami.Units.iconSizes.huge * 10

    // The properties are defined here instead of the singleton because each
    // instance of Kickoff requires different instances of these properties

    readonly property bool inPanel: [
        PlasmaCore.Types.TopEdge,
        PlasmaCore.Types.RightEdge,
        PlasmaCore.Types.BottomEdge,
        PlasmaCore.Types.LeftEdge,
    ].includes(Plasmoid.location)
    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical

    // Clean layout: no sidebar; see PageBar.qml
    readonly property bool cleanLayout: Plasmoid.configuration.cleanLayout
    readonly property real pagePadding: Math.round(Kirigami.Units.gridUnit * 1.5)
    readonly property int gridColumnCount: !cleanLayout ? minimumGridRowCount : (minimumGridRowCount < 4 ? 4 : 6)

    // Used to prevent the width from changing frequently when the scrollbar appears or disappears
    readonly property bool mayHaveGridWithScrollBar: Plasmoid.configuration.applicationsDisplay === 0
        || (Plasmoid.configuration.favoritesDisplay === 0 && kickoff.rootModel.favoritesModel.count > gridColumnCount * minimumGridRowCount)

    //BEGIN Models
    readonly property Kicker.RootModel rootModel: Kicker.RootModel {
        autoPopulate: false

        // TODO: appletInterface property now can be ported to "applet" and have the real Applet* assigned directly
        appletInterface: kickoff

        appNameFormat: Plasmoid.configuration.appNameFormat
        flat: true // have categories, but no subcategories
        sorted: Plasmoid.configuration.alphaSort
        showSeparators: !sorted && Plasmoid.configuration.applicationsDisplay != 0
        showRootSeparator: true
        showTopLevelItems: true

        showAllApps: true
        showAllAppsCategorized: false
        showRecentApps: false
        showRecentDocs: false
        showPowerSession: false
        showFavoritesPlaceholder: true
        highlightNewlyInstalledApps: Plasmoid.configuration.highlightNewlyInstalledApps

        Component.onCompleted: {
            favoritesModel.initForClient("org.kde.plasma.kickoff.favorites.instance-" + Plasmoid.id)

            if (!Plasmoid.configuration.favoritesPortedToKAstats) {
                if (favoritesModel.count < 1) {
                    favoritesModel.portOldFavorites(Plasmoid.configuration.favorites);
                }
                Plasmoid.configuration.favoritesPortedToKAstats = true;
            }
        }
    }

    readonly property Kicker.RunnerModel runnerModel: Kicker.RunnerModel {
        query: kickoff.searchField ? kickoff.searchField.text : ""
        onRequestUpdateQuery: query => {
            if (kickoff.searchField) {
                kickoff.searchField.text = query;
            }
        }
        appletInterface: kickoff
        mergeResults: true
        favoritesModel: kickoff.rootModel.favoritesModel
    }

    readonly property Kicker.ComputerModel computerModel: Kicker.ComputerModel {
        appletInterface: kickoff
        favoritesModel: kickoff.rootModel.favoritesModel
        systemApplications: Plasmoid.configuration.systemApplications
        Component.onCompleted: {
            //systemApplications = Plasmoid.configuration.systemApplications;
        }
    }

    readonly property alias recentUsageModel: recentUsageModel
    Kicker.RecentUsageModel {
        id: recentUsageModel
        favoritesModel: kickoff.rootModel.favoritesModel
    }

    readonly property alias frequentUsageModel: frequentUsageModel
    Kicker.RecentUsageModel {
        id: frequentUsageModel
        favoritesModel: kickoff.rootModel.favoritesModel
        ordering: 1 // Popular / Frequently Used
    }
    //END

    //BEGIN UI elements
    // Set in FullRepresentation.qml
    property Item header: null

    // Set in Header.qml
    // QTBUG Using PC3.TextField as type makes assignment fail
    // "Cannot assign QObject* to TextField_QMLTYPE_8*"
    property Item searchField: null

    // Set in FullRepresentation.qml, ApplicationPage.qml, PlacesPage.qml
    property Item sideBar: null // is null when searching
    property Item contentArea: null // is searchView when searching

    // Set in NormalPage.qml
    property Item footer: null

    // True when central pane (and header) LayoutMirroring diverges from global
    // LayoutMirroring, in order to achieve the desired sidebar position
    readonly property bool paneSwap: !cleanLayout && Plasmoid.configuration.paneSwap
    readonly property bool sideBarOnRight: (Application.layoutDirection == Qt.RightToLeft) != paneSwap
    // References to items according to their focus chain order
    readonly property Item firstHeaderItem: header ? (cleanLayout ? searchField : paneSwap ? header.pinButton : header.avatar) : null
    readonly property Item lastHeaderItem: header ? (cleanLayout ? searchField : paneSwap ? header.avatar : header.pinButton) : null
    readonly property Item firstCentralPane: paneSwap ? contentArea : sideBar
    readonly property Item lastCentralPane: paneSwap ? sideBar : contentArea

    // Favourite folders (added for folder support)
    property Item folderOverlay: null
    // Favourites selected with Ctrl+click or a box: apps (by favourite id) and folders (by folder id)
    property var selectedApps: []
    property var selectedFolders: []
    readonly property int selectionCount: selectedApps.length + selectedFolders.length
    property bool groupDropHint: false // a group of them is dragged where letting go asks what to do
    function isSelected(appId: string): bool {
        return appId !== "" && selectedApps.includes(appId)
    }
    function isFolderSelected(folderId: string): bool {
        return folderId !== "" && selectedFolders.includes(folderId)
    }
    function toggleSelected(appId: string): void {
        if (appId !== "") {
            selectedApps = isSelected(appId) ? selectedApps.filter(a => a !== appId) : selectedApps.concat([appId])
        }
    }
    function toggleSelectedFolder(folderId: string): void {
        if (folderId !== "") {
            selectedFolders = isFolderSelected(folderId) ? selectedFolders.filter(f => f !== folderId) : selectedFolders.concat([folderId])
        }
    }
    function setSelection(apps: var, folderIds: var): void {
        selectedApps = apps
        selectedFolders = folderIds
    }
    function clearSelection(): void {
        if (selectionCount > 0) {
            setSelection([], [])
        }
    }
    // The selected apps plus the apps in the selected folders
    function selectionAppIds(): var {
        const ids = selectedApps.slice()
        for (const folderId of selectedFolders) {
            for (const appId of (folders.find(folderId)?.apps ?? [])) {
                if (!ids.includes(appId)) {
                    ids.push(appId)
                }
            }
        }
        return ids
    }
    // "2 apps, 1 folder"
    function selectionTitle(): string {
        const parts = []
        const places = selectedApps.filter(a => a.startsWith("file:")).length
        const apps = selectedApps.length - places
        if (apps > 0) {
            parts.push(i18np("1 app", "%1 apps", apps))
        }
        if (places > 0) {
            parts.push(i18np("1 place", "%1 places", places))
        }
        if (selectedFolders.length > 0) {
            parts.push(i18np("1 folder", "%1 folders", selectedFolders.length))
        }
        return parts.join(", ")
    }
    // Delete key: removes selected apps from Favourites right away. With folders in the selection it
    // asks first, at the given item, because that would also remove the apps inside them.
    function deleteSelection(anchor: Item): void {
        if (selectedFolders.length > 0) {
            ActionMenu.plasmoid = kickoff
            ActionMenu.menu.visualParent = anchor
            ActionMenu.actionList = folders.selectionActions(selectionAppIds(), selectedFolders.slice(), selectionTitle())
            ActionMenu.menu.openRelative()
        } else if (selectedApps.length > 0) {
            folders.unfavorite(selectedApps.slice())
            clearSelection()
        }
    }
    onExpandedChanged: if (!kickoff.expanded) { clearSelection(); openedByDrag = false }

    // Opened by dragging something from another app over the button: that app keeps the focus, so
    // the launcher would close as soon as the drag leaves the button. Stay open while the drag is
    // over the button or the launcher; close a moment after it goes elsewhere or is dropped elsewhere.
    property bool openedByDrag: false
    property bool externalDragInside: false
    property bool dragOverButton: false
    Timer {
        id: dragStayTimer
        interval: 1200
        repeat: true
        running: kickoff.openedByDrag
        property int away: 0
        onRunningChanged: away = 0
        onTriggered: {
            if (kickoff.externalDragInside || kickoff.dragOverButton) {
                away = 0
            } else if (++away >= 2) {
                kickoff.openedByDrag = false
                kickoff.expanded = false
            }
        }
    }
    // after a drop in the launcher: stay open to show the result, then behave normally
    function externalDropDone(): void {
        externalDragInside = false
        openedByDrag = false
    }

    // The ⋯ menu (and in the classic layout, the configure button): shortcuts, the sidebar, settings
    signal shortcutsRequested()
    // the height of the search field: the bottom bar's avatar and buttons match it
    readonly property real cleanBarHeight: searchField?.height || Kirigami.Units.gridUnit * 2
    function openLauncherMenu(button: Item): void {
        const actions = []
        if (cleanLayout) {
            actions.push({ text: i18nc("@action:inmenu", "Shortcuts"), icon: "input-keyboard", actionId: "_launcher_shortcuts" })
        }
        actions.push(
            { text: i18nc("@action:inmenu the classic layout, with categories on the left", "Show Sidebar"), icon: "sidebar-expand-left",
              checkable: true, checked: !cleanLayout, actionId: "_launcher_sidebar" },
            { type: "separator" },
            { text: i18nc("@action:inmenu", "Configure…"), icon: "configure", actionId: "_launcher_configure" },
        )
        ActionMenu.plasmoid = kickoff
        ActionMenu.menu.visualParent = button
        ActionMenu.actionList = actions
        ActionMenu.menu.openRelative()
    }
    function launcherAction(actionId: string): void {
        if (actionId === "_launcher_shortcuts") {
            shortcutsRequested()
        } else if (actionId === "_launcher_sidebar") {
            Plasmoid.configuration.cleanLayout = !Plasmoid.configuration.cleanLayout
        } else if (actionId === "_launcher_configure") {
            Plasmoid.internalAction("configure").trigger()
        }
    }

    // Pick a folder to pin in Places (right-click on empty space in Favourites)
    function pickPlace(): void {
        placeDialog.open()
    }
    Dialogs.FolderDialog {
        id: placeDialog
        title: i18nc("@title:window", "Add a Folder to Places")
        onAccepted: {
            const u = String(selectedFolder)
            if (u.startsWith("file:") && !kickoff.rootModel.favoritesModel.isFavorite(u)) {
                kickoff.rootModel.favoritesModel.addFavorite(u)
            }
        }
    }

    readonly property FolderStore folders: FolderStore {
        favoritesModel: kickoff.rootModel.favoritesModel
    }

    readonly property Item dragSource: Item {
        id: dragSource // BUG 449426
        property Item sourceItem
        Drag.dragType: Drag.Automatic
        Drag.supportedActions: Qt.CopyAction | Qt.LinkAction | Qt.MoveAction
    }
    //END

    //BEGIN Metrics
    readonly property KSvg.FrameSvgItem backgroundMetrics: KSvg.FrameSvgItem {
        // Inset defaults to a negative value when not set by margin hints
        readonly property real leftPadding: Math.round(margins.left - Math.max(inset.left, 0))
        readonly property real rightPadding: Math.round(margins.right - Math.max(inset.right, 0))
        readonly property real topPadding: Math.round(margins.top - Math.max(inset.top, 0))
        readonly property real bottomPadding: Math.round(margins.bottom - Math.max(inset.bottom, 0))
        readonly property real spacing: Math.round(leftPadding)
        visible: false
        imagePath: Plasmoid.formFactor === PlasmaCore.Types.Planar ? "widgets/background" : "dialogs/background"
    }

    // This is here rather than in the singleton with the other metrics items
    // because the list delegate's height depends on a configuration setting
    // and the singleton can't access those
    readonly property real listDelegateHeight: listDelegate.height
    KickoffListDelegate {
        id: listDelegate
        visible: false
        enabled: false
        model: null
        index: -1
        text: "asdf"
        url: ""
        decoration: "start-here-kde"
        description: "asdf"
        action: null
        indicator: null
    }

    // Used to show smaller Kickoff on small screens
    readonly property int minimumGridRowCount: Math.min(Screen.desktopAvailableWidth, Screen.desktopAvailableHeight) * Screen.devicePixelRatio < KickoffSingleton.gridCellSize * 4 + (fullRepresentationItem ? fullRepresentationItem.normalPage.preferredSideBarWidth : KickoffSingleton.gridCellSize * 2) ? 2 : 4
    //END

    Plasmoid.icon: Plasmoid.configuration.icon

    //BEGIN Task-style button and centred, floating popup
    readonly property bool taskStyleButton: inPanel && Plasmoid.configuration.taskStyleButton

    // Use the full panel thickness, like the Task Manager does
    Plasmoid.constraintHints: taskStyleButton ? Plasmoid.CanFillArea : Plasmoid.NoHint

    // The popup window and the open-button highlight belong to Plasma's CompactApplet,
    // so they are adjusted from here; turning an option off restores Plasma's own values.
    readonly property var popupWindow: inPanel ? (fullRepresentationItem?.Window.window ?? null) : null
    readonly property bool canAdjustPopup: popupWindow !== null && popupWindow.objectName === "popupWindow"
    readonly property Item panelItem: compactRepresentationItem?.Window.window?.contentItem ?? null
    readonly property Item compactApplet: {
        let item = compactRepresentationItem
        while (item && item.objectName !== "org.kde.desktop-CompactApplet") {
            item = item.parent
        }
        return item ?? null
    }

    Binding {
        target: kickoff.popupWindow
        property: "margin"
        value: Kirigami.Units.largeSpacing
        when: kickoff.canAdjustPopup && Plasmoid.configuration.floatingPopup
    }
    Binding {
        target: kickoff.popupWindow
        property: "visualParent"
        value: kickoff.panelItem // centred over the panel instead of over the button
        when: kickoff.canAdjustPopup && kickoff.panelItem !== null && Plasmoid.configuration.centerPopup
    }
    // Plasma's own resize edge (just outside the launcher) is handled by KWin, which keeps the other
    // edge in place and doesn't centre the launcher afterwards. While it is open, check now and then
    // whether it is still centred above the panel and if not, hand the popup its anchor again: KWin
    // ignores that during the drag and applies it once you let go.
    Timer {
        id: recenterTimer
        interval: 500
        repeat: true
        running: kickoff.expanded && kickoff.canAdjustPopup && kickoff.panelItem !== null && Plasmoid.configuration.centerPopup
        property string lastTry: ""
        property int tries: 0
        onTriggered: {
            const w = kickoff.popupWindow
            const panel = kickoff.panelItem
            const panelWindow = panel.Window.window
            if (!w || !panelWindow) {
                return
            }
            const panelCentre = panelWindow.x + panel.mapToItem(null, panel.width / 2, 0).x
            const offBy = Math.abs(w.x + w.width / 2 - panelCentre)
            const geometry = w.x + "," + w.width
            // a few tries per size and place, then leave it (e.g. it's held in by the screen edge)
            tries = geometry === lastTry ? tries + 1 : 0
            lastTry = geometry
            if (offBy > 2 && tries < 3) {
                w.visualParent = kickoff.compactRepresentationItem
                w.visualParent = panel
            }
        }
    }

    Binding {
        target: kickoff.compactApplet?.expandedFeedback ?? null
        property: "visible"
        value: false
        when: kickoff.taskStyleButton && (kickoff.compactApplet?.expandedFeedback ?? null) !== null
    }
    //END

    preferredRepresentation: compactRepresentation

    fullRepresentation: FullRepresentation { focus: true }

    // Only exists because the default CompactRepresentation doesn't:
    // - open on drag
    // - allow defining a custom drop handler
    // - expose the ability to show text below or beside the icon
    // TODO remove once it gains those features
    compactRepresentation: MouseArea {
        id: compactRoot

        // Taken from DigitalClock to ensure uniform sizing when next to each other
        readonly property bool tooSmall: Plasmoid.formFactor === PlasmaCore.Types.Horizontal && Math.round(2 * (compactRoot.height / 5)) <= Kirigami.Theme.smallFont.pixelSize

        readonly property bool shouldHaveIcon: Plasmoid.formFactor === PlasmaCore.Types.Vertical || Plasmoid.icon !== ""
        readonly property bool shouldHaveLabel: Plasmoid.formFactor !== PlasmaCore.Types.Vertical && Plasmoid.configuration.menuLabel !== ""

        readonly property int iconSize: Kirigami.Units.iconSizes.large

        readonly property bool taskStyle: kickoff.taskStyleButton
        // When the button is the first thing on the panel, move it into the corner: use the
        // panel's own padding, minus the gap there is between icons. (Clicks in the corner
        // itself already reach the button, Plasma takes care of that.)
        property real edgeShift: 0
        function updateEdgeShift(): void {
            const hints = Plasmoid.containmentDisplayHints
            const x = mapToItem(null, 0, 0).x
            const applies = taskStyle && !kickoff.vertical && !mirroredLayout && !shouldHaveLabel
                && !(hints & PlasmaCore.Types.ContainmentPrefersFloatingApplets)
                && x > 0 && x <= Kirigami.Units.gridUnit
            edgeShift = applies ? Math.max(0, Math.round(x - Kirigami.Units.smallSpacing / 2)) : 0
        }
        readonly property bool mirroredLayout: Application.layoutDirection === Qt.RightToLeft
        onTaskStyleChanged: Qt.callLater(updateEdgeShift)
        onHeightChanged: Qt.callLater(updateEdgeShift)
        onEntered: updateEdgeShift()
        Timer {
            // once the panel has laid out its widgets
            interval: 500
            running: true
            onTriggered: compactRoot.updateEdgeShift()
        }

        readonly property bool highlighted: containsMouse || compactDragArea.containsDrag

        // same lookup as the Task Manager: "south-hover" if the theme has it, else "hover"
        function taskPrefix(state: string): var {
            switch (Plasmoid.location) {
            case PlasmaCore.Types.LeftEdge:
                return ["west-" + state, state]
            case PlasmaCore.Types.TopEdge:
                return ["north-" + state, state]
            case PlasmaCore.Types.RightEdge:
                return ["east-" + state, state]
            default:
                return ["south-" + state, state]
            }
        }

        readonly property var sizing: {
            const displayedIcon = imageFallback.visible ? imageFallback : (buttonIcon.valid ? buttonIcon : buttonIconFallback);

            let impWidth = 0;
            if (shouldHaveIcon) {
                impWidth += displayedIcon.width;
            }
            if (shouldHaveLabel) {
                impWidth += labelTextField.contentWidth + labelTextField.Layout.leftMargin + labelTextField.Layout.rightMargin;
            }
            const impHeight = displayedIcon.height > 0 ? displayedIcon.height : iconSize

            // at least square, but can be wider/taller
            if (taskStyle) {
                // same cell size as an icon-only task
                if (kickoff.vertical) {
                    return {
                        preferredWidth: iconSize,
                        preferredHeight: width + taskMargins.margins.top + taskMargins.margins.bottom
                    };
                }
                return {
                    preferredWidth: shouldHaveLabel
                        ? impWidth + taskMargins.margins.left + taskMargins.margins.right
                        : height + taskMargins.margins.left + taskMargins.margins.right - edgeShift,
                    preferredHeight: iconSize
                };
            }
            if (kickoff.inPanel) {
                if (kickoff.vertical) {
                    return {
                        preferredWidth: iconSize,
                        preferredHeight: impHeight
                    };
                } else { // horizontal
                    return {
                        preferredWidth: impWidth,
                        preferredHeight: iconSize
                    };
                }
            } else {
                return {
                    preferredWidth: impWidth,
                    preferredHeight: Kirigami.Units.iconSizes.small,
                };
            }
        }

        implicitWidth: iconSize
        implicitHeight: iconSize

        Layout.preferredWidth: sizing.preferredWidth
        Layout.preferredHeight: sizing.preferredHeight
        Layout.minimumWidth: Layout.preferredWidth
        Layout.minimumHeight: Layout.preferredHeight

        hoverEnabled: true

        property bool wasExpanded

        Accessible.name: Plasmoid.title
        Accessible.role: Accessible.Button

        onPressed: wasExpanded = kickoff.expanded
        onClicked: kickoff.expanded = !wasExpanded

        DropArea {
            id: compactDragArea
            anchors.fill: parent
            onEntered: drag => {
                if (drag.hasUrls) {
                    expandOnDragTimer.start()
                }
            }
            onContainsDragChanged: kickoff.dragOverButton = containsDrag
            onExited: expandOnDragTimer.stop()
            // a folder (or file) dropped on the button becomes a shortcut in Places
            onDropped: drop => {
                expandOnDragTimer.stop()
                for (const url of drop.urls ?? []) {
                    const u = String(url)
                    if (u.startsWith("file:") && !kickoff.rootModel.favoritesModel.isFavorite(u)) {
                        kickoff.rootModel.favoritesModel.addFavorite(u)
                    }
                }
                drop.accept(Qt.CopyAction)
            }
        }

        Timer {
            id: expandOnDragTimer
            // this is an interaction and not an animation, so we want it as a constant
            interval: 250
            onTriggered: {
                kickoff.openedByDrag = true
                kickoff.expanded = true
            }
        }

        KSvg.FrameSvgItem {
            id: taskMargins
            visible: false
            imagePath: "widgets/tasks"
            prefix: compactRoot.taskPrefix("normal")
        }

        KSvg.FrameSvgItem {
            anchors.fill: parent
            anchors.leftMargin: -compactRoot.edgeShift
            visible: compactRoot.taskStyle && (kickoff.expanded || compactRoot.highlighted)
            imagePath: "widgets/tasks"
            prefix: compactRoot.taskPrefix(kickoff.expanded ? "focus" : "hover")
        }

        RowLayout {
            id: iconLabelRow
            anchors {
                fill: parent
                leftMargin: compactRoot.taskStyle ? taskMargins.margins.left - compactRoot.edgeShift : 0
                rightMargin: compactRoot.taskStyle ? taskMargins.margins.right : 0
                topMargin: compactRoot.taskStyle ? taskMargins.margins.top : 0
                bottomMargin: compactRoot.taskStyle ? taskMargins.margins.bottom : 0
            }
            spacing: 0

            Kirigami.Icon {
                id: buttonIcon

                Layout.fillWidth: kickoff.vertical
                Layout.fillHeight: !kickoff.vertical
                Layout.preferredWidth: kickoff.vertical ? -1 : height / (implicitHeight / implicitWidth)
                Layout.preferredHeight: !kickoff.vertical ? -1 : width * (implicitHeight / implicitWidth)
                Layout.maximumHeight: Kirigami.Units.iconSizes.huge
                Layout.maximumWidth: Kirigami.Units.iconSizes.huge
                Layout.alignment: Qt.AlignVCenter | Qt.AlignHCenter
                source: Tools.iconOrDefault(Plasmoid.formFactor, Plasmoid.icon)
                active: compactRoot.containsMouse || compactDragArea.containsDrag
                roundToIconSize: implicitHeight === implicitWidth
                visible: valid && !imageFallback.visible
            }

            Kirigami.Icon {
                id: buttonIconFallback
                // fallback is assumed to be square
                Layout.fillWidth: kickoff.vertical
                Layout.fillHeight: !kickoff.vertical
                Layout.preferredWidth: kickoff.vertical ? -1 : height
                Layout.preferredHeight: !kickoff.vertical ? -1 : width
                Layout.alignment: Qt.AlignVCenter | Qt.AlignHCenter

                source: buttonIcon.valid ? null : Tools.defaultIconName
                active: compactRoot.containsMouse || compactDragArea.containsDrag
                visible: !buttonIcon.valid && Plasmoid.icon !== "" && !imageFallback.visible
            }

            Image {
                id: imageFallback

                readonly property bool nonSquareImage: sourceSize.width != sourceSize.height

                visible: nonSquareImage && status == Image.Ready
                source: Plasmoid.icon.startsWith("/") ? "file:" + Plasmoid.icon.split("/").map(encodeURIComponent).join("/") : ""

                Layout.fillWidth: kickoff.vertical
                Layout.fillHeight: !kickoff.vertical
                Layout.preferredWidth: kickoff.vertical ? -1 : height / (implicitHeight / implicitWidth)
                Layout.preferredHeight: !kickoff.vertical ? -1 : width * (implicitHeight / implicitWidth)
                Layout.maximumHeight: kickoff.vertical ? -1 : Kirigami.Units.iconSizes.huge
                Layout.maximumWidth: kickoff.vertical ? Kirigami.Units.iconSizes.huge : -1
                Layout.alignment: Qt.AlignVCenter | Qt.AlignHCenter
                fillMode: Image.PreserveAspectFit
                mipmap: true
            }

            PC3.Label {
                id: labelTextField

                Layout.fillHeight: true
                Layout.leftMargin: Kirigami.Units.smallSpacing
                Layout.rightMargin: Kirigami.Units.smallSpacing

                text: Plasmoid.configuration.menuLabel
                textFormat: Text.StyledText
                horizontalAlignment: Text.AlignLeft
                verticalAlignment: Text.AlignVCenter
                wrapMode: Text.NoWrap
                fontSizeMode: Text.VerticalFit
                font.pixelSize: compactRoot.tooSmall ? Kirigami.Theme.defaultFont.pixelSize : Kirigami.Units.iconSizes.roundedIconSize(Kirigami.Units.gridUnit * 2)
                minimumPointSize: Kirigami.Theme.smallFont.pointSize
                visible: compactRoot.shouldHaveLabel
            }
        }
    }

    Kicker.ProcessRunner {
        id: processRunner
    }

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: i18nc("@action:inmenu launches kmenuedit", "Edit Applications…")
            icon.name: "kmenuedit"
            visible: Plasmoid.immutability !== PlasmaCore.Types.SystemImmutable
            onTriggered: processRunner.runMenuEditor()
        }
    ]

    Component.onCompleted: {
        Plasmoid.activationTogglesExpanded = true
    }
} // root
