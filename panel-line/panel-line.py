#!/usr/bin/env python3
"""Remove the hard dark line some Plasma styles draw along the edge of the panel.

Works on whatever Plasma style is active: it makes a copy called "<style>-no-panel-line"
in your home folder, hides the line in the copy and switches to it. The original style is
never changed. Switched to another style? Just run it again.

  panel-line.py                 fix the active Plasma style
  panel-line.py --all           hide every edge line, also faint and light ones
  panel-line.py --popups        fix the edge of popups (launcher, calendar, ...) too
  panel-line.py --theme NAME    use this style instead of the active one
  panel-line.py --dry-run       only report what would be hidden
  panel-line.py --restore       go back to the original style and delete the copy

Needs only Python 3 and KDE Plasma 6.
SPDX-License-Identifier: GPL-2.0-or-later
"""
import argparse
import configparser
import gzip
import json
import os
import re
import shutil
import subprocess
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

SUFFIX = "-no-panel-line"
MARKER = ".no-panel-line.json"   # remembers which style a copy was made from
EDGES = {"top", "bottom", "left", "right", "topleft", "topright", "bottomleft", "bottomright"}
STRAIGHT = {"top", "bottom", "left", "right"}
NOT_VISIBLE = {"shadow", "mask", "hint"}

DATA_HOME = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share")
CACHE_HOME = Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache")
CONFIG_HOME = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")
DATA_DIRS = [Path(p) for p in (os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":") if p]
THEMES = "plasma/desktoptheme"


def die(message):
    sys.exit(f"error: {message}")


# ---- Plasma styles ----------------------------------------------------------

def active_theme():
    config = configparser.RawConfigParser(strict=False, interpolation=None)
    try:
        config.read(CONFIG_HOME / "plasmarc", encoding="utf-8")
    except configparser.Error as error:
        die(f"cannot read plasmarc: {error}")
    return config.get("Theme", "name", fallback="") or "default"


def find_theme(name):
    if not name or "/" in name or name.startswith("."):
        die(f"'{name}' is not a valid style name")
    for base in [DATA_HOME, *DATA_DIRS]:
        path = base / THEMES / name
        if path.is_dir():
            return path
    return None


def source_of(name):
    """The style a copy was made from, or None if `name` is not one of our copies."""
    marker = DATA_HOME / THEMES / name / MARKER
    if not marker.is_file():
        return None
    return json.loads(marker.read_text(encoding="utf-8"))["source"]


def apply_theme(name):
    if not shutil.which("plasma-apply-desktoptheme"):
        die("plasma-apply-desktoptheme not found (this needs KDE Plasma 6)")
    subprocess.run(["plasma-apply-desktoptheme", name], check=True, stdout=subprocess.DEVNULL)
    if active_theme() != name:
        die(f"Plasma did not switch to '{name}'")


def clear_cache(name):
    for path in CACHE_HOME.glob(f"plasma_theme_{name}*.kcache"):
        path.unlink(missing_ok=True)


# ---- SVG --------------------------------------------------------------------

def local(tag):
    return tag.rsplit("}", 1)[-1] if isinstance(tag, str) else ""


def style_of(element):
    style = {key: element.get(key) for key in ("fill", "opacity", "fill-opacity", "display") if element.get(key)}
    for part in (element.get("style") or "").split(";"):
        key, separator, value = part.partition(":")
        if separator:
            style[key.strip()] = value.strip()
    return style


def number(value, default=1.0):
    match = re.match(r"\s*([-+]?[\d.]+(?:e[-+]?\d+)?)\s*(%?)", value or "", re.I)
    if not match:
        return default
    return float(match[1]) / (100 if match[2] else 1)


def opacity(style):
    if style.get("fill") == "none" or style.get("display") == "none":
        return 0.0
    return number(style.get("opacity")) * number(style.get("fill-opacity"))


def is_dark(style):
    fill = style.get("fill", "#000000").lower()   # SVG's default fill is black
    if fill == "black":
        return True
    match = re.fullmatch(r"#([0-9a-f]{3}|[0-9a-f]{6})", fill)
    if not match:
        return False   # gradients and colour scheme colours are not a hard black line
    digits = match[1] if len(match[1]) == 6 else "".join(c * 2 for c in match[1])
    red, green, blue = (int(digits[i:i + 2], 16) for i in (0, 2, 4))
    return 0.2126 * red + 0.7152 * green + 0.0722 * blue < 40


