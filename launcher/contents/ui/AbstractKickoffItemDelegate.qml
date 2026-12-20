/*
    SPDX-FileCopyrightText: 2011 Martin Gräßlin <mgraesslin@kde.org>
    SPDX-FileCopyrightText: 2012 Gregor Taetzner <gregor@freenet.de>
    SPDX-FileCopyrightText: 2014 Sebastian Kügler <sebas@kde.org>
    SPDX-FileCopyrightText: 2015-2018 Eike Hein <hein@kde.org>
    SPDX-FileCopyrightText: 2021 Mikel Johnson <mikel5764@gmail.com>
    SPDX-FileCopyrightText: 2021 Noah Davis <noahadvs@gmail.com>
    SPDX-FileCopyrightText: 2022 Nate Graham <nate@kde.org>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Templates as T
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PC3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami
import "code/tools.js" as Tools
import org.kde.plasma.plasmoid

T.ItemDelegate {
    id: root

    enum AppNameFormat {
        NameOnly,
        GenericNameOnly,
        NameAndGenericName,
        GenericNameAndName
    }

    // model properties
    required property var model
    required property int index
    required property url url
    required property var decoration
    required property string description
    required property bool isMultilineText

    readonly property Flickable view: ListView.view ?? GridView.view
    property bool isCategoryListItem: false
    property bool removalPlaceholderActive: false
    property bool combineHover: false // another app is held over this one (drop = make a folder)

    // Favourite folders: in the top level of Favourites, a folder's first app is drawn as the folder
    readonly property string folderId: (view?.model?.isFavoritesProxy === true && view.model.folderId === "" && model)
        ? kickoff.folders.folderOf(String(model.favoriteId ?? "")) : ""
    readonly property bool isFolder: folderId !== ""
    readonly property string folderName: isFolder ? (kickoff.folders.find(folderId)?.name ?? "") : ""
    // An app in Favourites or in an open folder: can be selected with Ctrl+click
    readonly property string favoriteAppId: (view?.model?.isFavoritesProxy === true && !isFolder && model)
        ? String(model.favoriteId ?? "") : ""
    readonly property bool selected: isFolder ? kickoff.isFolderSelected(folderId)
        : favoriteAppId !== "" && kickoff.isSelected(favoriteAppId)
    // can be selected: an app in Favourites or in an open folder, or a folder
    readonly property bool selectable: isFolder || favoriteAppId !== ""
    function toggleSelected(): void {
        if (isFolder) {
            kickoff.toggleSelectedFolder(folderId)
        } else {
            kickoff.toggleSelected(favoriteAppId)
        }
    }
    // The selected apps fade while they are dragged together
    readonly property bool draggedAlong: selected && kickoff.selectionCount > 1
        && kickoff.dragSource.Drag.active && kickoff.dragSource.sourceItem?.selected === true
    opacity: draggedAlong ? 0.35 : 1
    Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
    readonly property bool inOpenFolder: view?.model?.isFavoritesProxy === true && view.model.folderId !== ""
    readonly property bool hasActionList: model && (model.favoriteId !== null || ("hasActionList" in model && model.hasActionList === true))
    property bool isSearchResult: false

    readonly property bool isSeparator: model && (model.isSeparator === true)
    property int separatorHeight: KickoffSingleton.lineSvg.horLineHeight + (2 * Kirigami.Units.smallSpacing)
    property int itemHeight: Math.max(implicitBackgroundHeight + topInset + bottomInset, implicitContentHeight + topPadding + bottomPadding)

    // a link to a folder or file in the Places row: it can't go into an app folder
    readonly property bool isPlace: favoriteAppId.startsWith("file:")
    readonly property bool dragEnabled: enabled && !isCategoryListItem && !isPlace
        && Plasmoid.immutability !== PlasmaCore.Types.SystemImmutable

    readonly property alias mouseArea: mouseArea

    readonly property bool iconAndLabelsShouldlookSelected: down && !isCategoryListItem

    readonly property bool highlightShown: ((GridView.isCurrentItem || ListView.isCurrentItem) ?? false)
        && (view?.transientHighlight !== true || view.keyboardHighlight || mouseArea.containsMouse || down)

    property bool labelTruncated: false
    property bool descriptionTruncated: false
    property bool descriptionVisible: true

    property Item dragIconItem: null

    down: mouseArea.pressed || dragHandler.active

    function openActionMenu(x = undefined, y = undefined) {
        // Right-click on one of the selected apps: actions for all of them.
        // Right-click elsewhere ends the selection.
        if (kickoff.selectionCount > 0) {
            if (selected) {
                ActionMenu.plasmoid = kickoff;
                ActionMenu.menu.visualParent = root;
                ActionMenu.actionList = kickoff.folders.selectionActions(kickoff.selectionAppIds(), kickoff.selectedFolders.slice(), kickoff.selectionTitle());
                if (x !== undefined && y !== undefined) {
                    ActionMenu.menu.open(x, y);
                } else {
                    ActionMenu.menu.openRelative();
                }
                return;
            }
            kickoff.clearSelection();
        }
        if (isFolder) {
            ActionMenu.plasmoid = kickoff;
            ActionMenu.menu.visualParent = root;
            ActionMenu.actionList = kickoff.folders.folderActions(folderId);
            if (x !== undefined && y !== undefined) {
                ActionMenu.menu.open(x, y);
            } else {
                ActionMenu.menu.openRelative();
            }
            return;
        }
        if (!hasActionList) { return; }

        let actions = Array.from(model.actionList);
        const favoriteActions = Tools.createFavoriteActions(
            i18n, //i18n() function callback
            root.view.model.favoritesModel,
            model.favoriteId,
        );
        if (favoriteActions) {
            if (actions && actions.length > 0) {
                // same logic as in kicker's fillActionMenu()
                // Insert favoriteActions after the "Add to" actions (called
                // "addLauncherActions" by libkicker)
                const firstAddToActionIndex = actions.findIndex((action) =>
                    ["addToDesktop", "addToTaskManager", "addToPanel"].includes(action?.actionId),
                );
                if (firstAddToActionIndex >= 0) {
                    actions.splice(firstAddToActionIndex, 0, ...favoriteActions);
                } else {
                    // Or at the end (with a separator) if they're not found
                    actions.push({ type: "separator" }, ...favoriteActions);
                }
            } else {
                actions = favoriteActions;
            }
        }

        // Favourite folders: "Add/Move to Folder", "Remove from Folder"
        const appId = model.favoriteId ? String(model.favoriteId) : "";
        const favModel = kickoff.rootModel.favoritesModel;
        if (appId && !appId.startsWith("file:") && kickoff.folders && (favModel.isFavorite(appId) || appId.endsWith(".desktop"))) {
            const folderActions = kickoff.folders.actionsFor(appId);
            if (folderActions.length > 0) {
                actions = (actions && actions.length > 0)
                    ? actions.concat([{ type: "separator" }], folderActions)
                    : folderActions;
            }
        }

        if (actions && actions.length > 0) {
            ActionMenu.plasmoid = kickoff;
            ActionMenu.menu.visualParent = root;
            ActionMenu.actionList = actions;
            if (x !== undefined && y !== undefined) {
                ActionMenu.menu.open(x, y);
            } else {
                ActionMenu.menu.openRelative();
            }
        }
    }

    // The default Z value for delegates is 1. The default Z value for the section delegate is 2.
    // The highlight gets a value of 3 while the drag is active and then goes back to the default value of 0.
    z: Drag.active ? 4 : 1

    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset,
                            implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: isSeparator ? separatorHeight : itemHeight

    spacing: KickoffSingleton.fontMetrics.descent

    enabled: !isSeparator && !model.disabled
    hoverEnabled: false

    text: isFolder ? folderName : (model.compactNameWrapped ?? model.compactName ?? model.displayWrapped ?? model.display)
    Accessible.role: Accessible.ListItem
    Accessible.description: root.description !== root.text ? root.description : ""
    Accessible.onPressAction: {
        root.forceActiveFocus() // trigger is focus guarded
        action.trigger()
    }

    // Using an action so that it can be replaced or manually triggered
    // using `model` () instead of `root.model` leads to errors about
    // `model` not having the trigger() function
    action: T.Action {
        onTriggered: {
            // Unless we're showing search results, eat the activation if we
            // don't have focus, to prevent the return/enter key from
            // inappropriately activating unfocused items
            // Also block activation while dragging.
            if ((!root.activeFocus && !root.isSearchResult) || dragHandler.active || touchDragHandler.active) {
                return;
            }
            root.view.currentIndex = root.index
            // if successfully triggered, close popup
            if (root.view.model.trigger && root.view.model.trigger(root.index, "", null)) {
                if (kickoff.hideOnWindowDeactivate) {
                    kickoff.expanded = false;
                }
            }
        }
    }

    // Selection keys, in Favourites and open folders:
    //   Ctrl+Space selects or unselects, Ctrl+A selects every app here,
    //   Delete removes the selected apps (or this one) from Favourites, Esc ends the selection
    Keys.onPressed: event => {
        if (root.view?.model?.isFavoritesProxy !== true) {
            return
        }
        if (event.key === Qt.Key_A && event.modifiers & Qt.ControlModifier) {
            // every app here, and in Favourites every folder too
            // (at the top level that is all of Favourites: apps, folders and Places)
            const top = root.view.model.folderId === ""
            const m = top ? root.view.model.favoritesModel : root.view.model
            const idRole = top ? root.view.model.favoriteIdRole : m.favoriteIdRole
            const ids = []
            const folderIds = []
            for (let row = 0; row < m.count; row++) {
                const id = String(m.data(m.index(row, 0), idRole) ?? "")
                const folderId = top ? kickoff.folders.folderOf(id) : ""
                if (folderId !== "") {
                    if (!folderIds.includes(folderId)) {
                        folderIds.push(folderId)
                    }
                } else if (id) {
                    ids.push(id)
                }
            }
            kickoff.setSelection(ids, folderIds)
            event.accepted = true
        } else if (event.key === Qt.Key_Delete && event.modifiers === Qt.NoModifier) {
            if (kickoff.selectionCount > 0) {
                kickoff.deleteSelection(root)
                event.accepted = true
            } else if (root.favoriteAppId !== "") {
                kickoff.folders.unfavorite([root.favoriteAppId])
                event.accepted = true
            }
        } else if (event.key === Qt.Key_Escape && kickoff.selectionCount > 0) {
            kickoff.clearSelection()
            event.accepted = true
        }
    }

    // Don't launch a focused item that isn't visibly highlighted; show it first
    Keys.onSpacePressed: event => {
        if (event.modifiers & Qt.ControlModifier && root.selectable) {
            root.toggleSelected()
        } else if (root.view?.transientHighlight === true && !root.highlightShown) {
            root.view.keyboardHighlight = true
        } else {
            event.accepted = false
        }
    }

    function performDrag(handler: DragHandler): void {
        if (!handler.active) {
            kickoff.dragSource.Drag.active = false;
            kickoff.dragSource.Drag.imageSource = "";
            kickoff.dragSource.sourceItem = null;
            return;
        }
        root.dragIconItem.grabToImage(result => {
            if (!handler.active) {
                return;
            }
            kickoff.dragSource.sourceItem = root;
            kickoff.dragSource.Drag.imageSource = result.url;
            kickoff.dragSource.Drag.mimeData = root.isFolder
                ? { "text/plain": root.folderName }
                : { "text/uri-list" : [root.url] };
            kickoff.dragSource.Drag.active = handler.active;
        });
    }

    DragHandler {
        id: dragHandler
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad | PointerDevice.Stylus
        enabled: root.dragEnabled && root.dragIconItem !== null
        target: null // Using this Item fixes drag and drop causing delegates to reset to a 0 X position and overlapping each other.

        onActiveChanged: root.performDrag(this)
    }

    DragHandler {
        id: touchDragHandler
        acceptedDevices: PointerDevice.TouchScreen
        enabled: dragHandler.enabled
        target: null
        yAxis.enabled: false

        onActiveChanged: root.performDrag(this)
    }

    MouseArea {
        id: mouseArea
        parent: root
        anchors.fill: parent
        anchors.margins: 1
        // Flickable margins are not mirrored, so disable layout mirroring
        LayoutMirroring.enabled: false
        // Only for ListView since extending margins for GridView is hard
        anchors.leftMargin: root.view instanceof ListView ? -root.view.leftMargin : anchors.margins
        anchors.rightMargin: root.view instanceof ListView ? -root.view.rightMargin : anchors.margins
        hoverEnabled: root.view
            // When the movedWithWheel condition is broken, this ensures that
            // onEntered is called again without moving the mouse.
            && !root.view.movedWithWheel
            // Fix VerticalStackView animation causing view currentIndex
            // to change while delegates are moving under the mouse cursor
            && kickoff.fullRepresentationItem && !kickoff.fullRepresentationItem.contentItem.busy && !kickoff.fullRepresentationItem.blockingHoverFocus
        acceptedButtons: Qt.LeftButton | Qt.RightButton

        onEntered: {
            // - When the movedWithKeyboard condition is broken, we do not want to
            //   select the hovered item without moving the mouse.
            // - Don't highlight separators.
            // - Don't switch category items on hover if the setting isn't enabled
            if (root.view.movedWithKeyboard || root.isSeparator
                || (root.isCategoryListItem && !Plasmoid.configuration.switchCategoryOnHover)) {
                return
            }

            // forceActiveFocus() touches multiple items, so check for
            // activeFocus first to be more efficient. Keep activeFocus
            // stable if it's on the searchField to avoid unintentional
            // activation with Space key presses.
            // Same for the folder name while it is being edited.
            if (!root.activeFocus && !kickoff.searchField?.activeFocus && !kickoff.folderOverlay?.editingName) {
                root.forceActiveFocus(Qt.MouseFocusReason)
            }
            if (root.view.transientHighlight === true) {
                root.view.keyboardHighlight = false
            }
            // No need to check currentIndex first because it's
            // built into QQuickListView::setCurrentIndex() already
            root.view.currentIndex = root.index
        }
        onPressed: mouse => {
            if (root.view.transientHighlight === true) {
                root.view.keyboardHighlight = false
            }
            // Select and focus on press to improve responsiveness and touch feedback
            root.view.currentIndex = root.index
            root.forceActiveFocus(Qt.MouseFocusReason)

            // We normally try to open right click menus on press like Qt Widgets
            if (mouse.button === Qt.RightButton) {
                root.openActionMenu(mouseX, mouseY)
            }
        }
        onClicked: mouse => {
            if (mouse.button !== Qt.LeftButton) {
                return
            }
            // Ctrl+click selects an app or folder instead of opening it
            if (mouse.modifiers & Qt.ControlModifier && root.selectable) {
                root.toggleSelected()
                return
            }
            kickoff.clearSelection()
            root.action.trigger()
        }

        TapHandler {
            acceptedDevices: PointerDevice.TouchScreen
            onLongPressed: root.openActionMenu(point.position.x, point.position.y)
        }
    }

    // Favourites: a short hint about the shortcuts, under the name if that is cut off
    readonly property string shortcutHint: {
        if (!root.selectable || !kickoff.cleanLayout) {
            return ""
        }
        const hint = kickoff.selectionCount > 0
            ? i18nc("@info:tooltip", "Ctrl+click to select · Right-click for actions")
            : i18nc("@info:tooltip", "Ctrl+click to select")
        return root.inOpenFolder ? hint + "\n" + i18nc("@info:tooltip", "Ctrl+scroll to change the size") : hint
    }

    PC3.ToolTip.text: {
        if (root.isFolder && root.shortcutHint === "") {
            return root.labelTruncated ? root.folderName : ""
        }
        if (root.shortcutHint !== "") {
            if (root.isFolder) {
                return root.labelTruncated ? root.folderName + "\n" + root.shortcutHint : root.shortcutHint
            }
            return root.labelTruncated ? (model?.display ?? "") + "\n" + root.shortcutHint : root.shortcutHint
        }
        if (root.labelTruncated) {
            return model?.display ?? ""
        } else if (root.descriptionTruncated || (!root.descriptionVisible && (root.isSearchResult
                                                                              || Plasmoid.configuration.appNameFormat > 1))) {
            return description
        }
        return ""
    }
    PC3.ToolTip.visible: mouseArea.containsMouse && PC3.ToolTip.text.length > 0
    PC3.ToolTip.delay: root.shortcutHint !== "" ? 500 : Kirigami.Units.toolTipDelay

    background: Item {
        // selected with Ctrl+click: a tinted tile with a check mark
        Rectangle {
            anchors.fill: parent
            visible: root.selected
            radius: Kirigami.Units.cornerRadius * 2
            color: Qt.alpha(Kirigami.Theme.highlightColor, 0.22)
            border.width: 1
            border.color: Qt.alpha(Kirigami.Theme.highlightColor, 0.6)

            Rectangle {
                anchors {
                    top: parent.top
                    right: parent.right
                    margins: Kirigami.Units.smallSpacing
                }
                width: Kirigami.Units.iconSizes.small
                height: width
                radius: width / 2
                color: Kirigami.Theme.highlightColor
                Kirigami.Icon {
                    anchors.centerIn: parent
                    width: parent.width - 4
                    height: width
                    source: "checkmark-symbolic"
                    color: Kirigami.Theme.highlightedTextColor
                    isMask: true
                }
            }
        }

        Loader {
            anchors.fill: parent
            active: root.highlightShown
            sourceComponent: PlasmaExtras.Highlight {
                z: (root.Drag.active ?? false) ? 3 : 0
                hovered: true

                pressed: root.down  && !root.isCategoryListItem

                active: root.view.activeFocus ||
                        (kickoff.contentArea === root && kickoff.searchField.activeFocus)
            }
        }
    }
}
