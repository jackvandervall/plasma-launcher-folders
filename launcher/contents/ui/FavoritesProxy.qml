/*
    Filtered view of the favourites model.
    folderId === ""  -> top level: apps not in a folder, plus one item per folder
                        (the folder's first app, drawn as the folder)
    folderId !== ""  -> only the favourites inside that folder

    Re-exposes the functions the Kickoff views call on their model
    (trigger, moveRow, addFavoriteTo, favoritesModel) mapped to source rows.

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import org.kde.kitemmodels as KItemModels

KItemModels.KSortFilterProxyModel {
    id: proxy

    property string folderId: ""
    // Places: favourites that are links to folders or files (file:// URLs). The grid shows them in
    // their own row below the apps: there, hidePlaces is set on the apps and placesOnly on the row.
    property bool hidePlaces: false
    property bool placesOnly: false
    function isPlace(id): bool {
        return String(id ?? "").startsWith("file:");
    }
    onHidePlacesChanged: invalidateFilter()
    onPlacesOnlyChanged: invalidateFilter()
    readonly property bool isFavoritesProxy: true
    readonly property var favoritesModel: sourceModel
    readonly property var folderList: kickoff.folders.list
    readonly property int favoriteIdRole: sourceModel ? sourceModel.KItemModels.KRoleNames.role("favoriteId") : -1

    onFolderListChanged: {
        _anchorKey = anchorKey();
        invalidateFilter();
    }
    onFolderIdChanged: invalidateFilter()

    // Which app stands in for a folder (its first one) can change when favourites
    // move. Only re-filter when it actually changed: a full re-filter recreates the
    // grid items, which would cancel a drag in progress.
    property string _anchorKey: ""
    function anchorKey(): string {
        if (folderId !== "" || !sourceModel) {
            return "";
        }
        const seen = {};
        const out = [];
        for (let r = 0; r < sourceModel.count; ++r) {
            const id = idAt(r, null);
            const f = kickoff.folders.folderOf(id);
            if (f !== "" && !seen[f]) {
                seen[f] = true;
                out.push(f + "=" + id);
            }
        }
        return out.join("|");
    }
    function refilterIfAnchorsChanged(): void {
        const key = anchorKey();
        if (key !== _anchorKey) {
            _anchorKey = key;
            invalidateFilter();
        }
    }
    readonly property Connections _sourceWatcher: Connections {
        target: proxy.folderId === "" ? proxy.sourceModel : null
        function onRowsMoved() { Qt.callLater(proxy.refilterIfAnchorsChanged) }
        function onRowsInserted() { Qt.callLater(proxy.refilterIfAnchorsChanged) }
        function onRowsRemoved() { Qt.callLater(proxy.refilterIfAnchorsChanged) }
    }

    function idAt(sourceRow, sourceParent) {
        return String(sourceModel.data(sourceParent ? sourceModel.index(sourceRow, 0, sourceParent) : sourceModel.index(sourceRow, 0), favoriteIdRole) ?? "");
    }

    filterRowCallback: (sourceRow, sourceParent) => {
        const appId = proxy.idAt(sourceRow, sourceParent);
        if (proxy.placesOnly) {
            return proxy.isPlace(appId);
        }
        if (proxy.hidePlaces && proxy.isPlace(appId)) {
            return false;
        }
        const folderId = kickoff.folders.folderOf(appId);
        if (proxy.folderId !== "") {
            return folderId === proxy.folderId;
        }
        if (folderId === "") {
            return true;
        }
        // first app of its folder in favourites order -> stands in for the folder
        const apps = kickoff.folders.find(folderId).apps;
        for (let r = 0; r < sourceRow; ++r) {
            if (apps.includes(proxy.idAt(r, sourceParent))) {
                return false;
            }
        }
        return true;
    }

    function sourceRowFor(row: int): int {
        return mapToSource(index(row, 0)).row;
    }

    function folderAt(row: int): string {
        if (folderId !== "" || row < 0 || row >= count) {
            return "";
        }
        return kickoff.folders.folderOf(String(data(index(row, 0), favoriteIdRole) ?? ""));
    }

    function trigger(row, actionId, argument) {
        const folder = folderAt(row);
        if (folder !== "" && !actionId) {
            kickoff.folders.openRequested(folder, false);
            return false;
        }
        return sourceModel.trigger(sourceRowFor(row), actionId, argument);
    }

    // Source rows [first, last] of the item at sourceRow: the whole folder block for a folder
    function blockRows(sourceRow: int): var {
        const f = folderId === "" ? kickoff.folders.folderOf(idAt(sourceRow, null)) : "";
        if (f === "") {
            return [sourceRow, sourceRow];
        }
        const apps = kickoff.folders.find(f).apps;
        let first = sourceRow, last = sourceRow;
        while (first > 0 && apps.includes(idAt(first - 1, null))) {
            --first;
        }
        while (last < sourceModel.count - 1 && apps.includes(idAt(last + 1, null))) {
            ++last;
        }
        return [first, last];
    }

    // Moving a folder moves all of its apps; moving past a folder skips its whole block
    function moveRow(from: int, to: int): void {
        if (folderId !== "") {
            sourceModel.moveRow(sourceRowFor(from), sourceRowFor(to));
            return;
        }
        const [fromFirst, fromLast] = blockRows(sourceRowFor(from));
        const [toFirst, toLast] = blockRows(sourceRowFor(to));
        const size = fromLast - fromFirst + 1;
        if (toFirst > fromLast) {          // down: land after the target item
            for (let i = 0; i < size; ++i) {
                sourceModel.moveRow(fromFirst, toLast);
            }
        } else if (toLast < fromFirst) {   // up: land before the target item
            for (let i = 0; i < size; ++i) {
                sourceModel.moveRow(fromFirst + i, toFirst + i);
            }
        }
    }

    function isFavorite(appId) {
        return sourceModel.isFavorite(appId);
    }

    // Files/apps dropped in from outside the launcher
    function addFavoriteTo(appId, activity, targetIndex) {
        // a dropped folder or file goes to Places, never into an app folder
        if (isPlace(appId) && (hidePlaces || folderId !== "")) {
            if (!sourceModel.isFavorite(String(appId))) {
                sourceModel.addFavoriteTo(appId, activity);
            }
            return;
        }
        if (targetIndex === undefined || targetIndex < 0 || targetIndex >= count) {
            sourceModel.addFavoriteTo(appId, activity);
        } else {
            sourceModel.addFavoriteTo(appId, activity, sourceRowFor(targetIndex));
        }
        if (folderId !== "") {
            kickoff.folders.addApp(folderId, appId);
        }
    }
}