def thickness(element):
    """Shortest side of a rect, or of a rectangular path; None for other shapes."""
    if local(element.tag) == "rect":
        sides = [number(element.get("width"), 0), number(element.get("height"), 0)]
        return min(sides) or None
    if local(element.tag) != "path":
        return None
    tokens = re.findall(r"[A-Za-z]|[-+]?(?:\d*\.\d+|\d+\.?)(?:e[-+]?\d+)?", element.get("d") or "", re.I)
    xs, ys, x, y, command, i = [], [], 0.0, 0.0, "", 0
    try:
        while i < len(tokens):
            if tokens[i].isalpha():
                command = tokens[i]
                i += 1
                if command in "Zz":
                    continue
            base_x, base_y = (x, y) if command.islower() else (0.0, 0.0)
            if command in "MmLl":
                x, y = base_x + float(tokens[i]), base_y + float(tokens[i + 1])
                i += 2
            elif command in "Hh":
                x = base_x + float(tokens[i])
                i += 1
            elif command in "Vv":
                y = base_y + float(tokens[i])
                i += 1
            else:
                return None   # curves: a corner
            xs.append(x)
            ys.append(y)
    except (IndexError, ValueError):
        return None
    return min(max(xs) - min(xs), max(ys) - min(ys)) or None if xs else None


def frame_edge(element_id):
    """("south", "top") for "south-top"; None if it is not a visible part of the frame."""
    *prefix, edge = (element_id or "").split("-")
    if edge not in EDGES or NOT_VISIBLE & set(prefix):
        return None
    return "-".join(prefix), edge


def look(style):
    return style.get("fill", "#000000").lower(), round(opacity(style), 3)


def hide(element):
    # Keep the shape: Plasma takes the size of the border from it
    parts = [part for part in (element.get("style") or "").split(";")
             if part.strip() and part.split(":")[0].strip() not in ("opacity", "fill-opacity")]
    element.set("style", ";".join([*parts, "opacity:0"]))
    for key in ("opacity", "fill-opacity"):
        element.attrib.pop(key, None)


def remove_lines(root, everything):
    """Hide the edge lines. Returns how many shapes were hidden."""
    frames = {}
    for element in root.iter():
        edge = frame_edge(element.get("id"))
        if edge:
            frames.setdefault(edge[0], []).append((edge[1], element))

    def wanted(style):
        if everything:
            return opacity(style) > 0
        return is_dark(style) and opacity(style) >= 0.15

    hidden = 0
    for parts in frames.values():
        # A line is a thin strip on top of a much thicker one, the panel's background
        lines = set()
        for edge, element in parts:
            if edge not in STRAIGHT:
                continue
            shapes = [(shape, thickness(shape)) for shape in element.iter() if thickness(shape)]
            thickest = max((size for _, size in shapes), default=0)
            for shape, size in shapes:
                style = style_of(shape)
                if size <= thickest / 4 and wanted(style):
                    lines.add(look(style))
                    hide(shape)
                    hidden += 1
        # Corners are curves: hide the ones that look like the line. A corner's
        # background must stay, so never hide the only visible shape.
        for edge, element in parts:
            if edge in STRAIGHT:
                continue
            visible = [s for s in element.iter() if local(s.tag) in ("path", "rect") and opacity(style_of(s)) > 0]
            matching = [s for s in visible if look(style_of(s)) in lines]
            if len(matching) < len(visible):
                for shape in matching:
                    hide(shape)
                    hidden += 1
    return hidden


def patch_file(path, everything, write=True):
    data = path.read_bytes()
    zipped = data[:2] == b"\x1f\x8b"
    if zipped:
        data = gzip.decompress(data)
    for prefix, uri in re.findall(rb'xmlns:?([\w.-]*)="([^"]+)"', data):
        try:
            ET.register_namespace(prefix.decode(), uri.decode())
        except ValueError:
            pass   # reserved prefix; the parser picks another
    root = ET.fromstring(data)
    hidden = remove_lines(root, everything)
    if hidden and write:
        data = ET.tostring(root, encoding="utf-8", xml_declaration=True)
        path.write_bytes(gzip.compress(data) if zipped else data)
    return hidden


