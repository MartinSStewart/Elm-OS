# Writes elm/tests/ImageDecodeTest.elm: small PNG, JPEG and WebP files made by Pillow, with the
# pixels Pillow reads from them, for Png.elm, Jpeg.elm and WebP.elm to match.
#   usage: python3 -I scripts/make-image-decode-test.py elm/tests/ImageDecodeTest.elm
import io, math, sys
from PIL import Image
W, H = 25, 19
def rgba_img():
    im = Image.new("RGBA", (W, H))
    for y in range(H):
        for x in range(W):
            im.putpixel((x, y), ((x * 7) % 256, (y * 9) % 256, (x * y) % 256, 255 if (x + y) % 5 else 128))
    return im
def noise_rgb():
    im = Image.new("RGB", (W, H)); state = 1
    for y in range(H):
        for x in range(W):
            state = (state * 1103515245 + 12345) % 2147483648
            im.putpixel((x, y), ((state >> 8) % 256, (state >> 16) % 256, (state >> 22) % 256))
    return im
def smooth_rgb():
    im = Image.new("RGB", (W, H))
    for y in range(H):
        for x in range(W):
            im.putpixel((x, y), (int(128 + 100 * math.sin(x / 6)), int(128 + 100 * math.cos(y / 5)), int(60 + x * 3)))
    return im
# (name, file, pixels or None, tolerance or error, width, height, limit)
cases = []
def png(name, im, **kw):
    b = io.BytesIO(); im.save(b, "PNG", **kw); data = b.getvalue()
    back = Image.open(io.BytesIO(data)).convert("RGBA")
    cases.append((name, data, list(back.get_flattened_data()), 0, W, H, 1000))
def jpg(name, im, tol, **kw):
    b = io.BytesIO(); im.save(b, "JPEG", **kw); data = b.getvalue()
    back = Image.open(io.BytesIO(data)).convert("RGBA")
    cases.append((name, data, list(back.get_flattened_data()), tol, W, H, 1000))
png("png rgba", rgba_img())
png("png rgb no compression", rgba_img().convert("RGB"), compress_level=0)
pal = rgba_img().convert("RGB").quantize(colors=16)
png("png palette", pal)
png("png grey", rgba_img().convert("L"))
png("png 1-bit", rgba_img().convert("1"))
ta = rgba_img().convert("LA"); png("png grey alpha", ta)
jpg("jpeg 4:4:4", smooth_rgb(), 6, quality=95, subsampling=0)
jpg("jpeg 4:2:0", smooth_rgb(), 24, quality=90, subsampling=2)
jpg("jpeg grey", smooth_rgb().convert("L"), 6, quality=90)
# restart markers
b = io.BytesIO(); smooth_rgb().save(b, "JPEG", quality=90, subsampling=0, restart_marker_blocks=1); data = b.getvalue()
assert b"\xff\xdd" in data
back = Image.open(io.BytesIO(data)).convert("RGBA"); cases.append(("jpeg restarts", data, list(back.get_flattened_data()), 6, W, H, 1000))
# Progressive: several scans (libjpeg's own script has bits added in later ones too).
jpg("jpeg progressive 4:4:4", smooth_rgb(), 6, quality=95, subsampling=0, progressive=True)
jpg("jpeg progressive 4:2:0", smooth_rgb(), 24, quality=90, subsampling=2, progressive=True)
jpg("jpeg progressive grey", smooth_rgb().convert("L"), 6, quality=90, progressive=True)
jpg("jpeg progressive restarts", smooth_rgb(), 6, quality=90, subsampling=0, progressive=True, restart_marker_blocks=1)
# Noise has many coefficients, so long runs of them are refined.
jpg("jpeg progressive noise", noise_rgb(), 6, quality=100, subsampling=0, progressive=True)
import struct, zlib
def png_chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
# 16 bits a sample (Png.elm keeps the high byte): Pillow reads these back clipped, so the
# pixels expected are the 8-bit grey ones each sample was made from (v * 257).
grey = rgba_img().convert("L"); g16 = Image.new("I;16", (W, H))
for y in range(H):
    for x in range(W):
        g16.putpixel((x, y), grey.getpixel((x, y)) * 257)
