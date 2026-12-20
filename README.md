# KDE Plasma Add-ons

> **Note**: Made for KDE Plasma 6.8. This is an independent project, not affiliated with or endorsed by KDE.

## Description

Two small add-ons for KDE Plasma 6 that make the desktop a little calmer. Use one, or both.

The **launcher** is Plasma's Application Launcher in a clean layout, inspired by the Windows 11 Start menu:
search at the top, your favourites below it, and iPhone-style folders to keep them tidy.

**panel-line** removes the hard dark line some Plasma styles draw along the panel.

<!-- Add a screenshot here: docs/screenshot.png -->

## Key Features

* **Clean layout:** Search on top, then **Favourites | All**: your favourites, or every app with the categories above them. No recommendations.
* **Folders:** Drag one favourite onto another to make a folder. Click it to open, click its name to rename it.
* **Places:** Pin folders in a row below your apps; click one to open it in Dolphin. Right-click empty space in
  Favourites → **Add Folder to Places…**, or drag a folder from Dolphin over the launcher button and into it.
* **Tidy up in bulk:** Select several apps and folders with Ctrl+click or a box, then drag them into a folder or
  right-click for more.
* **Typing always searches:** The search field keeps the focus, and the launcher always opens on Favourites.
* **Calm bottom bar:** Your name opens Switch User and Log Out; Lock and Power (Sleep, Restart, Shut Down) sit on the right.
* **Fits your panel:** The button looks like your other app icons, and the launcher opens centred above the panel.
* **Resizable:** Drag the left or right edge and the launcher grows on both sides, staying centred.
* **One menu for the rest:** **⋯** next to the titles has the keyboard shortcuts, the sidebar and the settings.
* **Classic layout:** Prefer the categories in a sidebar on the left, like the stock launcher? **⋯** → **Show Sidebar**.

## Shortcuts

In the launcher: **⋯** next to the titles → **Shortcuts**, or press F1.

| Shortcut | What it does |
|---|---|
| **Ctrl+click** | Select apps and folders |
| **Drag on empty space** | Select with a box |
| **Drag a selection** | Onto a folder, into an open one, out of one, or onto an app for a new folder |
| **Right-click** a selection, or let go of it elsewhere | New folder, add to folder, take out, or remove from Favourites |
| **Delete** | Remove the selected apps from Favourites (asks first when folders are selected) |
| **Ctrl+A** / **Esc** | Select all / clear the selection |
| **Right-click** empty space | Add a folder to Places |
| **Ctrl+scroll** | Make an open folder 3 × 3, 4 × 4 or 5 × 5 |

## How It Works

* **The launcher** is a copy of Kickoff, Plasma's own launcher, from Plasma 6.8. Plasma updates don't change it,
  so it also doesn't receive KDE's fixes.
* **Folders** are saved in the widget's settings. The apps in them stay normal favourites.
* **panel-line** never changes your theme. It makes a copy of the active Plasma style with the line hidden and
  switches to it. Run it again after you change theme.

## Installation & Setup

```bash
# Clone the repository
git clone https://github.com/jackvandervall/plasma-launcher-folders.git
cd plasma-launcher-folders

# Install the launcher and swap it in for your current one (keeps your favourites)
./install.sh launcher --replace

# Optional: remove the dark line along the panel
./install.sh panel-line
```

Everything installs in your home folder; no root needed. `panel-line` needs Python 3.

To update later:

```bash
git pull && ./install.sh launcher
```

To go back:

```bash
./install.sh launcher --restore     # the stock Application Launcher
./install.sh panel-line --restore   # your original Plasma style
```

Tested on Plasma 6.8 with Wayland and a bottom panel. Older Plasma 6 versions, side panels and X11 are untested.

## Credits

Developed by Jack van der Vall. The launcher is based on **Kickoff** by the KDE contributors
([source](https://invent.kde.org/plasma/plasma-desktop/-/tree/master/applets/kickoff)).

Licensed under the GNU GPL, version 2 or later (see `LICENSE`); some files are LGPL-2.0-or-later, as marked in
their headers.
