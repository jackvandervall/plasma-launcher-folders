/*
    Favourite folders: stored as JSON in Plasmoid.configuration.favoriteFolders.

    Apps inside a folder stay normal favourites (so icons/launching keep working).
    A folder's apps are kept next to each other in the favourites order; the folder
    is shown in the Favourites grid in place of its first app (the "anchor"), so a
    folder can sit anywhere among the favourites and moves like any other item.

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import org.kde.kitemmodels as KItemModels
import org.kde.plasma.plasmoid

QtObject {
    id: store

    property var favoritesModel: null
    readonly property int favoriteIdRole: favoritesModel ? favoritesModel.KItemModels.KRoleNames.role("favoriteId") : -1

    // [{ id: string, name: string, apps: [favoriteId, ...] }]
    readonly property var list: parse(Plasmoid.configuration.favoriteFolders)

    // Ask the Favourites page to open a folder (editName: focus the name field)
    signal openRequested(string folderId, bool editName)

    function parse(text) {
        try {
            const value = JSON.parse(text || "[]");
            if (!Array.isArray(value)) {
                return [];
            }
            return value.filter(f => f && typeof f.id === "string" && Array.isArray(f.apps))
                        .map(f => ({ id: f.id, name: String(f.name ?? ""), apps: f.apps.map(String) }));
        } catch (e) {
            return [];
        }
    }

    // Empty folders can't be shown (a folder takes the place of its first app), so drop them.
    function save(folders) {
        Plasmoid.configuration.favoriteFolders = JSON.stringify(folders.filter(f => f.apps.length > 0));
        normalizeLater();
    }

    function copy() {
        return JSON.parse(JSON.stringify(list));
    }

    function find(folderId) {
        return list.find(f => f.id === folderId) ?? null;
    }

    function folderOf(appId) {
        if (!appId) {
            return "";
        }
        for (const f of list) {
            if (f.apps.includes(appId)) {
                return f.id;
            }
        }
        return "";
    }

    function create(name, appIds) {
        const ids = (appIds ?? []).filter(a => !!a && !String(a).startsWith("file:"));
        if (ids.length === 0) {
            return "";
        }
        for (const appId of ids) {
            if (favoritesModel && !favoritesModel.isFavorite(appId)) {
                favoritesModel.addFavorite(appId);
            }
        }
        const folders = copy();
        for (const f of folders) {
            f.apps = f.apps.filter(a => !ids.includes(a));
        }
        const folderId = "folder-" + Date.now().toString(36) + "-" + Math.floor(Math.random() * 1e6).toString(36);
        folders.push({ id: folderId, name: name || i18n("New Folder"), apps: ids });
        save(folders);
        return folderId;
    }

    function rename(folderId, name) {
        const trimmed = String(name).trim();
        if (trimmed === "") {
            return;
        }
        const folders = copy();
        const f = folders.find(x => x.id === folderId);
        if (f && f.name !== trimmed) {
            f.name = trimmed;
            save(folders);
        }
    }

    // Deleting a folder puts its apps back in Favourites, at the folder's place.
    function remove(folderId) {
        save(copy().filter(f => f.id !== folderId));
    }

    // Makes sure the app is a favourite, then moves it into the folder.
    function addApp(folderId, appId) {
        if (!appId || String(appId).startsWith("file:") || !find(folderId)) {
            return;
        }
        if (favoritesModel && !favoritesModel.isFavorite(appId)) {
            favoritesModel.addFavorite(appId);
        }
        const folders = copy();
        for (const f of folders) {
            f.apps = f.apps.filter(a => a !== appId);
        }
        folders.find(x => x.id === folderId).apps.push(appId);
        save(folders);
    }

    // Takes the app out of whatever folder it is in (it stays a favourite, right after the folder).
    function removeApp(appId) {
        if (folderOf(appId) === "") {
            return;
        }
        const folders = copy();
        for (const f of folders) {
            f.apps = f.apps.filter(a => a !== appId);
        }
        save(folders);
    }

    //BEGIN Several apps at once (Ctrl+click selection)
    // Moves the apps into the folder, in the order given.
    function addApps(folderId, appIds) {
        if (!find(folderId)) {
            return;
        }
        const ids = (appIds ?? []).filter(a => !!a && !String(a).startsWith("file:"));
        for (const appId of ids) {
            if (favoritesModel && !favoritesModel.isFavorite(appId)) {
                favoritesModel.addFavorite(appId);
            }
        }
        const folders = copy();
        for (const f of folders) {
            f.apps = f.apps.filter(a => !ids.includes(a));
        }
        const target = folders.find(x => x.id === folderId);
        target.apps = target.apps.concat(ids);
        save(folders);
    }

    // Takes the apps out of their folders; they stay favourites.
    function removeApps(appIds) {
        const folders = copy();
        for (const f of folders) {
            f.apps = f.apps.filter(a => !appIds.includes(a));
        }
        save(folders);
    }

    // Removes the apps from Favourites (and so from their folders). The apps stay installed.
    function unfavorite(appIds) {
        removeApps(appIds);
        for (const appId of appIds) {
            if (favoritesModel && favoritesModel.isFavorite(appId)) {
                favoritesModel.removeFavorite(appId);
            }
        }
    }

    // Deletes the folder and removes its apps from Favourites.
    function removeWithApps(folderId) {
        const f = find(folderId);
        if (f) {
            unfavorite(f.apps.slice());
        }
    }
    //END

    function newFolderWith(appId) {
        const folderId = create(i18n("New Folder"), [appId]);
        if (folderId) {
            openRequested(folderId, true);
        }
        return folderId;
    }

    //BEGIN Keep each folder's apps next to each other in the favourites order
    property bool _normalizing: false
    property bool _normalizeQueued: false

    function normalizeLater() {
        if (!_normalizeQueued) {
            _normalizeQueued = true;
            Qt.callLater(normalize);
        }
    }

    function idAtRow(row) {
        return String(favoritesModel.data(favoritesModel.index(row, 0), favoriteIdRole) ?? "");
    }

    function normalize() {
        _normalizeQueued = false;
        if (_normalizing || !favoritesModel || favoriteIdRole < 0) {
            return;
        }
        _normalizing = true;
        try {
            for (const f of list) {
                // up to count passes; each pass fixes one misplaced app
                for (let pass = 0; pass < favoritesModel.count; ++pass) {
                    const rows = [];
                    for (let r = 0; r < favoritesModel.count; ++r) {
                        if (f.apps.includes(idAtRow(r))) {
                            rows.push(r);
                        }
                    }
                    if (rows.length < 2) {
                        break;
                    }
                    const anchor = rows[0];
                    const misplaced = rows.findIndex((r, k) => r !== anchor + k);
                    if (misplaced < 0) {
                        break;
                    }
                    // always moves an app *up* to just after the folder's block
                    favoritesModel.moveRow(rows[misplaced], anchor + misplaced);
                }
            }
        } finally {
            _normalizing = false;
        }
    }

    readonly property Connections _sourceWatcher: Connections {
        target: store.favoritesModel
        function onRowsMoved() { store.normalizeLater() }
        function onRowsInserted() { store.normalizeLater() }
        function onModelReset() { store.normalizeLater() }
        function onCountChanged() { store.normalizeLater() }
    }
    Component.onCompleted: normalizeLater()
    //END

    //BEGIN Context menu entries
    // For an app (used by AbstractKickoffItemDelegate)
    function actionsFor(appId) {
        if (!appId || !favoritesModel || !favoritesModel.enabled) {
            return [];
        }
        const current = folderOf(appId);
        const sub = [];
        for (const f of list) {
            if (f.id !== current) {
                sub.push({ text: f.name, icon: "folder", actionId: "_folder_move", actionArgument: { folderId: f.id, appId } });
            }
        }
        if (sub.length > 0) {
            sub.push({ type: "separator", actionId: "_folder_separator" });
        }
        sub.push({ text: i18n("New Folder"), icon: "folder-new", actionId: "_folder_new", actionArgument: { appId } });

        const actions = [{ text: current ? i18n("Move to Folder") : i18n("Add to Folder"), icon: "folder", subActions: sub }];
        if (current) {
            actions.push({ text: i18n("Remove from Folder"), icon: "folder-open", actionId: "_folder_takeout", actionArgument: { appId } });
        }
        return actions;
    }

    // For a folder in the Favourites grid
    function folderActions(folderId) {
        return [
            { text: i18n("Open"), icon: "folder-open", actionId: "_folder_open", actionArgument: { folderId } },
            { text: i18n("Rename…"), icon: "edit-rename", actionId: "_folder_rename", actionArgument: { folderId } },
            { type: "separator", actionId: "_folder_separator" },
            { text: i18n("Delete Folder, Keep Its Apps in Favourites"), icon: "edit-delete", actionId: "_folder_delete", actionArgument: { folderId } },
            { text: i18n("Delete Folder and Remove Its Apps from Favourites"), icon: "bookmark-remove", actionId: "_folder_delete_with_apps", actionArgument: { folderId } },
        ];
    }

    // For a selection: appIds includes the apps in the selected folders (folderIds).
    // The same menu for a right-click on the selection and for letting go of it after a drag.
    function selectionActions(appIds, folderIds, title) {
        folderIds = folderIds ?? [];
        const actions = [
            { type: "title", text: title ?? i18np("1 app", "%1 apps", appIds.length) },
        ];
        // Places (folder links) never go into app folders
        const hasApps = appIds.some(a => !String(a).startsWith("file:"));
        if (hasApps) {
            actions.push({ text: i18n("New Folder"), icon: "folder-new", actionId: "_folder_new_many", actionArgument: { appIds } });
        }
        const sub = !hasApps ? [] : list.filter(f => !folderIds.includes(f.id))
            .map(f => ({ text: f.name, icon: "folder", actionId: "_folder_move_many", actionArgument: { folderId: f.id, appIds } }));
        if (sub.length > 0) {
            actions.push({ text: i18n("Add to Folder"), icon: "folder", subActions: sub });
        }
        if (appIds.some(a => folderOf(a) !== "")) {
            actions.push({ text: i18n("Take out of Folder"), icon: "folder-open", actionId: "_folder_takeout_many", actionArgument: { appIds } });
        }
        actions.push(
            { type: "separator", actionId: "_folder_separator" },
            { text: folderIds.length > 0 ? i18n("Remove from Favourites, Folders' Apps Too") : i18n("Remove from Favourites"),
              icon: "bookmark-remove", actionId: "_folder_unfavorite_many", actionArgument: { appIds } },
        );
        if (folderIds.length > 0) {
            actions.push({ text: i18np("Delete Folder, Keep Its Apps", "Delete Folders, Keep Their Apps", folderIds.length),
                           icon: "edit-delete", actionId: "_folder_delete_many", actionArgument: { folderIds } });
        }
        actions.push(
            { type: "separator", actionId: "_folder_separator" },
            { text: i18n("Clear Selection"), icon: "edit-select-none", actionId: "_folder_select_none" },
        );
        return actions;
    }

    function handleAction(actionId, arg) {
        if (actionId === "_folder_move") {
            addApp(arg.folderId, arg.appId);
        } else if (actionId === "_folder_new") {
            newFolderWith(arg.appId);
        } else if (actionId === "_folder_takeout") {
            removeApp(arg.appId);
        } else if (actionId === "_folder_open") {
            openRequested(arg.folderId, false);
        } else if (actionId === "_folder_rename") {
            openRequested(arg.folderId, true);
        } else if (actionId === "_folder_delete") {
            remove(arg.folderId);
        } else if (actionId === "_folder_delete_with_apps") {
            removeWithApps(arg.folderId);
        } else if (actionId === "_folder_move_many") {
            addApps(arg.folderId, arg.appIds);
        } else if (actionId === "_folder_new_many") {
            const folderId = create(i18n("New Folder"), arg.appIds);
            if (folderId) {
                openRequested(folderId, true);
            }
        } else if (actionId === "_folder_takeout_many") {
            removeApps(arg.appIds);
        } else if (actionId === "_folder_unfavorite_many") {
            unfavorite(arg.appIds);
        } else if (actionId === "_folder_add_place") {
            kickoff.pickPlace();
        } else if (actionId === "_folder_delete_many") {
            save(copy().filter(f => !arg.folderIds.includes(f.id)));
        }
        if (actionId.endsWith("_many") || actionId === "_folder_select_none") {
            kickoff.clearSelection();
        }
    }
    //END
}