b = io.BytesIO(); g16.save(b, "PNG"); data = b.getvalue(); assert data[24] == 16
cases.append(("png grey 16-bit", data, [(v, v, v, 255) for v in grey.get_flattened_data()], 0, W, H, 1000))
# Pillow can't write an interlaced PNG, so this one is made here: Adam7, each row of each
# pass with the next of the five filters, so every filter is checked too.
def paeth(a, b, c):
    p = a + b - c; pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
    return a if pa <= pb and pa <= pc else (b if pb <= pc else c)
def interlaced(im):
    px = im.load(); raw = b""; n = 0
    for x0, y0, dx, dy in [(0, 0, 8, 8), (4, 0, 8, 8), (0, 4, 4, 8), (2, 0, 4, 4), (0, 2, 2, 4), (1, 0, 2, 2), (0, 1, 1, 2)]:
        prev = None
        for y in range(y0, H, dy):
            row = [c for x in range(x0, W, dx) for c in px[x, y]]
            if not row: continue
            up = prev or [0] * len(row); f = n % 5; n += 1; out = []
            for i, v in enumerate(row):
                a = row[i - 4] if i >= 4 else 0; b = up[i]; c = up[i - 4] if i >= 4 else 0
                out.append((v - [0, a, b, (a + b) // 2, paeth(a, b, c)][f]) % 256)
            raw += bytes([f] + out); prev = row
    data = b"\x89PNG\r\n\x1a\n" + png_chunk(b"IHDR", struct.pack(">IIBBBBB", W, H, 8, 6, 0, 0, 1)) + png_chunk(b"IDAT", zlib.compress(raw, 9)) + png_chunk(b"IEND", b"")
    back = Image.open(io.BytesIO(data)).convert("RGBA")
    assert list(back.get_flattened_data()) == list(im.get_flattened_data())
    return data, list(back.get_flattened_data())
data, pixels = interlaced(rgba_img())
cases.append(("png interlaced, every filter", data, pixels, 0, W, H, 1000))
# Shrunk to fit 10 pixels: every 3 x 3 square averaged (each channel rounded down).
b = io.BytesIO(); rgba_img().save(b, "PNG"); data = b.getvalue()
full = rgba_img().load()
shrunk = [tuple(sum(full[x * 3 + i, y * 3 + j][c] for i in range(3) for j in range(3)) // 9 for c in range(4)) for y in range(H // 3) for x in range(W // 3)]
cases.append(("png shrunk to fit", data, shrunk, 0, W // 3, H // 3, 10))
# A PNG whose chunks are whole but whose compressed pixels stop half way (zlib level 9).
raw = b"".join(b"\0" + bytes((x * 7 + y * 3) % 256 for x in range(W * 3)) for y in range(H))
cut = zlib.compress(raw, 9)
cut = cut[: len(cut) // 2]
data = b"\x89PNG\r\n\x1a\n" + png_chunk(b"IHDR", struct.pack(">IIBBBBB", W, H, 8, 2, 0, 0, 0)) + png_chunk(b"IDAT", cut) + png_chunk(b"IEND", b"")
cases.append(("png cut short", data, None, "broken PNG data", W, H, 1000))
# A small JPEG whose frame header says it is 65535 x 65535.
b = io.BytesIO(); smooth_rgb().save(b, "JPEG", quality=50); data = bytearray(b.getvalue())
sof = data.index(b"\xff\xc0")
data[sof + 5 : sof + 9] = b"\xff\xff\xff\xff"
cases.append(("jpeg 65535x65535", bytes(data), None, "JPEG too big", W, H, 1000))
# WebP: lossy ones have to match to the last bit too, as Vp8.elm rounds the way libwebp does.
def webp(name, im, **kw):
    b = io.BytesIO(); im.save(b, "WEBP", **kw); data = b.getvalue()
    assert (b"VP8L" in data) == kw.get("lossless", False)
    back = Image.open(io.BytesIO(data)).convert("RGBA")
    cases.append((name, data, list(back.get_flattened_data()), 0, W, H, 1000))
webp("webp lossy", smooth_rgb(), quality=75)
webp("webp lossy noise", noise_rgb(), quality=100)
webp("webp lossy, smoothed a lot", noise_rgb(), quality=5)
webp("webp lossy with alpha", rgba_img(), quality=80)
webp("webp lossless", rgba_img(), lossless=True)
webp("webp animation's first picture", smooth_rgb(), save_all=True, append_images=[noise_rgb()], quality=60)
b = io.BytesIO(); smooth_rgb().save(b, "WEBP", quality=75); data = b.getvalue()
cases.append(("webp cut short", data[: len(data) // 2], None, "WebP cut short", W, H, 1000))
# Shrunk to half: decoded at half its size, so against the average of each 2 x 2 pixels.
def halved(name, im, tol, **kw):
    b = io.BytesIO(); im.save(b, "JPEG", **kw); data = b.getvalue()
    back = Image.open(io.BytesIO(data)).convert("RGBA")
    pixel = lambda x, y: tuple(sum(back.getpixel((2 * x + i, 2 * y + j))[c] for i in (0, 1) for j in (0, 1)) // 4 for c in range(4))
    cases.append((name, data, [pixel(x, y) for y in range(H // 2) for x in range(W // 2)], tol, W // 2, H // 2, 13))
halved("jpeg 4:4:4 at half size", smooth_rgb(), 6, quality=95, subsampling=0)
halved("jpeg 4:2:2 at half size", smooth_rgb(), 12, quality=90, subsampling=1)
halved("jpeg 4:2:0 at half size", smooth_rgb(), 12, quality=90, subsampling=2)
halved("jpeg grey at half size", smooth_rgb().convert("L"), 6, quality=90)
halved("jpeg progressive at half size", smooth_rgb(), 12, quality=90, subsampling=2, progressive=True)
out = ["module ImageDecodeTest exposing (suite)", "", "{-| Pictures made by Python's Pillow (scripts/make-image-decode-test.py), with the pixels Pillow reads", "from them.", "-}", "", "import Array", "import Bytes exposing (Bytes)", "import Bytes.Encode", "import Expect", "import Image", "import Jpeg", "import Png", "import Test exposing (Test)", "import WebP", "", ""]
out.append("suite : Test")
out.append("suite =")
out.append('    Test.describe "Png, Jpeg and WebP"')
lines = []
for i, (name, data, pixels, tol, w, h, limit) in enumerate(cases):
    dec = {"jpeg": "Jpeg.decode", "png": "Png.decode", "webp": "WebP.picture"}[name.split()[0]] + f" {limit}"
    if pixels is None:
        lines.append(f'Test.test "{name} is refused" (\\_ -> {dec} (bytes file{i}) |> Result.map (\\_ -> ()) |> Expect.equal (Err "{tol}"))')
    else:
        lines.append(f'Test.test "{name}" (\\_ -> check {tol} {w} {h} (bytes file{i}) ({dec}) pixels{i})')
out.append("        [ " + "\n        , ".join(lines) + "\n        ]")
out += ["", "", """check : Int -> Int -> Int -> Bytes -> (Bytes -> Result String Image.Pixels) -> List Int -> Expect.Expectation
check tolerance width height data decode expected =
    case decode data of
        Ok picture ->
            let
                pixels =
                    Image.toArray picture

                channel shift pixel =
                    modBy 256 (pixel // shift)

                worst =
                    List.map2
                        (\\a b -> List.maximum (List.map (\\shift -> abs (channel shift a - channel shift b)) [ 16777216, 65536, 256, 1 ]) |> Maybe.withDefault 0)
                        (Array.toList pixels)
                        expected
                        |> List.maximum
                        |> Maybe.withDefault 0
            in
            Expect.equal ( ( width, height, Array.length pixels ), True )
                ( ( picture.width, picture.height, List.length expected ), worst <= tolerance )

        Err error ->
            Expect.fail error


bytes : List Int -> Bytes
bytes list =
    Bytes.Encode.encode (Bytes.Encode.sequence (List.map Bytes.Encode.unsignedInt8 list))
"""]
for i, (name, data, pixels, tol, w, h, limit) in enumerate(cases):
    out += ["", "", f"file{i} : List Int", f"file{i} =", "    [ " + ", ".join(str(b) for b in data) + " ]"]
    if pixels is not None:
        out += ["", "", f"pixels{i} : List Int", f"pixels{i} =", "    [ " + ", ".join(str(r * 16777216 + g * 65536 + b * 256 + a) for (r, g, b, a) in pixels) + " ]"]
open(sys.argv[1], "w").write("\n".join(out) + "\n")
