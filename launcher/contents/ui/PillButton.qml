/*
    Small, quiet text button of the clean layout: "All Applications", "Back" and the categories.

    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3

T.Button {
    id: root

    property bool quiet: false          // no fill until hovered
    property string trailingIcon: ""
    property string leadingIcon: ""

    implicitWidth: implicitContentWidth + leftPadding + rightPadding
    implicitHeight: implicitContentHeight + topPadding + bottomPadding
    horizontalPadding: Kirigami.Units.largeSpacing * 1.25
    verticalPadding: Kirigami.Units.smallSpacing
    hoverEnabled: true
    focusPolicy: Qt.TabFocus  // a click leaves the keyboard focus in the search field

    Keys.onReturnPressed: click()
    Keys.onEnterPressed: click()

    contentItem: Row {
        spacing: Kirigami.Units.smallSpacing
        Kirigami.Icon {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.leadingIcon !== ""
            source: root.leadingIcon
            implicitWidth: Kirigami.Units.iconSizes.small
            implicitHeight: Kirigami.Units.iconSizes.small
        }
        PC3.Label {
            anchors.verticalCenter: parent.verticalCenter
            text: root.text
            textFormat: Text.PlainText
            opacity: root.checked || root.hovered || !root.quiet ? 1 : 0.8
        }
        Kirigami.Icon {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.trailingIcon !== ""
            source: root.trailingIcon
            implicitWidth: Kirigami.Units.iconSizes.small
            implicitHeight: Kirigami.Units.iconSizes.small
        }
    }

    background: Rectangle {
        radius: height / 2
        color: Qt.alpha(Kirigami.Theme.textColor,
            root.down ? 0.22 : root.checked ? 0.18 : root.hovered ? 0.12 : root.quiet ? 0 : 0.07)
        border.width: root.visualFocus ? 1 : 0
        border.color: Kirigami.Theme.highlightColor
        Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
    }
}
