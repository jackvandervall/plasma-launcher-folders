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
        if (!view || isFolderDrag || isFolderItemDrag) {
            return null
        }
        const pos = view.contentItem.mapFromItem(root, x, y)
        const idx = view.indexAt(pos.x, pos.y)
        if (idx < 0 || idx === draggedItem.index) {
            return null
        }
        const d = view.itemAtIndex(idx)
        if (!d || !d.model?.favoriteId) {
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

    function update(x: real, y: real): void {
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
                newMode = kickoff.folders.folderOf(appId) === combine.folderId ? "none" : "folder"
            } else {
                newMode = combine ? "combine" : "reorder"
            }
        } else if (isFolderItemDrag) {
            newMode = "none"   // never remove a folder by dragging it away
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
}
