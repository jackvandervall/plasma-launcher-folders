/*
    Open folder, iOS-style:
      - the folder zooms out of its icon into a frosted card (and back into it on close)
      - the Favourites behind it blur and dim
      - the folder name sits above the card in large type; click it to rename
      - click outside or press Esc to close; drag an app outside the card to take it out

    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PC3

FocusScope {
    id: overlay

    // Item drawn blurred behind the overlay; must have the overlay's geometry and not contain it
    property Item blurSource: null
    // Items outside the overlay (above and below it) that are blurred along, in place
    property list<Item> edgeSources

    property string folderId: ""          // stays set while the close animation runs
    property bool opened: false
    readonly property bool isOpen: opened
    readonly property var folder: kickoff.folders.find(folderId)
    readonly property alias panel: card
    readonly property alias folderView: folderGrid
    readonly property bool editingName: nameField.activeFocus
    property bool takeoutHint: false

    // 0 = folder icon, 1 = fully open card
    property real progress: 0
    // where the folder icon is, in overlay coordinates
    property rect origin: Qt.rect(width / 2 - 24, height / 2 - 24, 48, 48)

    visible: progress > 0

    NumberAnimation {
        id: openAnim
        target: overlay; property: "progress"; to: 1
        duration: Kirigami.Units.longDuration * 1.4
        easing.type: Easing.OutCubic
    }
    NumberAnimation {
        id: closeAnim
        target: overlay; property: "progress"; to: 0
        duration: Kirigami.Units.longDuration
        easing.type: Easing.InOutCubic
        onFinished: if (!overlay.opened) { overlay.folderId = "" }
    }

    function findOrigin(): void {
        const view = kickoff.contentArea?.view
        if (view && view.count !== undefined) {
            for (let i = 0; i < view.count; ++i) {
                const d = view.itemAtIndex(i)
                if (d && d.isFolder && d.folderId === folderId && d.dragIconItem) {
                    const icon = d.dragIconItem
                    const p = icon.mapToItem(overlay, 0, 0)
                    origin = Qt.rect(p.x, p.y, icon.width, icon.height)
                    return
                }
            }
        }
        origin = Qt.rect(width / 2 - 24, height / 2 - 24, 48, 48)
    }

    function open(id: string, editName: bool): void {
        closeAnim.stop()
        folderId = id
        findOrigin()
        opened = true
        openAnim.start()
        folderGrid.currentIndex = -1
        folderGrid.view.keyboardHighlight = false
        if (editName) {
            nameField.forceActiveFocus(Qt.ShortcutFocusReason)
            nameField.selectAll()
        } else {
            folderGrid.view.forceActiveFocus(Qt.OtherFocusReason)
        }
    }

    function close(): void {
        if (!opened) {
            return
        }
        commitName()
        opened = false
        openAnim.stop()
        findOrigin()
        closeAnim.start()
        kickoff.contentArea?.forceActiveFocus(Qt.OtherFocusReason)
    }

    function closeImmediately(): void {
        openAnim.stop()
        closeAnim.stop()
        opened = false
        progress = 0
        folderId = ""
    }

    function commitName(): void {
        if (folder && nameField.text.trim() !== "" && nameField.text.trim() !== folder.name) {
            kickoff.folders.rename(folderId, nameField.text)
        }
    }

    // Folder deleted (e.g. emptied) -> close
    onFolderChanged: if (opened && !folder) { closeImmediately() }

    Keys.onEscapePressed: close()

    Connections {
        target: kickoff
        function onExpandedChanged() {
            if (!kickoff.expanded) {
                overlay.closeImmediately()
            }
        }
    }

    // ---- Blurred, dimmed background -------------------------------------
    // Everything behind the folder, put together and blurred as one picture, so there is no
    // seam where the search bar or bottom bar meets the apps. In the classic layout that is the
    // app area alone; in the clean one, the whole launcher.
    readonly property Item blurFrame: edgeSources.length > 0 ? kickoff.fullRepresentationItem : blurSource
    readonly property var blurParts: blurSource ? [blurSource].concat(Array.from(edgeSources)) : []

    Item {
        id: scene
        // where the frame is, in overlay coordinates (looked up again while animating or resizing)
        readonly property point at: {
            void overlay.progress; void overlay.width; void overlay.height
            return overlay.blurFrame ? overlay.blurFrame.mapToItem(overlay, 0, 0) : Qt.point(0, 0)
        }
        x: at.x
        y: at.y
        width: overlay.blurFrame?.width ?? 0
        height: overlay.blurFrame?.height ?? 0
        visible: false
        layer.enabled: overlay.visible && !!overlay.blurFrame

        Repeater {
            model: overlay.blurParts
            delegate: ShaderEffectSource {
                required property Item modelData
                readonly property point at: {
                    void overlay.progress; void scene.width; void scene.height
                    return modelData.mapToItem(overlay.blurFrame, 0, 0)
                }
                x: at.x
                y: at.y
                width: modelData.width
                height: modelData.height
                sourceItem: modelData
                live: overlay.visible
                hideSource: overlay.visible
            }
        }
    }

    MultiEffect {
        x: scene.x
        y: scene.y
        width: scene.width
        height: scene.height
        visible: overlay.visible && !!overlay.blurFrame
        // Clean layout: fade the background a little instead of dimming it
        opacity: kickoff.cleanLayout ? 1 - 0.5 * overlay.progress : 1
        source: scene
        autoPaddingEnabled: false
        blurEnabled: true
        blur: overlay.progress
        blurMax: 64
        saturation: -0.15 * overlay.progress
    }

    Rectangle {
        anchors.fill: parent
        color: "black"
        visible: !kickoff.cleanLayout
        opacity: (overlay.takeoutHint ? 0.12 : 0.28) * overlay.progress
        Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
    }

    // Click outside the card closes; also swallows hover/wheel for the launcher behind
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: overlay.close()
        onWheel: wheel => wheel.accepted = true
    }

    // ---- Folder name, above the card -------------------------------------
    PC3.TextField {
        id: nameField
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: card.top
        anchors.bottomMargin: Kirigami.Units.largeSpacing * 2
        width: Math.min(overlay.width - Kirigami.Units.gridUnit * 2, card.width + Kirigami.Units.gridUnit * 4)
        visible: !overlay.takeoutHint
        opacity: overlay.progress
        transform: Translate { y: (1 - overlay.progress) * Kirigami.Units.gridUnit }

        text: overlay.folder?.name ?? ""
        placeholderText: i18n("Folder name")
        horizontalAlignment: TextInput.AlignHCenter
        font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.9
        font.weight: Font.Bold
        color: Kirigami.Theme.textColor
        selectByMouse: true
        // plain title; click to edit it in place, a soft pill shows while editing
        background: Rectangle {
            radius: height / 2
            color: Qt.alpha(Kirigami.Theme.textColor, nameField.activeFocus ? 0.12 : 0)
            Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
        }
        HoverHandler {
            cursorShape: nameField.activeFocus ? Qt.IBeamCursor : Qt.ArrowCursor
        }
        onAccepted: {
            overlay.commitName()
            folderGrid.view.forceActiveFocus(Qt.OtherFocusReason)
        }
        onEditingFinished: overlay.commitName()
        Keys.onEscapePressed: overlay.close()
    }

    PC3.Label {
        anchors.centerIn: nameField
        visible: overlay.takeoutHint
        text: i18n("Drop outside to take it out")
        font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.3
        font.weight: Font.DemiBold
    }

    // ---- The card ----------------------------------------------------------
    Item {
        id: card

        readonly property real cell: KickoffSingleton.gridCellSize
        readonly property int appCount: folderGrid.count
        // iOS: a 3 x 3 card; more apps scroll inside it. Ctrl+scroll makes it 4 x 4 or 5 x 5,
        // as far as it fits.
        readonly property int size: Plasmoid.configuration.folderGridSize
        readonly property int columns: Math.max(1, Math.min(size, Math.floor((overlay.width - Kirigami.Units.gridUnit * 2) / cell)))
        readonly property int rows: Math.max(2, Math.min(size, Math.floor((overlay.height - nameField.height * 2 - pad * 2) / cell)))

        function zoom(step: int): void {
            const next = Math.max(3, Math.min(5, size + step))
            if (next !== size) {
                Plasmoid.configuration.folderGridSize = next
            }
        }
        Behavior on width { NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
        Behavior on height { NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
        readonly property real pad: Kirigami.Units.gridUnit
        readonly property bool scrolls: appCount > columns * rows

        anchors.centerIn: parent
        anchors.verticalCenterOffset: nameField.height / 2
        width: columns * cell + pad * 2 + (scrolls || kickoff.mayHaveGridWithScrollBar ? Kirigami.Units.gridUnit : 0)
        height: rows * cell + pad * 2

        // zoom out of / back into the folder icon
        readonly property real startScale: Math.max(0.05, overlay.origin.width / width)
        readonly property real s: startScale + (1 - startScale) * overlay.progress
        transform: [
            Scale {
                origin.x: card.width / 2
                origin.y: card.height / 2
                xScale: card.s
                yScale: card.s
            },
            Translate {
                x: (overlay.origin.x + overlay.origin.width / 2 - (card.x + card.width / 2)) * (1 - overlay.progress)
                y: (overlay.origin.y + overlay.origin.height / 2 - (card.y + card.height / 2)) * (1 - overlay.progress)
            }
        ]
        opacity: overlay.takeoutHint ? 0.55 : 1
        Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }

        // corners go from the folder icon's (rounder) shape to the card's
        readonly property real cornerRadius: width * (0.22 + (0.1 - 0.22) * overlay.progress)

        RectangularShadow {
            anchors.fill: parent
            radius: card.cornerRadius
            offset.y: Kirigami.Units.gridUnit * 0.5
            blur: Kirigami.Units.gridUnit * 2.5
            color: Qt.rgba(0, 0, 0, 0.35 * overlay.progress)
        }

        // frosted glass: the blurred background shows through a translucent tint
        Rectangle {
            anchors.fill: parent
            radius: card.cornerRadius
            color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.62)
            border.width: 1
            border.color: Qt.alpha("white", 0.10)

            // soft sheen from the top edge
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.alpha("white", 0.07) }
                    GradientStop { position: 0.45; color: Qt.alpha("white", 0.0) }
                }
            }
        }

        // keep clicks inside the card from closing the folder; they do end editing the name
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onPressed: folderGrid.view.forceActiveFocus(Qt.MouseFocusReason)
            onWheel: wheel => {
                if (wheel.modifiers & Qt.ControlModifier) {
                    card.zoom(wheel.angleDelta.y > 0 ? 1 : wheel.angleDelta.y < 0 ? -1 : 0)
                } else {
                    wheel.accepted = false
                }
            }
        }

        KickoffGridView {
            id: folderGrid
            anchors.fill: parent
            anchors.margins: card.pad
            focus: true
            // apps fade in once the card has grown
            opacity: Math.max(0, (overlay.progress - 0.35) / 0.65)
            model: FavoritesProxy {
                sourceModel: kickoff.rootModel.favoritesModel
                folderId: overlay.folderId
            }
            // no hover header/footer strips inside the card
            header: null
            footer: null
            view.leftMargin: 0
            view.rightMargin: 0
            zoomEnabled: true
            onZoomRequested: step => card.zoom(step)
            Keys.onEscapePressed: overlay.close()
            // Ctrl+plus and Ctrl+minus do the same as Ctrl+scroll
            Keys.onPressed: event => {
                if (!(event.modifiers & Qt.ControlModifier)) {
                    return
                }
                if (event.key === Qt.Key_Plus || event.key === Qt.Key_Equal) {
                    card.zoom(1)
                    event.accepted = true
                } else if (event.key === Qt.Key_Minus) {
                    card.zoom(-1)
                    event.accepted = true
                }
            }
        }
    }
}
