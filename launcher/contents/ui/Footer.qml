/*
 *    SPDX-FileCopyrightText: 2021 Mikel Johnson <mikel5764@gmail.com>
 *    SPDX-FileCopyrightText: 2021 Noah Davis <noahadvs@gmail.com>
 *
 *    SPDX-License-Identifier: GPL-2.0-or-later
 */

pragma ComponentBehavior: Bound

import QtQuick
import org.kde.ksvg as KSvg
import org.kde.plasma.components as PC3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami
import org.kde.kirigamiaddons.components as KirigamiComponents
import org.kde.coreaddons as KCoreAddons
import org.kde.kcmutils as KCM
import org.kde.config as KConfig

PlasmaExtras.PlasmoidHeading {
    id: root

    readonly property alias tabBar: tabBar
    property real preferredTabBarWidth: 0
    readonly property alias leaveButtons: leaveButtons

    readonly property bool clean: kickoff.cleanLayout

    contentWidth: clean ? 0 : tabBar.implicitWidth + spacing
    // clean layout: the avatar and the buttons are as tall as the search field
    contentHeight: clean ? kickoff.cleanBarHeight : leaveButtons.implicitHeight

    // We use an increased vertical padding to improve touch usability
    leftPadding: clean ? kickoff.pagePadding + Kirigami.Units.gridUnit : kickoff.backgroundMetrics.leftPadding
    rightPadding: clean ? kickoff.pagePadding + Kirigami.Units.largeSpacing : kickoff.backgroundMetrics.rightPadding
    topPadding: clean ? Kirigami.Units.largeSpacing : Kirigami.Units.smallSpacing * 2
    bottomPadding: topPadding

    topInset: 0
    leftInset: 0
    rightInset: 0
    bottomInset: 0

    spacing: kickoff.backgroundMetrics.spacing
    position: PC3.ToolBar.Footer

    // Clean layout: who is logged in, on the left
    Loader {
        active: root.clean
        anchors {
            top: parent.top
            left: parent.left
            bottom: parent.bottom
        }
        sourceComponent: Row {
            spacing: Kirigami.Units.largeSpacing

            KCoreAddons.KUser {
                id: kuser
            }
            // Your picture and name: one button that opens the user menu
            PC3.ToolButton {
                id: userButton
                height: parent.height
                // the picture fills the bar's height, like the buttons on the right
                topPadding: 0
                bottomPadding: 0
                leftPadding: 0
                rightPadding: Kirigami.Units.largeSpacing
                text: kuser.fullName || kuser.loginName
                focusPolicy: Qt.TabFocus
                down: userMenu.status === PlasmaExtras.Menu.Open || pressed
                Accessible.role: Accessible.ButtonMenu
                contentItem: Row {
                    spacing: Kirigami.Units.largeSpacing
                    KirigamiComponents.Avatar {
                        height: userButton.height - userButton.topPadding - userButton.bottomPadding
                        width: height
                        name: kuser.fullName
                        cache: false
                        source: kuser.faceIconUrl
                    }
                    PC3.Label {
                        height: parent.height
                        verticalAlignment: Text.AlignVCenter
                        text: userButton.text
                        textFormat: Text.PlainText
                    }
                }
                function openMenu(): void {
                    userMenu.visualParent = userButton
                    userMenu.openRelative()
                }
                onPressed: openMenu()
                Keys.onEnterPressed: openMenu()
                Keys.onReturnPressed: openMenu()
                Keys.onUpPressed: event => kickoff.contentArea.forceActiveFocus(Qt.BacktabFocusReason)
                Keys.onRightPressed: event => leaveButtons.nextItemInFocusChain().forceActiveFocus(Qt.TabFocusReason)
            }

            PlasmaExtras.Menu {
                id: userMenu
                placement: PlasmaExtras.Menu.TopPosedLeftAlignedPopup
                PlasmaExtras.MenuItem {
                    text: i18nc("@action:inmenu", "Account Settings")
                    icon: "system-users"
                    visible: KConfig.KAuthorized.authorizeControlModule("kcm_users")
                    onClicked: {
                        KCM.KCMLauncher.openSystemSettings("kcm_users")
                        kickoff.expanded = false
                    }
                }
                PlasmaExtras.MenuItem {
                    separator: true
                }
                PlasmaExtras.MenuItem {
                    text: i18nc("@action:inmenu", "Switch User")
                    icon: "system-switch-user"
                    visible: leaveButtons.hasAction("switch-user")
                    onClicked: {
                        kickoff.expanded = false
                        leaveButtons.triggerAction("switch-user")
                    }
                }
                PlasmaExtras.MenuItem {
                    text: i18nc("@action:inmenu", "Log Out")
                    icon: "system-log-out"
                    visible: leaveButtons.hasAction("logout")
                    onClicked: {
                        kickoff.expanded = false
                        leaveButtons.triggerAction("logout")
                    }
                }
            }
        }
    }

    PC3.TabBar {
        id: tabBar

        visible: !root.clean
        readonly property bool clean: root.clean
        onCleanChanged: currentIndex = 0 // Places is not part of the clean layout

        property real tabWidth: Math.max(applicationsTab.implicitWidth, placesTab.implicitWidth)

        focus: true

        width: root.preferredTabBarWidth > 0 ? root.preferredTabBarWidth : undefined
        implicitWidth: contentWidth + leftPadding + rightPadding
        implicitHeight: contentHeight + topPadding + bottomPadding

        // This is needed to keep the separators horizontally aligned
        leftPadding: mirrored ? root.spacing : 0
        rightPadding: !mirrored ? root.spacing : 0

        anchors {
            top: parent.top
            left: parent.left
            bottom: parent.bottom
        }

        position: PC3.TabBar.Footer

        contentItem: ListView {
            id: tabBarListView
            focus: true
            model: tabBar.contentModel
            currentIndex: tabBar.currentIndex

            spacing: tabBar.spacing
            orientation: ListView.Horizontal
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.AutoFlickIfNeeded
            snapMode: ListView.SnapToItem

            highlightMoveDuration: Kirigami.Units.longDuration
            highlightRangeMode: ListView.ApplyRange
            preferredHighlightBegin: tabBar.tabWidth
            preferredHighlightEnd: width - tabBar.tabWidth
            highlight: KSvg.FrameSvgItem {
                anchors.top: tabBarListView.contentItem.top
                anchors.bottom: tabBarListView.contentItem.bottom
                anchors.topMargin: -root.topPadding
                anchors.bottomMargin: -root.bottomPadding
                imagePath: "widgets/tabbar"
                prefix: tabBar.position === PC3.TabBar.Header ? "north-active-tab" : "south-active-tab"
            }
            keyNavigationEnabled: false
        }

        PC3.TabButton {
            id: applicationsTab
            focus: true
            width: tabBar.tabWidth
            anchors.top: tabBarListView.contentItem.top
            anchors.bottom: tabBarListView.contentItem.bottom
            anchors.topMargin: -root.topPadding
            anchors.bottomMargin: -root.bottomPadding
            icon.width: Kirigami.Units.iconSizes.smallMedium
            icon.height: Kirigami.Units.iconSizes.smallMedium
            icon.name: "applications-all-symbolic"
            text: i18nc("@title:tab kickoff sidebar tab", "Applications")
            Keys.onBacktabPressed: event => {
                (kickoff.lastCentralPane || nextItemInFocusChain(false))
                    .forceActiveFocus(Qt.BacktabFocusReason)
            }
        }
        PC3.TabButton {
            id: placesTab
            width: tabBar.tabWidth
            anchors.top: tabBarListView.contentItem.top
            anchors.bottom: tabBarListView.contentItem.bottom
            anchors.topMargin: -root.topPadding
            anchors.bottomMargin: -root.bottomPadding
            icon.width: Kirigami.Units.iconSizes.smallMedium
            icon.height: Kirigami.Units.iconSizes.smallMedium
            icon.name: "compass"
            text: i18nc("@title:tab kickoff sidebar tab", "Places") //Explore?
        }

        Connections {
            target: kickoff
            function onExpandedChanged() {
                if (!kickoff.expanded) {
                    tabBar.currentIndex = 0
                }
            }
        }

        Keys.onPressed: event => {
            const Key_Next = Application.layoutDirection === Qt.RightToLeft ? Qt.Key_Left : Qt.Key_Right
            const Key_Prev = Application.layoutDirection === Qt.RightToLeft ? Qt.Key_Right : Qt.Key_Left
            if (event.key === Key_Next) {
                if (currentIndex === count - 1) {
                    leaveButtons.nextItemInFocusChain().forceActiveFocus(Qt.TabFocusReason)
                } else {
                    incrementCurrentIndex()
                    currentItem.forceActiveFocus(Qt.TabFocusReason)
                }
                event.accepted = true
            } else if (event.key === Key_Prev && currentIndex > 0) {
                decrementCurrentIndex()
                currentItem.forceActiveFocus(Qt.BacktabFocusReason)
                event.accepted = true
            }
        }
        Keys.onUpPressed: event => {
            kickoff.firstCentralPane.forceActiveFocus(Qt.BacktabFocusReason);
        }
    }

    LeaveButtons {
        id: leaveButtons

        anchors {
            top: parent.top
            right: parent.right
            bottom: parent.bottom
        }

        // available width for leaveButtons
        maximumWidth: root.availableWidth - (root.clean ? 0 : tabBar.width) - root.spacing

        Keys.onUpPressed: event => {
            kickoff.lastCentralPane.forceActiveFocus(Qt.BacktabFocusReason);
        }
    }

    Behavior on height {
        enabled: kickoff.expanded
        NumberAnimation {
            duration: Kirigami.Units.longDuration
            easing.type: Easing.InQuad
        }
    }

    // Using item containing WheelHandler instead of MouseArea because
    // MouseArea doesn't keep track to the total amount of rotation.
    // Keeping track of the total amount of rotation makes it work
    // better for touch pads.
    Item {
        id: mouseItem
        parent: root
        anchors.left: parent.left
        height: root.height
        width: tabBar.width
        visible: !root.clean
        z: 1 // Has to be above contentItem to receive mouse wheel events
        WheelHandler {
            id: tabScrollHandler
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: {
                const shouldDec = rotation >= 15
                const shouldInc = rotation <= -15
                const shouldReset = (rotation > 0 && tabBar.currentIndex === 0) || (rotation < 0 && tabBar.currentIndex === tabBar.count - 1)
                if (shouldDec) {
                    tabBar.decrementCurrentIndex();
                    rotation = 0
                } else if (shouldInc) {
                    tabBar.incrementCurrentIndex();
                    rotation = 0
                } else if (shouldReset) {
                    rotation = 0
                }
            }
        }
    }

    Shortcut {
        enabled: !root.clean
        sequences: ["Ctrl+Tab", "Ctrl+Shift+Tab", StandardKey.NextChild, StandardKey.PreviousChild]
        onActivated: {
            tabBar.currentIndex = (tabBar.currentIndex === 0) ? 1 : 0;
        }
    }
}
