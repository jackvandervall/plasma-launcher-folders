/*
    SPDX-FileCopyrightText: 2011 Martin Gräßlin <mgraesslin@kde.org>
    SPDX-FileCopyrightText: 2012 Marco Martin <mart@kde.org>
    SPDX-FileCopyrightText: 2015-2018 Eike Hein <hein@kde.org>
    SPDX-FileCopyrightText: 2021 Mikel Johnson <mikel5764@gmail.com>
    SPDX-FileCopyrightText: 2021 Noah Davis <noahadvs@gmail.com>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import org.kde.ksvg as KSvg
import org.kde.plasma.plasmoid
import org.kde.plasma.workspace.trianglemousefilter

FocusScope {
    id: root

    property real preferredSideBarWidth: implicitSideBarWidth
    property real preferredSideBarHeight: implicitSideBarHeight
    // default for first run, to fit everything on the default sidebar
    // Plasma only resizes based on implicit size on first run
    property real initialSideBarHeight: {
        const sB = sideBarLoader.item as KickoffListView
        return sB.calculateTotalHeightForContentHeight(sB.view.contentHeight)
    }

    property alias sideBarComponent: sideBarLoader.sourceComponent
    property alias sideBarItem: sideBarLoader.item
    property alias contentAreaComponent: contentAreaLoader.sourceComponent
    property alias contentAreaItem: contentAreaLoader.item
    readonly property alias contentAreaLoader: contentAreaLoader

    property alias implicitSideBarWidth: sideBarLoader.implicitWidth
    property alias implicitSideBarHeight: sideBarLoader.implicitHeight

    // Clean layout: shown above the content area, instead of the sidebar
    property Component pageBarComponent: null
    readonly property Item pageBar: pageBarLoader.item
    readonly property bool clean: kickoff.cleanLayout && pageBarComponent !== null
    readonly property real pageBarHeight: clean ? pageBarLoader.implicitHeight + Kirigami.Units.largeSpacing : 0
    readonly property real pageBarBaseHeight: clean ? (pageBar?.baseHeight ?? 0) + Kirigami.Units.largeSpacing : 0
    // page bar and content area together
    readonly property alias contentPane: contentPane

    implicitWidth: clean ? contentAreaLoader.implicitWidth + kickoff.pagePadding * 2
        : preferredSideBarWidth + separator.implicitWidth + contentAreaLoader.implicitWidth
    implicitHeight: clean ? pageBarBaseHeight + contentAreaLoader.implicitHeight : Math.max(preferredSideBarHeight, contentAreaLoader.implicitHeight, Math.min(initialSideBarHeight, Math.round(Screen.desktopAvailableHeight * 0.75)))

    Component.onCompleted: {
        // break binding so later category changes on first run don't change kickoff's size
        initialSideBarHeight = initialSideBarHeight
    }


    TriangleMouseFilter {
        id: sideBarFilter
        visible: !root.clean
        active: Plasmoid.configuration.switchCategoryOnHover
        anchors {
            top: parent.top
            left: parent.left
            bottom: parent.bottom
        }
        LayoutMirroring.enabled: kickoff.sideBarOnRight
        implicitWidth: root.clean ? 0 : root.preferredSideBarWidth
        implicitHeight: root.preferredSideBarHeight
        edge: kickoff.sideBarOnRight ? Qt.LeftEdge : Qt.RightEdge
        blockFirstEnter: true
        Loader {
            id: sideBarLoader
            anchors.fill: parent
            // When positioned after the content area, Tab should go to the start of the footer focus chain
            Keys.onTabPressed: event => {
                (kickoff.paneSwap ? kickoff.footer.nextItemInFocusChain() : contentAreaLoader)
                    .forceActiveFocus(Qt.TabFocusReason);
            }
            Keys.onBacktabPressed: event => {
                (kickoff.paneSwap ? contentAreaLoader : kickoff.header.pinButton)
                    .forceActiveFocus(Qt.BacktabFocusReason);
            }
            Keys.onLeftPressed: event => {
                if (kickoff.sideBarOnRight) {
                    contentAreaLoader.forceActiveFocus();
                }
            }
            Keys.onRightPressed: event => {
                if (!kickoff.sideBarOnRight) {
                    contentAreaLoader.forceActiveFocus();
                }
            }
            Keys.onUpPressed: event => {
                kickoff.header.nextItemInFocusChain()
                    .forceActiveFocus(Qt.BacktabFocusReason);
            }
            Keys.onDownPressed: event => {
                (kickoff.paneSwap ? kickoff.footer.leaveButtons.nextItemInFocusChain() : kickoff.footer.tabBar)
                    .forceActiveFocus(Qt.TabFocusReason);
            }
        }
    }
    KSvg.SvgItem {
        id: separator
        visible: !root.clean
        anchors {
            top: parent.top
            left: sideBarFilter.right
            bottom: parent.bottom
        }
        LayoutMirroring.enabled: kickoff.sideBarOnRight
        implicitWidth: naturalSize.width
        implicitHeight: implicitWidth
        elementId: "vertical-line"
        svg: KickoffSingleton.lineSvg
    }
    FocusScope {
        id: contentPane
        focus: true
        anchors {
            top: parent.top
            left: root.clean ? parent.left : separator.right
            right: parent.right
            bottom: parent.bottom
        }
        LayoutMirroring.enabled: kickoff.sideBarOnRight

        Loader {
            id: pageBarLoader
            active: root.clean
            visible: active
            sourceComponent: root.pageBarComponent
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                // in line with the icons rather than with the edge of their cells
                leftMargin: kickoff.pagePadding + Kirigami.Units.gridUnit
                rightMargin: kickoff.pagePadding + Kirigami.Units.gridUnit
            }
            Keys.onTabPressed: event => {
                contentAreaLoader.forceActiveFocus(Qt.TabFocusReason)
            }
            Keys.onBacktabPressed: event => {
                kickoff.searchField.forceActiveFocus(Qt.BacktabFocusReason)
            }
        }

        Loader {
            id: contentAreaLoader
            focus: true
            anchors {
                fill: parent
                topMargin: root.pageBarHeight
                leftMargin: root.clean ? kickoff.pagePadding : 0
                rightMargin: root.clean ? kickoff.pagePadding : 0
            }
            LayoutMirroring.enabled: kickoff.sideBarOnRight
            // When positioned after the sidebar, Tab should go to the start of the footer focus chain
            Keys.onTabPressed: event => {
                (kickoff.paneSwap ? sideBarLoader : kickoff.footer.nextItemInFocusChain())
                    .forceActiveFocus(Qt.TabFocusReason)
            }
            Keys.onBacktabPressed: event => {
                (root.clean ? pageBarLoader : kickoff.paneSwap ? kickoff.header.avatar : sideBarLoader)
                    .forceActiveFocus(Qt.BacktabFocusReason)
            }
            Keys.onLeftPressed: event => {
                if (!kickoff.sideBarOnRight && !root.clean) {
                    sideBarLoader.forceActiveFocus();
                }
            }
            Keys.onRightPressed: event => {
                if (kickoff.sideBarOnRight && !root.clean) {
                    sideBarLoader.forceActiveFocus();
                }
            }
            Keys.onUpPressed: event => {
                (root.clean ? pageBarLoader : kickoff.searchField).forceActiveFocus(Qt.BacktabFocusReason);
            }
            Keys.onDownPressed: event => {
                (kickoff.paneSwap ? kickoff.footer.tabBar : kickoff.footer.leaveButtons.nextItemInFocusChain())
                    .forceActiveFocus(Qt.TabFocusReason)
            }
        }
    }
}
