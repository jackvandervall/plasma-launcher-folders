/*
    Bar above the apps in the clean layout. Takes the place of the sidebar:
      - two titles of the same size, Favourites and All, that switch between the two
      - under All, the categories; click the selected one again to see every app

    The (hidden) sidebar still decides which page is shown, through its currentIndex.

    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3

FocusScope {
    id: root

    required property Item sideBar
    readonly property int currentRow: sideBar?.currentIndex ?? 0
    readonly property bool onFavorites: currentRow <= 0

    implicitHeight: layout.implicitHeight
    implicitWidth: titleRow.implicitWidth
    // without the categories, so that showing them does not resize the launcher
    readonly property real baseHeight: titleRow.implicitHeight

    // The categories are gone now, so don't leave the keyboard focus on one
    onOnFavoritesChanged: if (onFavorites) { favoritesTab.focus = true }

    function show(row: int): void {
        if (sideBar) {
            sideBar.currentIndex = row
        }
    }

    // The category names come from Plasma's own model, so they are translated
    function rowName(row: int): string {
        const model = kickoff.rootModel
        return model.count > row ? (model.data(model.index(row, 0), Qt.DisplayRole) ?? "") : ""
    }

    Keys.onUpPressed: kickoff.searchField.forceActiveFocus(Qt.BacktabFocusReason)
    Keys.onDownPressed: kickoff.contentArea.forceActiveFocus(Qt.TabFocusReason)
    Keys.onLeftPressed: event => moveFocus(Application.layoutDirection === Qt.RightToLeft)
    Keys.onRightPressed: event => moveFocus(Application.layoutDirection !== Qt.RightToLeft)

    function moveFocus(forward: bool): void {
        const current = root.Window.activeFocusItem
        const next = current?.nextItemInFocusChain(forward)
        for (let item = next; item; item = item.parent) {
            if (item === root) {
                next.forceActiveFocus(forward ? Qt.TabFocusReason : Qt.BacktabFocusReason)
                return
            }
        }
    }

    // A title that is also a tab: full strength when selected, quieter when not
    component PageTab : T.AbstractButton {
        id: tab
        implicitWidth: label.implicitWidth + leftPadding + rightPadding
        implicitHeight: label.implicitHeight + topPadding + bottomPadding
        horizontalPadding: Kirigami.Units.smallSpacing
        verticalPadding: Kirigami.Units.smallSpacing / 2
        hoverEnabled: true
        focusPolicy: Qt.TabFocus  // a click leaves the keyboard focus in the search field
        Accessible.role: Accessible.PageTab
        Keys.onReturnPressed: click()
        Keys.onEnterPressed: click()

        contentItem: Kirigami.Heading {
            id: label
            level: 4
            font.weight: Font.DemiBold
            text: tab.text
            textFormat: Text.PlainText
            opacity: tab.checked ? 1 : tab.hovered ? 0.8 : 0.5
            Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
        }
        background: Rectangle {
            radius: Kirigami.Units.cornerRadius
            color: "transparent"
            border.width: tab.visualFocus ? 1 : 0
            border.color: Kirigami.Theme.highlightColor
        }
    }

    ColumnLayout {
        id: layout
        width: parent.width
        spacing: Kirigami.Units.largeSpacing

        RowLayout {
            id: titleRow
            Layout.fillWidth: true
            // the text, not the padding around it, lines up with the icons
            Layout.leftMargin: -Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.largeSpacing

            PageTab {
                id: favoritesTab
                focus: true
                text: root.rowName(0)
                checked: root.onFavorites
                onClicked: root.show(0)
            }
            PageTab {
                text: i18nc("@title:tab all applications", "All")
                checked: !root.onFavorites
                onClicked: root.show(1)
            }
            Item {
                Layout.fillWidth: true
            }

            // The shortcuts, in a small card
            PC3.ToolButton {
                id: helpButton
                Layout.rightMargin: -Kirigami.Units.smallSpacing
                icon.name: "view-more-horizontal-symbolic"
                display: PC3.AbstractButton.IconOnly
                text: i18nc("@action:button", "More")
                focusPolicy: Qt.TabFocus
                checked: help.visible || (ActionMenu.menu.status === 1 && ActionMenu.menu.visualParent === helpButton)
                opacity: hovered || checked || visualFocus ? 1 : 0.6
                onClicked: help.visible ? help.close() : kickoff.openLauncherMenu(helpButton)
                Keys.onReturnPressed: clicked()
                Keys.onEnterPressed: clicked()
                PC3.ToolTip.text: i18nc("@info:tooltip", "Shortcuts and settings")
                PC3.ToolTip.visible: hovered && !checked
                PC3.ToolTip.delay: 500
            }
        }

        Flow {
            id: categories
            Layout.fillWidth: true
            Layout.leftMargin: -Kirigami.Units.largeSpacing
            visible: !root.onFavorites
            spacing: Kirigami.Units.smallSpacing

            Repeater {
                model: kickoff.rootModel
                delegate: PillButton {
                    required property int index
                    required property var model
                    // row 1 is every app: that is the All title itself
                    visible: index > 1 && model.isSeparator !== true
                    quiet: true
                    checked: root.currentRow === index
                    text: model.display ?? ""
                    // click the selected category again to go back to every app
                    onClicked: root.show(checked ? 1 : index)
                }
            }
        }
    }

    Connections {
        target: kickoff
        function onShortcutsRequested() { help.open() }
    }

    Shortcut {
        sequence: "F1"
        onActivated: help.visible ? help.close() : help.open()
    }

    T.Popup {
        id: help
        parent: helpButton
        x: helpButton.width - width
        y: helpButton.height + Kirigami.Units.smallSpacing
        // a plain template popup takes no size from its content by itself
        implicitWidth: implicitContentWidth + leftPadding + rightPadding
        implicitHeight: implicitContentHeight + topPadding + bottomPadding
        width: Math.min(implicitWidth, root.width)
        padding: Kirigami.Units.largeSpacing * 1.5
        modal: false
        focus: true
        closePolicy: T.Popup.CloseOnEscape | T.Popup.CloseOnPressOutsideParent

        enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Kirigami.Units.shortDuration } }
        exit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: Kirigami.Units.shortDuration } }

        background: Rectangle {
            radius: Kirigami.Units.cornerRadius * 3
            color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.97)
            border.width: 1
            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.12)
        }

        contentItem: GridLayout {
            columns: 2
            columnSpacing: Kirigami.Units.gridUnit
            rowSpacing: Kirigami.Units.smallSpacing * 1.5

            Repeater {
                model: [].concat(
                    [i18nc("@info shortcut", "Type"), i18nc("@info", "Search")],
                    [i18nc("@info shortcut", "Ctrl+click"), i18nc("@info", "Select apps and folders")],
                    [i18nc("@info shortcut", "Drag on empty space"), i18nc("@info", "Select with a box")],
                    [i18nc("@info shortcut", "Drag a selection"), i18nc("@info", "Into a folder, or let go to choose")],
                    [i18nc("@info shortcut", "Right-click a selection"), i18nc("@info", "More actions")],
                    [i18nc("@info shortcut", "Delete"), i18nc("@info", "Remove from Favourites")],
                    [i18nc("@info shortcut", "Ctrl+A"), i18nc("@info", "Select all")],
                    [i18nc("@info shortcut", "Right-click empty space"), i18nc("@info", "Add a folder to Places")],
                    [i18nc("@info shortcut", "Ctrl+scroll"), i18nc("@info", "Folder size, in an open folder")],
                    [i18nc("@info shortcut", "Esc"), i18nc("@info", "Clear, go back, close")])
                // shortcut and meaning, side by side
                delegate: PC3.Label {
                    required property var modelData
                    required property int index
                    text: modelData
                    textFormat: Text.PlainText
                    font.weight: index % 2 === 0 ? Font.DemiBold : Font.Normal
                    opacity: index % 2 === 0 ? 1 : 0.75
                }
            }
        }
    }
}
