# KDE Plasma 6 add-ons

Small add-ons for KDE Plasma 6. They are independent: install one, or both.

| Add-on | What it does | After switching theme |
|---|---|---|
| [`launcher`](#launcher) | Application Launcher with iPhone-style folders, opening centred above the panel | Nothing to do, it follows the theme |
| [`panel-line`](#panel-line) | Removes the hard dark line some themes draw along the panel | Run it again |

<!-- Add a screenshot here: docs/screenshot.png -->

```bash
git clone https://github.com/jackvandervall/plasma-launcher-folders.git
cd plasma-launcher-folders
./install.sh launcher --replace
./install.sh panel-line
```

Everything is installed in your home folder; no root needed. `panel-line` needs Python 3.

### Will it work for me?

- **Plasma 6.8**: yes, this is what it is made for and tested on (Wayland, panel at the bottom).
- **Older Plasma 6**: untested. The launcher is a copy of the one from Plasma 6.8, so it may not load on older
  versions. `./install.sh launcher --restore` brings the stock launcher back.
- **Plasma 5**: no.
- **Any distribution and theme**: it only uses parts that come with the Plasma desktop, and follows your colours,
  icons and Plasma style.
- **Panels at the side or top, X11, and right-to-left languages**: should work, but are untested.
- A few new labels, such as "Back", are only in English. The rest uses Plasma's own translations where it has them.

## launcher

KDE Plasma's Application Launcher in a **clean, calm layout**, plus **iPhone-style folders in Favourites**.

### Layout

- **Search** at the top, your **Favourites** and folders below it. No recommendations.
- **Favourites | All**: two titles at the top switch between your favourites and every app, shown as the
  same big icons. Under **All**, pick a category; click it again to see every app.
- **Lock** and **one power button** at the bottom; the power button holds Sleep, Restart, Shut Down,
  Log Out and Switch User.
- **Resize** it by dragging its edge; the grid follows.
- **Typing always searches**: the search field keeps the focus when you hover or click the tabs and
  categories. **Esc** clears the search, then goes back to Favourites, then closes the launcher. It always
  opens on Favourites.

The Places tab and the pin button are not in this layout. Prefer the original one, with the sidebar?
Right-click the button → **Configure** → **Layout** → **Classic**.

### Shortcuts in Favourites

Hover over a favourite for a moment to see a short reminder.

| | |
|---|---|
| **Ctrl+click** (or Ctrl+Space) | Select apps; Ctrl+click again to unselect |
| **Ctrl+A** | Select every app in the grid (in Favourites, the ones outside folders) |
| **Right-click** a selected app | Add the selection to a folder, take it out of its folders, or remove it from Favourites |
| **Delete** | Remove the selected apps (or the highlighted one) from Favourites. The apps stay installed |
| **Esc** | Clear the selection |
| **Ctrl+scroll**, Ctrl+plus / minus | In an open folder: make it 3 × 3, 4 × 4 or 5 × 5 |

Right-clicking a folder lets you delete it and keep its apps in Favourites, or delete it and remove its apps
from Favourites too.

### Folders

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

### Details

- **The highlight follows the mouse**: in Favourites and open folders it disappears when you leave an item.
  If nothing is highlighted, the first key press shows where you are.
- **A panel button that looks like an app icon**: same size, hover effect and open indicator as the icons
  in the Task Manager, in whatever Plasma style you use. If it is the first thing on the panel, it sits
  right in the corner. Its icon is your icon theme's All Applications icon, unless you choose another.
- **Opens centred over the panel, floating slightly above it.**

The last two can be turned off one by one: right-click the button → **Configure** → **In a panel**.
Everything else works like the normal Application Launcher.

### Install

```bash
./install.sh launcher --replace
```

`--replace` swaps your panel's Application Launcher for this one **in place**, so your favourites and
launcher settings are kept. It backs up your Plasma config first, and the panel briefly disappears while
Plasma restarts.

Prefer to do it by hand? Run `./install.sh launcher`, then right-click your launcher → **Show Alternatives** →
**Application Launcher (with Folders)**. Your favourites then start fresh, because Plasma stores them
per widget.

Update with `git pull && ./install.sh launcher`.

### Go back to the stock launcher

```bash
./install.sh launcher --restore
./install.sh launcher --uninstall
```

### How it works

- This is a copy of Plasma's own launcher (Kickoff, from `plasma-desktop` 6.8.2), so **Plasma updates
  never touch it, and it doesn't receive KDE's launcher fixes either**. A large future Plasma release
  could break it. If that happens, `./install.sh launcher --restore` gives you the stock launcher back.
- Folders are stored in the widget's settings as JSON (`favoriteFolders`). Apps in a folder stay
  normal favourites, kept next to each other in the favourites order; the folder is shown in place of
  its first app.
- The folder code lives in `launcher/contents/ui/`: `FolderStore.qml`, `FavoritesProxy.qml`, `FolderPreview.qml`,
  `FolderOverlay.qml` and `FavoritesDragDispatcher.qml`, plus small changes to upstream files
  (`ApplicationsPage.qml`, `BasePage.qml`, `FullRepresentation.qml`, `AbstractKickoffItemDelegate.qml`,
  `KickoffGridDelegate.qml`, `KickoffListDelegate.qml`, `ActionMenu.qml`, `KickoffGridView.qml`,
  `KickoffListView.qml`, `ConfigGeneral.qml`, `main.qml`, `launcher/contents/config/main.xml`).
- The clean layout is `PageBar.qml` and `PillButton.qml`, plus changes to `BasePage.qml`, `Header.qml`,
  `Footer.qml` and `LeaveButtons.qml`.
- The popup window belongs to Plasma, not to the widget. `main.qml` adjusts its position and gap from inside
  the widget; if a future Plasma changes that window, the launcher simply opens in the normal place.

## panel-line

Some Plasma styles, such as WhiteSur dark, draw a solid dark line along the edge of the panel, which stands
out on a translucent panel. This hides it in **whatever style is active**:

```bash
./install.sh panel-line
```

It never changes the theme itself. It makes a copy called `<style>-no-panel-line`, hides the line there and
switches to the copy. If the style has no dark line, it says so and changes nothing. **Run it again after you
switch to another theme or update the current one.**

```bash
./install.sh panel-line --dry-run    # only report what would be hidden
./install.sh panel-line --all        # also hide faint and light lines
./install.sh panel-line --popups     # also fix the edge of popups
./install.sh panel-line --restore    # back to the original style
```

It looks for a very thin strip drawn on top of the panel's background, so it should work with most styles,
but a theme that draws its line in another way may not be recognised.

## Credits and license

The launcher is based on **Kickoff**, the KDE Plasma Application Launcher, by Martin Gräßlin, Mikel Johnson, Noah Davis,
Eike Hein, Nate Graham and the other KDE contributors
([source](https://invent.kde.org/plasma/plasma-desktop/-/tree/master/applets/kickoff)).
This is an independent project and is not affiliated with or endorsed by KDE.

Licensed under the GNU GPL, version 2 or later (see `LICENSE`). Some files are LGPL-2.0-or-later,
as marked in their headers; full texts are in `LICENSES/`.
