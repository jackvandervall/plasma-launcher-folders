# Application Launcher with Folders (KDE Plasma 6)

KDE Plasma's Application Launcher, plus **iPhone-style folders in Favourites**.

<!-- Add a screenshot here: docs/screenshot.png -->

## Features

- **Folders live in the Favourites grid** among your apps, and you can drag them anywhere, just like apps.
  A folder's icon shows the first nine apps inside it.
- **Make a folder** by dragging one favourite onto the middle of another, or right-click an app →
  **Add to Folder** → **New Folder**.
- **Open a folder** with a click: it zooms out of its icon into a frosted card over the Favourites area,
  with the apps behind it blurred. Click the name above the card to rename it. Click outside or press Esc
  to close it.
- **Add apps** by dragging them onto the middle of a folder, or right-click an app → **Add to Folder**
  (this works from All Applications too).
- **Hold an app over a folder** for a moment and the folder opens, so you can drop the app at a specific spot.
- **Reorder** by dragging to the edge of an item: a line shows where it will land.
- **Take an app out** by dragging it outside the open folder, or right-click → **Remove from Folder**.
- A folder disappears once its last app is taken out. You can also right-click a folder → **Delete Folder**;
  its apps stay in Favourites.

Everything else works exactly like the normal Application Launcher.

## Install

Requires KDE Plasma 6 (developed and tested on Plasma 6.8).

```bash
git clone https://github.com/jackvandervall/plasma-launcher-folders.git
cd plasma-launcher-folders
./install.sh --replace
```

`--replace` swaps your panel's Application Launcher for this one **in place**, so your favourites and
launcher settings are kept. It backs up your Plasma config first, and the panel briefly disappears while
Plasma restarts.

Prefer to do it by hand? Run `./install.sh`, then right-click your launcher → **Show Alternatives** →
**Application Launcher (with Folders)**. Your favourites then start fresh, because Plasma stores them
per widget.

### Go back to the stock launcher

```bash
./install.sh --restore
./install.sh --uninstall
```

### Update

```bash
git pull && ./install.sh
```

## How it works

- This is a copy of Plasma's own launcher (Kickoff, from `plasma-desktop` 6.8.2), so **Plasma updates
  never touch it, and it doesn't receive KDE's launcher fixes either**. A large future Plasma release
  could break it. If that happens, `./install.sh --restore` gives you the stock launcher back.
- Folders are stored in the widget's settings as JSON (`favoriteFolders`). Apps in a folder stay
  normal favourites, kept next to each other in the favourites order; the folder is shown in place of
  its first app.
- The folder code lives in `contents/ui/`: `FolderStore.qml`, `FavoritesProxy.qml`, `FolderPreview.qml`,
  `FolderOverlay.qml` and `FavoritesDragDispatcher.qml`, plus small changes to upstream files
  (`ApplicationsPage.qml`, `BasePage.qml`, `FullRepresentation.qml`, `AbstractKickoffItemDelegate.qml`,
  `KickoffGridDelegate.qml`, `KickoffListDelegate.qml`, `ActionMenu.qml`, `main.qml`,
  `contents/config/main.xml`).

## Credits and license

Based on **Kickoff**, the KDE Plasma Application Launcher, by Martin Gräßlin, Mikel Johnson, Noah Davis,
Eike Hein, Nate Graham and the other KDE contributors
([source](https://invent.kde.org/plasma/plasma-desktop/-/tree/master/applets/kickoff)).
This is an independent project and is not affiliated with or endorsed by KDE.

Licensed under the GNU GPL, version 2 or later (see `LICENSE`). Some files are LGPL-2.0-or-later,
as marked in their headers; full texts are in `LICENSES/`.
