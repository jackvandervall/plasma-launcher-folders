/*
    One drop area on top of the whole launcher that handles every drag of a
    favourite (top level or inside a folder):
      - over the middle of a folder -> put the app in that folder
                                       (hold still for a moment -> the folder opens)
      - over the middle of an app   -> make a folder with both apps
      - over the edge of an item    -> reorder (folders move like apps)
      - in an open folder (dragged from inside it): inside -> reorder, outside -> take out
      - in an open folder (dragged from Favourites): inside -> drop it in at that spot,
                                       outside for a moment -> the folder closes again
      - anywhere else               -> remove from Favourites (upstream behaviour);
                                       folders are never removed this way
    Dragging one of several apps selected with Ctrl+click takes all of them along:
      - onto a folder (or into an open one) -> all go into it
      - onto another app                    -> a new folder with that app and all of them
      - out of an open folder               -> all are taken out of it
      - anywhere else                       -> the same menu as a right-click on the selection
    Drags of non-favourites are ignored so the stock drop areas handle them.

    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import org.kde.kirigami as Kirigami

DropArea {
    id: root

    readonly property Item draggedItem: kickoff.dragSource.sourceItem
    readonly property var sourceView: draggedItem?.view ?? null
    readonly property bool isFavoriteDrag: !!draggedItem && sourceView?.model?.isFavoritesProxy === true
    readonly property bool isFolderDrag: isFavoriteDrag && (sourceView?.model?.folderId ?? "") !== ""
    readonly property string appId: draggedItem?.model?.favoriteId ?? ""
    readonly property bool isFolderItemDrag: draggedItem?.isFolder === true
    readonly property Item overlay: kickoff.folderOverlay

    // Several selected apps dragged together, in Favourites order
    readonly property bool isGroupDrag: isFavoriteDrag && draggedItem?.selected === true && kickoff.selectionCount > 1
    readonly property var groupIds: {
        if (!isGroupDrag) {
            return []
        }
        const favorites = kickoff.rootModel.favoritesModel
        const order = []
        for (let row = 0; row < favorites.count; ++row) {
            order.push(String(favorites.data(favorites.index(row, 0), sourceView.model.favoriteIdRole)))
        }
        return kickoff.selectionAppIds().sort((a, b) => order.indexOf(a) - order.indexOf(b))
    }
    property point pointer: Qt.point(0, 0)

    // Reorder target, applied on drop. Nothing moves while dragging: moving rows
    // through the filtered favourites model rebuilds the grid items, which would
    // destroy the item being dragged and end the drag.
    property int moveFrom: -1
    property int moveTo: -1
    property rect markerRect: Qt.rect(0, 0, 0, 0)
    property Item combineTarget: null   // app/folder delegate whose middle is under the pointer
    property Item springTarget: null    // folder we are waiting on to open
    property string mode: ""   // "folder", "combine", "reorder", "inside", "intofolder", "takeout", "remove", "none"

    // Hold an app over a folder -> it opens (spring-loaded folders)
    Timer {
        id: springTimer
        interval: 650
        onTriggered: {
            if (root.springTarget && root.springTarget === root.combineTarget && root.overlay) {
                const folderId = root.springTarget.folderId
                root.springTarget = null
                root.setCombine(null)
                root.overlay.open(folderId, false)
            }
        }
    }

    // Dragged a favourite out of a spring-opened folder -> close it again
    Timer {
        id: closeTimer
        interval: 500
        onTriggered: {
            if (root.overlay?.isOpen && root.mode === "none") {
                root.overlay.close()
            }
        }
    }

    function setCombine(d: Item): void {
        if (combineTarget === d) {
            return
        }
        if (combineTarget) {
            combineTarget.combineHover = false
        }
        combineTarget = d
        if (d) {
            d.combineHover = true
        }
    }

    function inside(item: Item, x: real, y: real): bool {
        return !!item && item.visible && item.contains(item.mapFromItem(root, x, y))
    }

    // App delegate whose middle (icon area) is under the pointer, or null
    function combineCandidateAt(x: real, y: real): Item {
        const view = sourceView
        if (!view || isFolderDrag || (isFolderItemDrag && !isGroupDrag)) {
            return null
        }
        const pos = view.contentItem.mapFromItem(root, x, y)
        const idx = view.indexAt(pos.x, pos.y)
        if (idx < 0 || idx === draggedItem.index) {
            return null
        }
        const d = view.itemAtIndex(idx)
        if (!d || !d.model?.favoriteId || (isGroupDrag && d.selected)) {
            return null
        }
        const p = d.mapFromItem(root, x, y)
        const inMiddle = Math.abs(p.x - d.width / 2) < d.width * 0.28
                      && Math.abs(p.y - d.height * 0.4) < d.height * 0.28
        return inMiddle ? d : null
    }

    // Work out where the dragged item would land; show a line there.
    function planReorder(x: real, y: real): void {
        moveFrom = -1
        moveTo = -1
        const view = sourceView
        if (!view || view.count < 2) {
            return
        }
        const from = draggedItem.index
        const pos = view.contentItem.mapFromItem(root, x, y)
        let target = view.indexAt(pos.x, pos.y)
        let after = false
        if (target < 0) {
            // empty space after the last item -> move to the end
            const last = view.itemAtIndex(view.count - 1)
            if (!last || pos.y < last.y) {
                return
            }
            target = view.count - 1
            after = true
        } else {
            const cell = view.itemAtIndex(target)
            after = cell ? pos.x > cell.x + cell.width / 2 : false
        }
        const to = after ? (target >= from ? target : target + 1)
                         : (target > from ? target - 1 : target)
        if (to === from || to < 0) {
            return
        }
        moveFrom = from
        moveTo = to
        const cell = view.itemAtIndex(target)
        if (cell) {
            const p = cell.mapToItem(root, after ? cell.width : 0, 0)
            markerRect = Qt.rect(p.x - 1.5, p.y + cell.height * 0.1, 3, cell.height * 0.8)
        }
    }

    Rectangle {
        z: 10
        visible: root.moveFrom >= 0 && (root.mode === "reorder" || root.mode === "inside")
        x: root.markerRect.x
        y: root.markerRect.y
        width: root.markerRect.width
        height: root.markerRect.height
        radius: width / 2
        color: Kirigami.Theme.highlightColor
    }

    // How many apps are being dragged, next to the pointer
    Rectangle {
        z: 11
        visible: root.isGroupDrag && root.mode !== ""
        x: root.pointer.x + Kirigami.Units.gridUnit
        y: root.pointer.y + Kirigami.Units.gridUnit * 0.5
        width: Math.max(height, badgeRow.implicitWidth + Kirigami.Units.largeSpacing)
        height: countLabel.implicitHeight + Kirigami.Units.smallSpacing
        radius: height / 2
        color: Kirigami.Theme.highlightColor
        Row {
            id: badgeRow
            anchors.centerIn: parent
            spacing: Kirigami.Units.smallSpacing
            Text {
                id: countLabel
                text: root.groupIds.length
                color: Kirigami.Theme.highlightedTextColor
                font.weight: Font.DemiBold
            }
            // letting go here asks what to do, starting with a new folder
            Kirigami.Icon {
                visible: kickoff.groupDropHint
                anchors.verticalCenter: parent.verticalCenter
                width: Kirigami.Units.iconSizes.small
                height: width
                source: "folder-new-symbolic"
                color: Kirigami.Theme.highlightedTextColor
                isMask: true
            }
        }
    }

    function update(x: real, y: real): void {
        pointer = Qt.point(x, y)
        let newMode = "remove"
        let combine = null

        if (overlay && overlay.isOpen) {
            const inPanel = inside(overlay.panel, x, y)
            if (isFolderDrag) {
                newMode = inPanel ? "inside" : "takeout"
            } else {
                newMode = inPanel ? "intofolder" : "none"
            }
        } else if (inside(sourceView, x, y)) {
            combine = combineCandidateAt(x, y)
            if (combine && combine.isFolder) {
                newMode = "folder"
            } else {
                newMode = combine ? "combine" : "reorder"
            }
        } else if (isFolderItemDrag) {
            newMode = "none"   // never remove a folder by dragging it away
        }

        // A group is not reordered, and never removed just by letting go: ask instead
        if (isGroupDrag) {
            if (overlay && overlay.isOpen) {
                if (newMode === "inside") {
                    newMode = "none"
                }
            } else if (inside(sourceView, x, y)) {
                combine = combineCandidateAt(x, y)
                newMode = !combine ? "ask" : combine.isFolder ? "folder" : "combine"
            } else {
                newMode = "ask"
            }
            if (newMode === "folder" && groupIds.every(a => kickoff.folders.folderOf(a) === combine.folderId)) {
                newMode = "none"
            }
        } else if (newMode === "folder" && kickoff.folders.folderOf(appId) === combine.folderId) {
            newMode = "none"
        }

        setCombine(newMode === "folder" || newMode === "combine" ? combine : null)
        mode = newMode

        // spring-loaded folder: start waiting when we arrive on a folder
        if (newMode === "folder") {
            if (springTarget !== combine) {
                springTarget = combine
                springTimer.restart()
            }
        } else {
            springTarget = null
            springTimer.stop()
        }

        if (newMode === "none" && overlay?.isOpen && !isFolderDrag) {
            if (!closeTimer.running) {
                closeTimer.restart()
            }
        } else {
            closeTimer.stop()
        }

        if (overlay) {
            overlay.takeoutHint = (newMode === "takeout")
        }
        draggedItem.removalPlaceholderActive = (newMode === "remove")
        kickoff.groupDropHint = (newMode === "ask")
        if (newMode === "reorder" || newMode === "inside") {
            planReorder(x, y)
        } else {
            moveFrom = -1
            moveTo = -1
        }
    }

    function reset(): void {
        setCombine(null)
        springTarget = null
        springTimer.stop()
        closeTimer.stop()
        mode = ""
        moveFrom = -1
        moveTo = -1
        if (overlay) {
            overlay.takeoutHint = false
        }
        if (draggedItem) {
            draggedItem.removalPlaceholderActive = false
        }
        kickoff.groupDropHint = false
    }

    // Put appId at position targetIndex of the open folder's grid
    function placeInOpenFolder(id: string, targetIndex: int): void {
        const view = overlay?.folderView?.view
        const model = view?.model
        if (!model || targetIndex < 0) {
            return
        }
        for (let row = 0; row < model.count; ++row) {
            if (model.data(model.index(row, 0), model.favoriteIdRole) === id) {
                if (row !== targetIndex) {
                    model.moveRow(row, Math.min(targetIndex, model.count - 1))
                }
                return
            }
        }
    }

    onEntered: drag => {
        if (!isFavoriteDrag) {
            drag.accepted = false
            return
        }
        drag.accept(Qt.MoveAction)
        update(drag.x, drag.y)
    }

    onPositionChanged: drag => {
        if (!isFavoriteDrag) {
            return
        }
        drag.accept(Qt.MoveAction)
        update(drag.x, drag.y)
    }

    onExited: reset()

    onDropped: drop => {
        if (!isFavoriteDrag) {
            drop.accepted = false
            return
        }
        finishDrop(drop.x, drop.y)
        drop.accept(Qt.MoveAction)
    }

    // Applies the drop at (x, y)
    function finishDrop(x: real, y: real): void {
        update(x, y)
        if (isGroupDrag) {
            finishGroupDrop(x, y)
            return
        }
        const id = appId
        const combine = combineTarget
        const currentMode = mode
        const from = moveFrom, to = moveTo, view = sourceView
        reset()

        if ((currentMode === "reorder" || currentMode === "inside") && from >= 0 && to >= 0) {
            Qt.callLater(() => view.model.moveRow(from, to))
        }

        if (currentMode === "folder" && combine) {
            const folderId = combine.folderId
            Qt.callLater(() => kickoff.folders.addApp(folderId, id))
        } else if (currentMode === "combine" && combine) {
            const otherId = String(combine.model.favoriteId)
            Qt.callLater(() => {
                const folderId = kickoff.folders.create(i18n("New Folder"), [otherId, id])
                kickoff.folders.openRequested(folderId, true)
            })
        } else if (currentMode === "intofolder") {
            const folderId = overlay.folderId
            const view = overlay.folderView.view
            const pos = view.contentItem.mapFromItem(root, x, y)
            const targetIndex = view.indexAt(pos.x, pos.y)
            Qt.callLater(() => {
                kickoff.folders.addApp(folderId, id)
                Qt.callLater(() => placeInOpenFolder(id, targetIndex))
            })
        } else if (currentMode === "takeout") {
            Qt.callLater(() => kickoff.folders.removeApp(id))
        } else if (currentMode === "remove") {
            Qt.callLater(() => {
                kickoff.folders.removeApp(id)
                kickoff.rootModel.favoritesModel.removeFavorite(id)
            })
        }
    }

    function finishGroupDrop(x: real, y: real): void {
        const ids = groupIds.slice()
        const combine = combineTarget
        const currentMode = mode
        const item = draggedItem
        reset()

        if (currentMode === "folder" && combine) {
            const folderId = combine.folderId
            Qt.callLater(() => { kickoff.folders.addApps(folderId, ids); kickoff.clearSelection() })
        } else if (currentMode === "combine" && combine) {
            const otherId = String(combine.model.favoriteId)
            Qt.callLater(() => {
                kickoff.clearSelection()
                const folderId = kickoff.folders.create(i18n("New Folder"), [otherId].concat(ids))
                kickoff.folders.openRequested(folderId, true)
            })
        } else if (currentMode === "intofolder") {
            const folderId = overlay.folderId
            Qt.callLater(() => { kickoff.folders.addApps(folderId, ids); kickoff.clearSelection() })
        } else if (currentMode === "takeout") {
            Qt.callLater(() => { kickoff.folders.removeApps(ids); kickoff.clearSelection() })
        } else if (currentMode === "ask") {
            // Let go anywhere else: offer what can be done with them, where the pointer is
            const p = item.mapFromItem(root, x, y)
            Qt.callLater(() => {
                ActionMenu.plasmoid = kickoff
                ActionMenu.menu.visualParent = item
                ActionMenu.actionList = kickoff.folders.selectionActions(ids, kickoff.selectedFolders.slice(), kickoff.selectionTitle())
                ActionMenu.menu.open(p.x, p.y)
            })
        }
    }
}
