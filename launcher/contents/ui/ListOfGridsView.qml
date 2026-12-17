/*
    SPDX-FileCopyrightText: 2022 Tanbir Jishan <tantalising007@gmail.com>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import org.kde.kitemmodels as KItemModels
import org.kde.plasma.private.kicker as Kicker

KickoffListView {
    id: root

    required property Kicker.AppsModel gridModel

    highlight: null // highlight off since it otherwise highlights a whole section
    model: gridModel?.sections ?? null // avoid error while page is switched
    section.property: "section"
    delegate: ListOfGridsViewDelegate {
        id: delegate

        required property int index
        required property string section

        // Clean layout: as wide as the list's content, so it has as many columns as Favourites
        width: kickoff.cleanLayout ? root.view.width - root.view.leftMargin - root.view.rightMargin : root.width
        view.leftMargin: kickoff.cleanLayout ? 0 : kickoff.backgroundMetrics.leftPadding
        view.rightMargin: kickoff.cleanLayout ? 0 : kickoff.backgroundMetrics.rightPadding

        isCurrentSectionGrid: ListView.isCurrentItem
        isSearchFieldActive: kickoff.contentArea === root && kickoff.searchField.activeFocus
        parentView: ListView.view
        flickableToScroll: root.view
        gridIndex: index

        model: KItemModels.KSortFilterProxyModel {
            id: sectionModel

            sourceModel: root.gridModel
            filterString: delegate.section
            filterRoleName: "group"

            function trigger(row, actionId, argument) {
                const filteredIndex = sectionModel.index(row, 0)
                const sourceIndex = sectionModel.mapToSource(filteredIndex)
                root.gridModel.trigger(sourceIndex.row, actionId, argument)
            }
        }
        onShowSectionView: sectionName => {
            root.showSectionViewRequested(sectionName)
        }
    }
}
