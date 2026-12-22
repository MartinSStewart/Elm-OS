#!/usr/bin/env python3
"""Draws the chess pieces (the Lichess app's) as sprites:
elm/assets/Sprites/chess-PIECE-{fill,line}.{1x,2x}.webp.

The shapes are our own, on a 48 x 48 square, of which the sprites hold the part the pieces
need (PART), 96 pixels wide at 1x: Lichess/Board.elm draws them scaled to the board's squares. "fill" is a piece's silhouette and "line"
its outline and markings; both are white, so the app draws each in the colour it wants.
Needs Pillow. Run from the repository root.
"""

from PIL import Image, ImageChops, ImageDraw, ImageFilter

SIZE = 48
PART = (3.5, 3.2, 41)  # left, top, width and height; pieceTriangles in Lichess/Board.elm knows it too
S = 32  # drawn this many times bigger, then scaled down
PIXELS = 96  # the 1x sprite


def scaled(points):
    return [(x * S, y * S) for x, y in points]


def polygon(draw, points):
    draw.polygon(scaled(points), fill=255)


def circle(draw, x, y, r):
    draw.ellipse(scaled([(x - r, y - r), (x + r, y + r)]), fill=255)


def box(draw, left, top, right, bottom, radius=1.5):
    draw.rounded_rectangle(scaled([(left, top), (right, bottom)]), radius=radius * S, fill=255)


def base(draw):
    box(draw, 11, 38, 37, 43)


def pawn(d):
    base(d)
    polygon(d, [(14, 39), (18, 32), (20.5, 24), (27.5, 24), (30, 32), (34, 39)])
    box(d, 17, 21.5, 31, 25.5)
    circle(d, 24, 16, 6.5)


def rook(d):
    base(d)
    box(d, 13, 33.5, 35, 39)
    polygon(d, [(16, 34), (17, 19), (31, 19), (32, 34)])
    box(d, 13, 14, 35, 20)
    for left in (13, 21, 29):
        box(d, left, 7, left + 6, 15, 0.5)


def knight(d):
    base(d)
    box(d, 14, 34, 36, 39)
    polygon(
        d,
        [(16, 35), (18, 29), (23, 24), (21, 22.5), (15, 27), (11.5, 26), (10, 22), (15, 15),
         (19, 11), (20, 5.5), (25, 9), (31, 11), (35.5, 17), (36.5, 26), (34, 35)],
    )


def bishop(d):
    base(d)
    polygon(d, [(14, 39), (19, 30), (29, 30), (34, 39)])
    box(d, 16, 28, 32, 32.5)
    polygon(d, [(17, 28), (15, 22), (18, 16), (24, 9), (30, 16), (33, 22), (31, 28)])
    circle(d, 24, 7.5, 3)


def queen(d):
    base(d)
    box(d, 14, 33, 34, 39)
    polygon(d, [(15, 34), (8, 14), (16, 24), (16.5, 10), (22, 23), (24, 8), (26, 23),
                (31.5, 10), (32, 24), (40, 14), (33, 34)])
    for x, y in ((8, 13), (16.5, 9), (24, 7), (31.5, 9), (40, 13)):
        circle(d, x, y, 2.8)


def king(d):
    base(d)
    box(d, 14, 33, 34, 39)
    polygon(d, [(15, 34), (10, 24), (11, 19), (16, 17), (24, 21), (32, 17), (37, 19), (38, 24), (33, 34)])
    circle(d, 24, 18, 5)
    box(d, 22.3, 4, 25.7, 17, 0.8)
    box(d, 18.5, 7, 29.5, 10.4, 0.8)


def markings(name, d):
    """Lines drawn inside the silhouette, over the fill."""

    def line(points, width=1.6):
        d.line(scaled(points), fill=255, width=int(width * S), joint="curve")

    line([(13, 39), (35, 39)], 1.2)
    if name == "rook":
        line([(14, 19.5), (34, 19.5)], 1.2)
        line([(15, 34), (33, 34)], 1.2)
    elif name == "knight":
        circle(d, 20, 16.5, 1.8)
        line([(25, 10), (29.5, 14), (31.5, 20), (31, 27)], 1.3)
    elif name == "bishop":
        line([(24, 15), (24, 24)], 1.8)
        line([(20.5, 19.5), (27.5, 19.5)], 1.8)
        line([(17, 28.5), (31, 28.5)], 1.2)
    elif name == "queen":
        line([(15, 33.5), (33, 33.5)], 1.4)
    elif name == "king":
        line([(15, 33.5), (33, 33.5)], 1.4)
        line([(24, 23), (24, 32)], 1.4)


def save(mask, path, size):
    left, top, width = PART
    box = (left * S, top * S, (left + width) * S, (top + width) * S)
    alpha = mask.resize((size, size), Image.LANCZOS, box=box)
    white = Image.new("L", (size, size), 255)
    Image.merge("RGBA", (white, white, white, alpha)).save(path, lossless=True, exact=True)


for name, shape in (("pawn", pawn), ("knight", knight), ("bishop", bishop), ("rook", rook),
                    ("queen", queen), ("king", king)):
    fill = Image.new("L", (SIZE * S, SIZE * S), 0)
    shape(ImageDraw.Draw(fill))
    # The outline: the silhouette grown a little, less the silhouette shrunk a little.
    width = int(0.7 * S) * 2 + 1
    line = ImageChops.subtract(fill.filter(ImageFilter.MaxFilter(width)), fill.filter(ImageFilter.MinFilter(width)))
    inside = Image.new("L", fill.size, 0)
    markings(name, ImageDraw.Draw(inside))
    line = ImageChops.lighter(line, ImageChops.multiply(inside, fill))
    for scale in (1, 2):
        save(fill, f"elm/assets/Sprites/chess-{name}-fill.{scale}x.webp", PIXELS * scale)
        save(line, f"elm/assets/Sprites/chess-{name}-line.{scale}x.webp", PIXELS * scale)
