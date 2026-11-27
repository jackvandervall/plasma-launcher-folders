/*
    Folder icon for the Favourites grid, iOS-style: a frosted rounded tile with
    a 3 x 3 grid of small app icons (first nine apps).

    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import org.kde.kirigami as Kirigami

Rectangle {
    id: box

    required property string folderId
    property bool dropHover: false

    radius: width * 0.22
    color: dropHover ? Qt.alpha(Kirigami.Theme.highlightColor, 0.40) : Qt.alpha(Kirigami.Theme.textColor, 0.13)
    border.width: 1
    border.color: dropHover ? Kirigami.Theme.highlightColor : Qt.alpha(Kirigami.Theme.textColor, 0.10)
    Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }

    // soft sheen from the top edge, like the open folder's card
    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.alpha("white", 0.08) }
            GradientStop { position: 0.5; color: Qt.alpha("white", 0.0) }
        }
    }

    FavoritesProxy {
        id: previewModel
        sourceModel: kickoff.rootModel.favoritesModel
        folderId: box.folderId
    }

    readonly property real gap: Math.max(2, Math.round(width * 0.075))
    readonly property real mini: Math.floor((width - gap * 4) / 3)

    Grid {
        x: box.gap
        y: box.gap
        columns: 3
        spacing: box.gap

        Repeater {
            model: previewModel
            delegate: Kirigami.Icon {
                required property int index
                required property var decoration
                visible: index < 9
                width: visible ? box.mini : 0
                height: visible ? box.mini : 0
                source: decoration
                animated: false
                roundToIconSize: false
            }
        }
    }
}