# ---- Commands ---------------------------------------------------------------

def artwork(theme, popups):
    """The files to patch, as paths relative to the style."""
    patterns = ["panel-background.svg*"] + (["dialogs/background.svg*"] if popups else [])
    return sorted({p.relative_to(theme) for pattern in patterns for p in theme.rglob(pattern) if p.is_file()})


def rename_metadata(copy, name):
    path = copy / "metadata.json"
    if path.is_file():
        metadata = json.loads(path.read_text(encoding="utf-8-sig"))
        plugin = metadata.setdefault("KPlugin", {})
        plugin["Id"] = name
        for key in [key for key in plugin if key == "Name" or key.startswith("Name[")]:
            plugin[key] = name
        plugin["Name"] = name
        path.write_text(json.dumps(metadata, indent=4, ensure_ascii=False) + "\n", encoding="utf-8")
    path = copy / "metadata.desktop"
    if path.is_file():
        text = path.read_text(encoding="utf-8")
        text = re.sub(r"(?m)^(Name(?:\[[^\]]*\])?|X-KDE-PluginInfo-Name)=.*$", lambda m: f"{m[1]}={name}", text)
        path.write_text(text, encoding="utf-8")


def fix(args):
    name = args.theme or active_theme()
    name = source_of(name) or name
    theme = find_theme(name)
    if not theme:
        die(f"Plasma style '{name}' not found")

    found = {path: patch_file(theme / path, args.all, write=False) for path in artwork(theme, args.popups)}
    if not found:
        print(f"'{name}' has no panel artwork of its own (it uses Plasma's default), so there is nothing to fix.")
        return
    if not any(found.values()):
        print(f"'{name}' draws no {'' if args.all else 'dark '}line here; nothing to fix."
              + ("" if args.all else " Try --all if you still see a faint one."))
        return
    for path, count in found.items():
        if count:
            print(f"  {path}: {count} line shapes")
    if args.dry_run:
        return

    target_name = name + SUFFIX
    target = DATA_HOME / THEMES / target_name
    if target.exists() and source_of(target_name) is None:
        die(f"{target} already exists and was not made by this script")
    staging = target.with_name(f".{target_name}.tmp")
    shutil.rmtree(staging, ignore_errors=True)
    shutil.copytree(theme, staging)
    for path in found:
        patch_file(staging / path, args.all)
    rename_metadata(staging, target_name)
    (staging / MARKER).write_text(json.dumps({"source": name}) + "\n", encoding="utf-8")

    if active_theme() == target_name:
        apply_theme(name)   # so that Plasma reloads the rebuilt copy
    shutil.rmtree(target, ignore_errors=True)
    staging.rename(target)
    clear_cache(target_name)
    apply_theme(target_name)
    print(f"Done: now using '{target_name}'. Undo with --restore.")


def restore(args):
    name = args.theme or active_theme()
    source = source_of(name)
    if source is None:
        name += SUFFIX
        source = source_of(name)
    if source is None:
        die("the active Plasma style was not changed by this script")
    if active_theme() == name:
        if not find_theme(source):
            die(f"the original style '{source}' is gone; pick another style in System Settings first")
        apply_theme(source)
    shutil.rmtree(DATA_HOME / THEMES / name)
    clear_cache(name)
    print(f"Done: back to '{source}'.")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--all", action="store_true", help="hide every edge line, also faint and light ones")
    parser.add_argument("--popups", action="store_true", help="fix the edge of popups too")
    parser.add_argument("--theme", metavar="NAME", help="use this Plasma style instead of the active one")
    parser.add_argument("--dry-run", action="store_true", help="only report what would be hidden")
    parser.add_argument("--restore", action="store_true", help="go back to the original style")
    args = parser.parse_args()
    restore(args) if args.restore else fix(args)


if __name__ == "__main__":
    main()
