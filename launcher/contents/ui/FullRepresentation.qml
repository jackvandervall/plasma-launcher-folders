/*
    SPDX-FileCopyrightText: 2011 Martin Gräßlin <mgraesslin@kde.org>
    SPDX-FileCopyrightText: 2012 Gregor Taetzner <gregor@freenet.de>
    SPDX-FileCopyrightText: 2012 Marco Martin <mart@kde.org>
    SPDX-FileCopyrightText: 2013 2014 David Edmundson <davidedmundson@kde.org>
    SPDX-FileCopyrightText: 2014 Sebastian Kügler <sebas@kde.org>
    SPDX-FileCopyrightText: 2021 Mikel Johnson <mikel5764@gmail.com>
    SPDX-FileCopyrightText: 2021 Noah Davis <noahadvs@gmail.com>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Templates as T
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.private.kicker as Kicker
import org.kde.kirigami as Kirigami
import org.kde.plasma.extras as PlasmaExtras

EmptyPage {
    id: root

    // kickoff is Kickoff.qml
    leftPadding: -kickoff.backgroundMetrics.leftPadding
    rightPadding: -kickoff.backgroundMetrics.rightPadding
    topPadding: 0
    bottomPadding: -kickoff.backgroundMetrics.bottomPadding
    readonly property var appletInterface: kickoff

    // The clean layout opens at its natural size (6 columns), and can be made as small as 4 columns and 2 rows
    readonly property int cleanShrinkColumns: Math.max(0, kickoff.gridColumnCount - 4)
    readonly property int cleanShrinkRows: Math.max(0, kickoff.minimumGridRowCount - 2)
    Layout.minimumWidth: implicitWidth - (kickoff.cleanLayout ? cleanShrinkColumns * KickoffSingleton.gridCellSize : 0)
    Layout.minimumHeight: {
        const stackView = normalPage.contentItem as HorizontalStackView
        const basePage = stackView.currentItem as BasePage
        const contentAreaItem = basePage.contentAreaItem as Item

        return root.calculateTotalHeightForContentHeight(
            normalPage.calculateTotalHeightForContentHeight(basePage.pageBarBaseHeight + contentAreaItem.implicitHeight))
            - (kickoff.cleanLayout ? cleanShrinkRows * KickoffSingleton.gridCellSize : 0)
    }

    property alias normalPage: normalPage
    property bool blockingHoverFocus: true
    property var interceptedPosition: null

    /* NOTE: Important things to know about keyboard input handling:
     *
     * - Key events are passed up to parent items until the end is reached.
     * Be mindful of this when using `Keys.forwardTo`.
     *
     * - Keys defaults to BeforeItem while KeyNavigation defaults to AfterItem.
     *
     * - When Keys and KeyNavigation are using the same priority, it seems like
     * the one declared first in the QML file gets priority over the other.
     *
     * - Except for Keys.onPressed, all Keys.on*Pressed signals automatically
     * set `event.accepted = true`.
     *
     * - If you do `item.forceActiveFocus()` and `item` is a focus scope, the
     * children of `item` won't necessarily get focus. It seems like
     * `forceActiveFocus()` is better for forcing a specific thing to be focused
     * while KeyNavigation is better at passing focus down to children of the
     * thing you want to focus when dealing with focus scopes.
     *
     * - KeyNavigation uses BacktabFocusReason (TabFocusReason if mirrored) for left,
     * TabFocusReason (BacktabFocusReason if mirrored) for right,
     * BacktabFocusReason for up and TabFocusReason for down.
     *
     * - KeyNavigation does not seem to respect dynamic changes to focus chain
     * rules in the reverse direction, which can lead to confusing results.
     * It is therefore safer to use Keys for items whose position in the Tab
     * order must be changed on demand. (Tested with Qt 5.15.8 on X11.)
     */

    header: Header {
        id: header
        preferredNameAndIconWidth: normalPage.preferredSideBarWidth
        Binding {
            target: kickoff
            property: "header"
            value: header
            restoreMode: Binding.RestoreBinding
        }
        // Clean layout: with a folder open this part is blurred too; a click on it closes the folder
        MouseArea {
            parent: header // the whole bar, padding included
            anchors.fill: parent
            z: 1000
            visible: kickoff.cleanLayout && (kickoff.folderOverlay?.isOpen ?? false)
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onClicked: kickoff.folderOverlay.close()
            onWheel: wheel => wheel.accepted = true
        }
    }

    contentItem: VerticalStackView {
        id: contentItemStackView
        focus: true
        movementTransitionsEnabled: true
        implicitHeight: normalPage.implicitHeight + topPadding + bottomPadding
        implicitWidth: normalPage.implicitWidth + leftPadding + rightPadding
        // Not using a component to prevent it from being destroyed
        initialItem: NormalPage {
            id: normalPage
            objectName: "normalPage"
        }

        Component {
            id: searchViewComponent
            KickoffListView {
                id: searchView
                objectName: "searchView"
                mainContentView: true
                view.leftMargin: kickoff.cleanLayout ? kickoff.pagePadding : kickoff.backgroundMetrics.leftPadding
                view.rightMargin: kickoff.cleanLayout ? kickoff.pagePadding : kickoff.backgroundMetrics.rightPadding
                // Forces the function be re-run every time runnerModel.count changes.
                // This is absolutely necessary to make the search view work reliably.
                model: kickoff.runnerModel.count ? kickoff.runnerModel.modelForRow(0) : null
                delegate: KickoffListDelegate {
                    width: view.availableWidth
                    isSearchResult: true
                }
                section.property: "group"
                activeFocusOnTab: true
                Keys.onTabPressed: event => {
                    kickoff.firstHeaderItem.forceActiveFocus(Qt.TabFocusReason);
                }
                Keys.onBacktabPressed: event => {
                    kickoff.lastHeaderItem.forceActiveFocus(Qt.BacktabFocusReason);
                }
                Keys.onUpPressed: event => {
                    kickoff.searchField.forceActiveFocus(Qt.BacktabFocusReason)
                }
                T.StackView.onStatusChanged: {
                    if (T.StackView.status === T.StackView.Activating || T.StackView.status === T.StackView.Activating) {
                        kickoff.sideBar = null
                        kickoff.contentArea = searchView
                    }
                }

                Loader {
                    anchors.centerIn: searchView.view
                    width: searchView.view.width - (Kirigami.Units.gridUnit * 4)

                    active: searchView.view.count === 0
                    visible: active
                    asynchronous: true

                    sourceComponent: PlasmaExtras.PlaceholderMessage {
                        id: emptyHint

                        iconName: "edit-none"
                        opacity: 0
                        text: i18nc("@info:status", "No matches")

                        Connections {
                            target: kickoff.runnerModel
                            function onQueryFinished() {
                                showAnimation.restart()
                            }
                        }

                        NumberAnimation {
                            id: showAnimation
                            duration: Kirigami.Units.longDuration
                            easing.type: Easing.OutCubic
                            property: "opacity"
                            target: emptyHint
                            to: 1
                        }
                    }
                }
            }
        }

        Connections {
            target: kickoff
            function onExpandedChanged() {
                if (!kickoff.expanded) {
                    root.blockingHoverFocus = true
                    root.interceptedPosition = null
                }
            }
        }

        Connections {
            target: blockHoverFocusHandler
            enabled: blockHoverFocusHandler.enabled && !root.interceptedPosition
            function onPointChanged() {
                root.interceptedPosition = blockHoverFocusHandler.point.position
            }
        }

        Connections {
            target: blockHoverFocusHandler
            enabled: blockHoverFocusHandler.enabled && root.interceptedPosition && root.blockingHoverFocus
            function onPointChanged() {
                if (blockHoverFocusHandler.point.position === root.interceptedPosition) {
                    return;
                }
                root.blockingHoverFocus = false
            }
        }

        HoverHandler {
            id: blockHoverFocusHandler
            enabled: !contentItemStackView.busy && (!root.interceptedPosition || root.blockingHoverFocus)
        }

        Keys.priority: Keys.AfterItem
        // This is here rather than root because events are implicitly forwarded
        // to parent items. Don't want to send multiple events to searchField.
        Keys.forwardTo: kickoff.searchField

        Connections {
            target: root.header
            function onSearchTextChanged() {
                if ((root.header as Header).searchText.length === 0 &&
                    contentItemStackView.currentItem.objectName !== "normalPage") {
                    contentItemStackView.reverseTransitions = true
                    contentItemStackView.replace(normalPage)
                } else if ((root.header as Header).searchText.length > 0) {
                    if (contentItemStackView.currentItem.objectName !== "searchView") {
                        contentItemStackView.reverseTransitions = false
                        contentItemStackView.replace(searchViewComponent)
                    } else {
                        contentItemStackView.contentItem.currentIndex = 0
                    }
                }
                root.blockingHoverFocus = true
                root.interceptedPosition = null
            }
        }
    }

    // Handles all drags of favourites: into folders, reorder, take out, remove.
    // Replaces upstream's "drop anywhere to remove from favourites" area.
    Loader {
        parent: root
        anchors.fill: parent
        z: 200
        active: !!kickoff.dragSource.sourceItem
        sourceComponent: FavoritesDragDispatcher {}
    }

    Component.onCompleted: {
        rootModel.refresh();
    }

    // Centred launcher: drag the left or right edge and it grows or shrinks on both sides at
    // once. The launcher sets its own width (twice what the pointer moved) and Plasma keeps it
    // centred above the panel while doing so.
    component SymmetricResizer : MouseArea {
        id: resizer
        required property int side // -1 left edge, 1 right edge
        // just inside Plasma's own resize edge, which takes the outermost pixels of the window
        parent: root
        z: 1000
        width: Kirigami.Units.smallSpacing * 2
        y: 0
        height: root.height
        visible: kickoff.cleanLayout && kickoff.canAdjustPopup && Plasmoid.configuration.centerPopup
        hoverEnabled: true
        cursorShape: Qt.SizeHorCursor
        preventStealing: true
        property real startX: 0
        property real startWidth: 0
        onPressed: mouse => {
            startX = mapToGlobal(mouse.x, 0).x
            startWidth = kickoff.popupWindow.width
        }
        onPositionChanged: mouse => {
            if (!pressed) {
                return
            }
            const w = kickoff.popupWindow
            const dx = mapToGlobal(mouse.x, 0).x - startX
            const screenWidth = w.screen ? w.screen.geometry.width : Screen.width
            const wanted = startWidth + 2 * side * dx
            w.width = Math.round(Math.max(w.minimumWidth, Math.min(screenWidth - Kirigami.Units.gridUnit * 2, wanted)))
        }
    }
    SymmetricResizer {
        side: -1
        x: Kirigami.Units.smallSpacing
    }
    SymmetricResizer {
        side: 1
        x: root.width - width - Kirigami.Units.smallSpacing
    }
}
