#!/usr/bin/env python3
"""Regenerate Elm OS's icons: the Heroicons at-chat uses (MIT, see THIRD_PARTY.md), read from
at-chat's src/Icons.elm and written as Vector editor files, elm/assets/Drawings/sprite_Icon_*.json.

    pip install fonttools==4.69.1 skia-pathops==0.9.2
    git clone https://github.com/MartinSStewart/at-chat.git
    git -C at-chat checkout d90ef54303c0d09ab7de4d88faccc1c124291024
    python3 tools/make-icons.py at-chat/src/Icons.elm

Then `make` puts them in Assets.Drawings. The Vector editor has filled shapes and no lines, so an
icon drawn with lines becomes the outline of those lines. Everything is white, so that
Drawing.smooth's tint is the icon's colour. The output is checked in, so building Elm OS
doesn't need any of this.
"""
import json
import math
import os
import re
import sys

import pathops
from fontTools.qu2cu import quadratic_to_curves
from fontTools.svgLib.path import parse_path

# The function in at-chat's Icons.elm = the picture's name. at-chat's names, except where the
# name says what one page uses the icon for rather than what it looks like. Icons.elm's others
# aren't Heroicons (logos, digits, lines between threads, a Go board, ...) or are a repeat
# (recycle is reset).
ICONS = {
    "addApp": "addApp",
    "arrowLeft": "arrowLeft",
    "arrowRight": "arrowRight",
    "attachment": "attachment",
    "backward": "backward",
    "bell": "bell",
    "bellDoubleSlash": "bellDoubleSlash",
    "bellSlash": "bellSlash",
    "camera": "camera",
    "checkmark": "checkmark",
    "closedEye": "closedEye",
    "collapseContainer": "minusCircle",
    "copy": "copy",
    "copyIcon": "copyFilled",
    "delete": "delete",
    "desktop": "desktop",
    "document": "document",
    "dotDotDot": "dotDotDot",
    "download": "download",
    "expandContainer": "plusCircle",
    "gear": "gear",
    "hashtag": "hashtag",
    "image": "image",
    "info": "info",
    "link": "link",
    "lockClosed": "lockClosed",
    "logoutSvg": "logout",
    "magnifyingGlass": "magnifyingGlass",
    "map": "map",
    "microphone": "microphone",
    "mobile": "mobile",
    "openEye": "openEye",
    "paintbrush": "paintbrush",
    "pencil": "pencil",
    "person": "person",
    "phone": "phone",
    "plusIcon": "plus",
    "reply": "reply",
    "reset": "reset",
    "screenShare": "screenShare",
    "sendMessage": "sendMessage",
    "smile": "smile",
    "sortAscending": "chevronDown",
    "sortDescending": "chevronUp",
    "tablet": "tablet",
    "userGroup": "userGroup",
    "volume": "volume",
    "warning": "warning",
    "x": "x",
}

# VectorEditor.Shape.frame's size.
FRAME = 256
# The outlines are worked out this many times bigger and then shrunk. Skia's rounding can take a
# bite out of a corner (it did of delete's at 1, and of bell's at 16), so when changing anything
# here, compare every icon with the original.
WORK_SCALE = 4
# How far (in a 256th of the icon) a curve may be from the exact one, to need fewer points.
TOLERANCE = 0.1

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DRAWINGS = os.path.join(ROOT, "elm/assets/Drawings")


def outline(source):
    """The filled shape of the Svg.svg in this Elm function, in the frame's units."""
    view_box = re.search(r'viewBox "([^"]+)"', source).group(1).split()
    # at-chat crops the picture icon's top and bottom: the frame is square, so here it isn't.
    size = float(view_box[2])
    width = re.search(r'strokeWidth "([^"]+)"', source)
    scale = WORK_SCALE * FRAME / size
    whole = pathops.OpBuilder(fix_winding=True)
    for part in re.split(r"Svg\.path\b", source)[1:]:
        shape = pathops.Path(
            fillType=pathops.FillType.EVEN_ODD if 'fillRule "evenodd"' in part else pathops.FillType.WINDING
        )
        parse_path(re.search(r'Attributes\.d "([^"]+)"', part).group(1), shape.getPen(glyphSet=None))
        shape = shape.transform(scale, 0, 0, scale, 0, 0)
        if width:
            # One line at a time: Skia gives up on some icons' lines all together.
            for line in shape.contours:
                line.stroke(float(width.group(1)) * scale, pathops.LineCap.ROUND_CAP, pathops.LineJoin.ROUND_JOIN, 4)
                line.convertConicsToQuads(0.01)
                whole.add(line, pathops.PathOp.UNION)
        else:
            whole.add(shape, pathops.PathOp.UNION)
    return whole.resolve().transform(1 / WORK_SCALE, 0, 0, 1 / WORK_SCALE, 0, 0)


def curves(contour):
    """A closed contour as cubic curves (start, control, control, end)."""
    found = []
    quads = []

    def flush():
        if quads:
            found.extend(quadratic_to_curves(quads, max_err=TOLERANCE, all_cubic=True))
            quads.clear()

    first = here = None
    for verb, points in contour:
        if verb == pathops.PathVerb.MOVE:
            first = here = points[0]
            continue
        if verb == pathops.PathVerb.QUAD:
            quads.append((here, *points))
        else:
            to = first if verb == pathops.PathVerb.CLOSE else points[-1]
            if verb == pathops.PathVerb.CUBIC:
                flush()
                found.append((here, *points))
            elif math.dist(here, to) > 0.001:
                flush()
                found.append((here, here, to, to))
            points = (to,)
        here = points[-1]
    flush()
    return found


def number(value):
    value = round(value, 2)
    return int(value) if value == int(value) else value


def nodes(contour):
    """The Vector editor's nodes: a position, and the handles before and after from there."""
    around = curves(contour)
    out = []
    for before, after in zip([around[-1]] + around[:-1], around):
        x, y = after[0]
        previous, following = before[2], after[1]
        out.append([number(n) for n in (x, y, previous[0] - x, previous[1] - y, following[0] - x, following[1] - y)])
    return out


def main():
    text = open(sys.argv[1]).read()
    functions = dict(re.findall(r"^([a-z]\w*)(?: \w+)* =\n(.*?)(?=^\S|\Z)", text, re.M | re.S))
    for function, name in ICONS.items():
        paths = [nodes(contour) for contour in outline(functions[function]).contours if contour.area > 0.5]
        layers = [{"color": "ffffffff", "paths": paths}]
        with open(os.path.join(DRAWINGS, "sprite_Icon_" + name + ".json"), "w") as f:
            json.dump({"version": 2, "layers": layers}, f, separators=(",", ":"))
            f.write("\n")
        print(name, len(paths), "outlines,", sum(map(len, paths)), "points")


main()
