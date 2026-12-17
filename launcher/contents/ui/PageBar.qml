/*
    Bar above the apps in the clean layout. Takes the place of the sidebar:
      - Favourites: the title, and a button to all applications
      - all applications: a button back, and the categories in a row below

    The (hidden) sidebar still decides which page is shown, through its currentIndex.

    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

FocusScope {
    id: root

    required property Item sideBar
    readonly property int currentRow: sideBar?.currentIndex ?? 0
    readonly property bool onFavorites: currentRow <= 0

    implicitHeight: layout.implicitHeight
    // without the categories, so that showing them does not resize the launcher
    readonly property real baseHeight: titleRow.implicitHeight
    implicitWidth: titleRow.implicitWidth

    // The categories are gone now, so don't leave the keyboard focus on one
    onOnFavoritesChanged: if (onFavorites) { toggleButton.focus = true }

    function show(row: int): void {
        if (sideBar) {
            sideBar.currentIndex = row
        }
    }

    // The names come from Plasma's own model, so they are translated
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

    ColumnLayout {
        id: layout
        width: parent.width
        spacing: Kirigami.Units.largeSpacing

        RowLayout {
            id: titleRow
            Layout.fillWidth: true

            Kirigami.Heading {
                Layout.fillWidth: true
                level: 4
                font.weight: Font.DemiBold
                text: root.rowName(root.onFavorites ? 0 : 1)
                textFormat: Text.PlainText
                elide: Text.ElideRight
            }

            // one button in one place: there, and back again
            PillButton {
                id: toggleButton
                focus: true
                text: root.onFavorites ? root.rowName(1) : i18nc("@action:button back to favourites", "Back")
                trailingIcon: root.onFavorites ? (mirrored ? "go-previous-symbolic" : "go-next-symbolic") : ""
                leadingIcon: root.onFavorites ? "" : (mirrored ? "go-next-symbolic" : "go-previous-symbolic")
                onClicked: root.show(root.onFavorites ? 1 : 0)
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
                    visible: index > 0 && model.isSeparator !== true
                    quiet: true
                    checked: root.currentRow === index
                    text: index === 1 ? i18nc("@option all application categories", "All") : (model.display ?? "")
                    onClicked: root.show(index)
                }
            }
        }
    }
}
