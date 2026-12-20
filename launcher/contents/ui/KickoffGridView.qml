/*
    SPDX-FileCopyrightText: 2015 Eike Hein <hein@kde.org>
    SPDX-FileCopyrightText: 2021 Mikel Johnson <mikel5764@gmail.com>
    SPDX-FileCopyrightText: 2021 Noah Davis <noahadvs@gmail.com>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Templates as T

import org.kde.plasma.components as PC3
import org.kde.plasma.extras as PlasmaExtras

import org.kde.kirigami as Kirigami

// ScrollView makes it difficult to control implicit size using the contentItem.
// Using EmptyPage instead.
EmptyPage {
    id: root
    property alias model: view.model
    property alias count: view.count
    property alias currentIndex: view.currentIndex
    property alias currentItem: view.currentItem
    property alias delegate: view.delegate
    property alias flickableToScroll: wheelHandler.target
    property alias view: view
    property bool zoomEnabled: false
    // space between a title and the icons below it, as under the Favourites title
    property real placesTitleGap: Kirigami.Units.largeSpacing * 2 + Kirigami.Units.smallSpacing / 2
    signal zoomRequested(int step)

    clip: view.height < view.contentHeight

    header: MouseArea {
        implicitHeight: KickoffSingleton.listItemMetrics.margins.top
        hoverEnabled: true
        onEntered: {
            if (containsMouse) {
                const targetIndex = view.indexAt(mouseX + view.contentX, view.contentY)
                if (targetIndex >= 0) {
                    view.currentIndex = targetIndex
                    view.forceActiveFocus(Qt.MouseFocusReason)
                }
            }
        }
    }

    footer: MouseArea {
        implicitHeight: KickoffSingleton.listItemMetrics.margins.bottom
        hoverEnabled: true
        onEntered: {
            if (containsMouse) {
                const targetIndex = view.indexAt(mouseX + view.contentX, view.height + view.contentY - 1)
                if (targetIndex >= 0) {
                    view.currentIndex = targetIndex
                    view.forceActiveFocus(Qt.MouseFocusReason)
                }
            }
        }
    }

    /* Not setting GridView as the contentItem because GridView has no way to
     * set horizontal alignment. I don't want to use leftPadding/rightPadding
     * for that because I'd have to change the implicitWidth formula and use a
     * more complicated calculation to get the correct padding.
     */
    GridView {
        id: view

        // Not storing them as properties somehow avoids a dubious warning
        // about *Binding loop detected for property "rows"*
        function availableWidth(): real {
            return width - leftMargin - rightMargin;
        }
        function availableHeight(): real {
            return height - topMargin - bottomMargin;
        }

        readonly property int columns: Math.floor(availableWidth() / cellWidth)
        property int rows
        Binding on rows {
            value: Math.floor(view.availableHeight() / view.cellHeight)
            delayed: true
        }
        property bool movedWithKeyboard: false
        property bool movedWithWheel: false
        // Favourites (top level and open folders), and apps in the clean layout: highlight an item only while it is hovered
        // or navigated to with the keyboard, instead of leaving it on the last one
        readonly property bool transientHighlight: model?.isFavoritesProxy === true
            || (kickoff.cleanLayout && ["applicationsGridView", "applicationsListView"].includes(root.objectName))
        property bool keyboardHighlight: false

        // NOTE: parent is the contentItem that Control subclasses automatically
        // create when no contentItem is set, but content is added.
        height: parent.height
        // There are lots of ways to try to center the content of a GridView
        // and many of them have bad visual flaws. This way works pretty well.
        // Not center aligning when there might be a scrollbar to keep click target positions consistent.
        anchors.horizontalCenter: undefined
        anchors.horizontalCenterOffset: if (kickoff.mayHaveGridWithScrollBar) {
            if (root.mirrored) {
                return verticalScrollBar.implicitWidth/2
            } else {
                return -verticalScrollBar.implicitWidth/2
            }
        } else {
            return 0
        }
        width: Math.min(parent.width, Math.floor((parent.width - leftMargin - rightMargin - (kickoff.mayHaveGridWithScrollBar ? verticalScrollBar.implicitWidth : 0)) / cellWidth) * cellWidth + leftMargin + rightMargin)

        states: [
            State {
                name: "centered"
                when: !kickoff.mayHaveGridWithScrollBar
                AnchorChanges {
                    target: view
                    anchors.horizontalCenter : parent.horizontalCenter
                }
            }
        ]

        Accessible.description: i18nc("@info:whatsthis Accessible description", "Grid with %1 rows, %2 columns", rows, columns) // can't use i18np here


        implicitWidth: {
            let w = view.cellWidth * kickoff.gridColumnCount + leftMargin + rightMargin
            if (kickoff.mayHaveGridWithScrollBar) {
                w += verticalScrollBar.implicitWidth
            }
            return w
        }
        implicitHeight: view.cellHeight * kickoff.minimumGridRowCount + topMargin + bottomMargin

        leftMargin: kickoff.backgroundMetrics.leftPadding
        rightMargin: kickoff.backgroundMetrics.rightPadding

        cellHeight: KickoffSingleton.gridCellSize
        cellWidth: KickoffSingleton.gridCellSize

        currentIndex: count > 0 ? 0 : -1
        focus: true
        interactive: height < contentHeight
        pixelAligned: true
        reuseItems: false // explicitly disabled because it doesn't work correctly with switching models like we do
        boundsBehavior: Flickable.StopAtBounds
        // default keyboard navigation doesn't allow focus reasons to be used
        // and eats up/down key events when at the beginning or end of the list.
        keyNavigationEnabled: false
        keyNavigationWraps: false

        highlightFollowsCurrentItem: false

        delegate: KickoffGridDelegate {
            id: itemDelegate
            width: view.cellWidth
            Accessible.role: Accessible.Cell
        }

        move: normalTransition
        moveDisplaced: normalTransition

        // Favourites: links to folders (and files) in their own row below the apps.
        // Drop a folder from Dolphin on the launcher to add one; it opens in Dolphin.
        footer: Loader {
            active: view.model?.isFavoritesProxy === true && view.model.hidePlaces === true
            width: view.width - view.leftMargin - view.rightMargin
            // only as tall as the row really is, or the apps get a scroll bar they don't need
            height: item && item.grid.count > 0 ? item.implicitHeight : 0
            sourceComponent: Column {
                readonly property alias grid: placesGrid
                visible: placesGrid.count > 0

                // Same look as the Favourites title, dimmed like "All", and at the same left edge
                Kirigami.Heading {
                    id: placesTitle
                    level: 4
                    font.weight: Font.DemiBold
                    text: i18nc("@title folder shortcuts in Favourites", "Places")
                    textFormat: Text.PlainText
                    opacity: 0.5
                    // the page's left edge (where the titles start), in this row's coordinates
                    x: {
                        // recalculate whenever the grid re-centres after a resize, not only when sizes change
                        void view.width; void view.x; void view.contentX; void view.originX; void root.width; void root.x
                        let page = root.parent
                        while (page && page.pageBar === undefined) {
                            page = page.parent
                        }
                        return parent && page?.pageBar ? parent.mapFromItem(page.pageBar, 0, 0).x : 0
                    }
                    topPadding: Kirigami.Units.gridUnit * 1.5
                    bottomPadding: root.placesTitleGap
                }
                GridView {
                    id: placesGrid
                    // what the shared item delegate expects from its view
                    readonly property bool transientHighlight: true
                    property bool keyboardHighlight: false
                    property bool movedWithKeyboard: false
                    property bool movedWithWheel: false

                    width: parent.width
                    height: Math.ceil(count / Math.max(1, Math.floor(width / cellWidth))) * cellHeight
                    interactive: false
                    cellWidth: view.cellWidth
                    cellHeight: view.cellHeight
                    currentIndex: -1
                    model: FavoritesProxy {
                        sourceModel: kickoff.rootModel.favoritesModel
                        placesOnly: true
                    }
                    delegate: KickoffGridDelegate {
                        width: placesGrid.cellWidth
                        Accessible.role: Accessible.Cell
                    }
                }
            }
        }

        // Favourites and open folders: drag across empty space to select apps and folders
        // in a box (Ctrl adds to the selection); a click on empty space clears it.
        // Lives in the content, under the items, so it only gets presses that miss them.
        MouseArea {
            id: selectionBox
            parent: view.contentItem
            enabled: view.model?.isFavoritesProxy === true && view.count > 0
            z: -1
            x: -view.leftMargin
            y: -view.topMargin
            width: view.width
            height: Math.max(view.contentHeight + view.topMargin + view.bottomMargin, view.height)
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            preventStealing: true

            property point start
            property bool dragging: false
            property var baseApps: []
            property var baseFolders: []
            readonly property rect box: Qt.rect(Math.min(start.x, mouseX), Math.min(start.y, mouseY),
                                                Math.abs(mouseX - start.x), Math.abs(mouseY - start.y))

            onPressed: mouse => {
                // right-click on empty space in Favourites: pin a folder
                if (mouse.button === Qt.RightButton) {
                    if (view.model.folderId === "") {
                        ActionMenu.plasmoid = kickoff
                        ActionMenu.menu.visualParent = selectionBox
                        ActionMenu.actionList = [{ text: i18n("Add Folder to Places…"), icon: "folder-new", actionId: "_folder_add_place" }]
                        ActionMenu.menu.open(mouse.x, mouse.y)
                    }
                    return
                }
                start = Qt.point(mouse.x, mouse.y)
                dragging = false
                const add = mouse.modifiers & Qt.ControlModifier
                baseApps = add ? kickoff.selectedApps.slice() : []
                baseFolders = add ? kickoff.selectedFolders.slice() : []
                view.forceActiveFocus(Qt.MouseFocusReason)
            }
            onPositionChanged: mouse => {
                if (!dragging && Math.hypot(mouse.x - start.x, mouse.y - start.y) < Application.styleHints.startDragDistance) {
                    return
                }
                dragging = true
                const apps = baseApps.slice()
                const folderIds = baseFolders.slice()
                // the apps, then the Places row below them
                const items = []
                for (let i = 0; i < view.count; i++) {
                    items.push(view.itemAtIndex(i))
                }
                const places = view.footerItem?.item?.grid ?? null
                for (let i = 0; places && i < places.count; i++) {
                    items.push(places.itemAtIndex(i))
                }
                for (const d of items) {
                    if (!d || !d.selectable) {
                        continue
                    }
                    // in this area's coordinates
                    const p = d.mapToItem(selectionBox, 0, 0)
                    const hit = p.x < box.x + box.width && p.x + d.width > box.x
                             && p.y < box.y + box.height && p.y + d.height > box.y
                    if (!hit) {
                        continue
                    }
                    if (d.isFolder && !folderIds.includes(d.folderId)) {
                        folderIds.push(d.folderId)
                    } else if (!d.isFolder && !apps.includes(d.favoriteAppId)) {
                        apps.push(d.favoriteAppId)
                    }
                }
                kickoff.setSelection(apps, folderIds)
            }
            onReleased: mouse => {
                if (mouse.button === Qt.RightButton) {
                    return
                }
                if (!dragging && !(mouse.modifiers & Qt.ControlModifier)) {
                    kickoff.clearSelection()
                }
                dragging = false
            }
            onCanceled: dragging = false

            Rectangle {
                visible: selectionBox.dragging
                x: selectionBox.box.x
                y: selectionBox.box.y
                width: selectionBox.box.width
                height: selectionBox.box.height
                radius: Kirigami.Units.cornerRadius
                color: Qt.alpha(Kirigami.Theme.highlightColor, 0.15)
                border.width: 1
                border.color: Qt.alpha(Kirigami.Theme.highlightColor, 0.7)
            }
        }

        Transition {
            id: normalTransition
            NumberAnimation {
                duration: Kirigami.Units.shortDuration
                properties: "x, y"
                easing.type: Easing.OutCubic
            }
        }

        PC3.ScrollBar.vertical: PC3.ScrollBar {
            id: verticalScrollBar
            parent: root
            z: 2
            height: root.height
            anchors.right: parent.right
        }

        Kirigami.WheelHandler {
            id: wheelHandler
            target: view
            filterMouseEvents: true
            // `20 * Qt.styleHints.wheelScrollLines` is the default speed.
            horizontalStepSize: 20 * Qt.styleHints.wheelScrollLines
            verticalStepSize: 20 * Qt.styleHints.wheelScrollLines

            onWheel: wheel => {
                // Ctrl+scroll: let the view's owner zoom instead (open folders use it)
                if (wheel.modifiers & Qt.ControlModifier && root.zoomEnabled) {
                    root.zoomRequested(wheel.angleDelta.y > 0 ? 1 : wheel.angleDelta.y < 0 ? -1 : 0)
                    wheel.accepted = true
                    return
                }
                view.movedWithWheel = true
                view.movedWithKeyboard = false
                movedWithWheelTimer.restart()
            }
        }

        Connections {
            target: kickoff
            function onExpandedChanged() {
                if (!kickoff.expanded) {
                    view.keyboardHighlight = false
                    view.currentIndex = 0
                    view.positionViewAtBeginning()
                }
            }
        }

        // Used to block hover events temporarily after using keyboard navigation.
        // If you have one hand on the touch pad or mouse and another hand on the keyboard,
        // it's easy to accidentally reset the highlight/focus position to the mouse position.
        Timer {
            id: movedWithKeyboardTimer
            interval: 200
            onTriggered: view.movedWithKeyboard = false
        }

        Timer {
            id: movedWithWheelTimer
            interval: 200
            onTriggered: view.movedWithWheel = false
        }

        function focusCurrentItem(event, focusReason) {
            currentItem.forceActiveFocus(focusReason)
            positionViewAtIndex(currentIndex, GridView.Contain)
            event.accepted = true
        }

        // Nothing is highlighted yet: the first key press shows where we are instead of acting on it
        function revealCurrentItem(event): bool {
            const delegate = currentItem as AbstractKickoffItemDelegate
            if (!transientHighlight || count === 0 || delegate?.highlightShown || ![Qt.Key_Return, Qt.Key_Enter, Qt.Key_Down, kickoff.searchField.activeFocus ? -1 : Qt.Key_Right].includes(event.key)) {
                return false
            }
            if (currentIndex < 0) {
                currentIndex = 0
            }
            keyboardHighlight = true
            movedWithKeyboard = true
            movedWithKeyboardTimer.restart()
            focusCurrentItem(event, Qt.TabFocusReason)
            return true
        }

        Keys.onMenuPressed: event => {
            const delegate = currentItem as AbstractKickoffItemDelegate;
            if (delegate !== null) {
                keyboardHighlight = true
                delegate.forceActiveFocus(Qt.ShortcutFocusReason)
                delegate.openActionMenu()
            }
        }

        Keys.onPressed: event => {
            if (revealCurrentItem(event)) {
                return
            }
            const targetX = currentItem ? currentItem.x : contentX
            let targetY = currentItem ? currentItem.y : contentY
            let targetIndex = currentIndex
            // supports mirroring
            const atLeft = currentIndex % columns === (Application.layoutDirection == Qt.RightToLeft ? columns - 1 : 0)
            // at the beginning of a line
            const isLeading = currentIndex % columns === 0
            // at the top of a given column and in the top row
            const atTop = currentIndex < columns
            // supports mirroring
            const atRight = currentIndex % columns === (Application.layoutDirection == Qt.RightToLeft ? 0 : columns - 1)
            // at the end of a line
            const isTrailing = currentIndex % columns === columns - 1
            // at bottom of a given column, not necessarily in the last row
            let atBottom = currentIndex >= count - columns
            // Implements the keyboard navigation described in https://www.w3.org/TR/wai-aria-practices-1.2/#grid
            if (count > 0 && (event.key == Qt.Key_Return || event.key == Qt.Key_Enter)) {
                (root.currentItem as AbstractKickoffItemDelegate).action.triggered();
                root.currentItem.forceActiveFocus(Qt.ShortcutFocusReason);
                event.accepted = true;
            } else if (count > 1) {
                switch (event.key) {
                    case Qt.Key_Left: if (!atLeft && !kickoff.searchField.activeFocus) {
                        moveCurrentIndexLeft()
                        focusCurrentItem(event, Qt.BacktabFocusReason)
                    } break
                    case Qt.Key_H: if (!atLeft && !kickoff.searchField.activeFocus && event.modifiers & Qt.ControlModifier) {
                        moveCurrentIndexLeft()
                        focusCurrentItem(event, Qt.BacktabFocusReason)
                    } break
                    case Qt.Key_Up: if (!atTop) {
                        moveCurrentIndexUp()
                        focusCurrentItem(event, Qt.BacktabFocusReason)
                    } break
                    case Qt.Key_K: if (!atTop && event.modifiers & Qt.ControlModifier) {
                        moveCurrentIndexUp()
                        focusCurrentItem(event, Qt.BacktabFocusReason)
                    } break
                    case Qt.Key_Right: if (!atRight && !kickoff.searchField.activeFocus) {
                        moveCurrentIndexRight()
                        focusCurrentItem(event, Qt.TabFocusReason)
                    } break
                    case Qt.Key_L: if (!atRight && !kickoff.searchField.activeFocus && event.modifiers & Qt.ControlModifier) {
                        moveCurrentIndexRight()
                        focusCurrentItem(event, Qt.TabFocusReason)
                    } break
                    case Qt.Key_Down: if (!atBottom) {
                        moveCurrentIndexDown()
                        focusCurrentItem(event, Qt.TabFocusReason)
                    } break
                    case Qt.Key_J: if (!atBottom && event.modifiers & Qt.ControlModifier) {
                        moveCurrentIndexDown()
                        focusCurrentItem(event, Qt.TabFocusReason)
                    } break
                    case Qt.Key_Home: if (event.modifiers === Qt.ControlModifier && currentIndex !== 0) {
                        currentIndex = 0
                        focusCurrentItem(event, Qt.BacktabFocusReason)
                    } else if (!isLeading) {
                        targetIndex -= currentIndex % columns
                        currentIndex = Math.max(targetIndex, 0)
                        focusCurrentItem(event, Qt.BacktabFocusReason)
                    } break
                    case Qt.Key_End: if (event.modifiers === Qt.ControlModifier && currentIndex !== count - 1) {
                        currentIndex = count - 1
                        focusCurrentItem(event, Qt.TabFocusReason)
                    } else if (!isTrailing) {
                        targetIndex += columns - 1 - (currentIndex % columns)
                        currentIndex = Math.min(targetIndex, count - 1)
                        focusCurrentItem(event, Qt.TabFocusReason)
                    } break
                    case Qt.Key_PageUp: if (!atTop) {
                        targetY = targetY - height + 1
                        targetIndex = indexAt(targetX, targetY)
                        // TODO: Find a more efficient, but accurate way to do this
                        while (targetIndex === -1) {
                            targetY += 1
                            targetIndex = indexAt(targetX, targetY)
                        }
                        currentIndex = Math.max(targetIndex, 0)
                        focusCurrentItem(event, Qt.BacktabFocusReason)
                    } break
                    case Qt.Key_PageDown: if (!atBottom) {
                        targetY = targetY + height - 1
                        targetIndex = indexAt(targetX, targetY)
                        // TODO: Find a more efficient, but accurate way to do this
                        while (targetIndex === -1) {
                            targetY -= 1
                            targetIndex = indexAt(targetX, targetY)
                        }
                        currentIndex = Math.min(targetIndex, count - 1)
                        focusCurrentItem(event, Qt.TabFocusReason)
                    } break
                }
            }
            movedWithKeyboard = event.accepted
            if (movedWithKeyboard) {
                keyboardHighlight = true
                movedWithKeyboardTimer.restart()
            }
        }
    }
}
