#!/usr/bin/env python3
"""Fetches and cuts down the font files that text is drawn with (elm/src/Fonts.elm).

  elm/assets/Fonts/noto-sans-{regular,bold,italic,bold-italic}.ttf
      Noto Sans (https://notofonts.github.io), as it comes, without the programs for fitting
      it to pixels (elm/src/GlyphDraw.elm does that itself).
  elm/assets/Fonts/noto-sans-chinese.ttf
      Noto Sans SC: Chinese, simplified and traditional, Japanese, and symbols.
  elm/assets/Fonts/noto-sans-korean.ttf
      Noto Sans KR, only the Korean letters (Hangul).

The last two come as one file with every weight, whose own outlines are the thinnest: this
makes the ones for weight 400 and leaves out tables that Elm OS doesn't read. All are under
the SIL Open Font License 1.1 (licenses/noto-sans-OFL.txt).

    pip install fonttools==4.69.1
    python3 tools/make-fonts.py

The output is checked in, so building Elm OS doesn't need this. The files fetched must be the
ones in SOURCES (by sha256), so the output is reproducible; when a font is updated, check the
new one looks right and change its hash. Another font works too, if it has TrueType outlines (a
`glyf` table): put its file in elm/assets/Fonts.
"""
import hashlib
import os
import tempfile
import urllib.request

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "elm/assets/Fonts")
NOTO = "https://raw.githubusercontent.com/notofonts/notofonts.github.io/main/fonts/NotoSans/unhinted/ttf/"
GOOGLE = "https://raw.githubusercontent.com/google/fonts/main/ofl/"

# Name in elm/assets/Fonts, address, sha256.
SOURCES = {
    "noto-sans-regular": (NOTO + "NotoSans-Regular.ttf", "f3961a9cde016d41a4879aecda1474d3a36d6bf54fa0e4643de029cc2248b0e8"),
    "noto-sans-bold": (NOTO + "NotoSans-Bold.ttf", "87cb2d84472a7d66da659ee47b6cdb9552326e8c128245231f191b6ac72529d9"),
    "noto-sans-italic": (NOTO + "NotoSans-Italic.ttf", "678288f868807d4d64a6f3b51466871d117d915780381ce9d0ed4b3bcbd06d37"),
    "noto-sans-bold-italic": (NOTO + "NotoSans-BoldItalic.ttf", "3d367743f371f28671d2764e911a53d7c20ec9b6aa8791d059e7090389fc52a5"),
    "noto-sans-chinese": (GOOGLE + "notosanssc/NotoSansSC%5Bwght%5D.ttf", "a3041811a78c361b1de50f953c805e0244951c21c5bd412f7232ef0d899af0da"),
    "noto-sans-korean": (GOOGLE + "notosanskr/NotoSansKR%5Bwght%5D.ttf", "194018e6b2b293a7964f037b25c0249ce1418bc9ab3c971060a03aa57861e252"),
}

# What to keep of a font with every weight: None for every character.
ONE_WEIGHT = {
    "noto-sans-chinese": None,
    # Syllables, and the letters they are made of.
    "noto-sans-korean": [*range(0xAC00, 0xD7A4), *range(0x3130, 0x3190), *range(0x1100, 0x1200)],
}


def fetch(name):
    address, sha = SOURCES[name]
    with urllib.request.urlopen(address) as response:
        data = response.read()
    if hashlib.sha256(data).hexdigest() != sha:
        raise SystemExit(f"make-fonts.py: {address} isn't the one in SOURCES (sha256 differs)")
    return data


def one_weight(data, characters):
    with tempfile.TemporaryDirectory() as folder:
        path = os.path.join(folder, "font.ttf")
        with open(path, "wb") as f:
            f.write(data)
        # Without this fontTools writes the current time into the file.
        font = instancer.instantiateVariableFont(TTFont(path, recalcTimestamp=False), {"wght": 400})
        options = subset.Options()
        options.hinting = False
        options.layout_features = []
        options.glyph_names = False
        options.name_IDs = [0, 1, 2, 13, 14]
        subsetter = subset.Subsetter(options)
        subsetter.populate(unicodes=font.getBestCmap().keys() if characters is None else characters)
        subsetter.subset(font)
        for tag in ("vmtx", "vhea", "VORG", "BASE", "STAT", "GSUB", "GPOS", "GDEF"):
            if tag in font:
                del font[tag]
        font.save(path)
        with open(path, "rb") as f:
            return f.read()


for name in SOURCES:
    data = fetch(name)
    if name in ONE_WEIGHT:
        data = one_weight(data, ONE_WEIGHT[name])
    with open(os.path.join(OUT, name + ".ttf"), "wb") as f:
        f.write(data)
    print(f"{name}: {len(data)} bytes, {len(TTFont(os.path.join(OUT, name + '.ttf')).getBestCmap())} characters")
