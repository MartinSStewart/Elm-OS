# Writes elm/tests/ImageDecodeTest.elm: small PNG and JPEG files made by Pillow, with the
# pixels Pillow reads from them, for Png.elm and Jpeg.elm to match.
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
def smooth_rgb():
    im = Image.new("RGB", (W, H))
    for y in range(H):
        for x in range(W):
            im.putpixel((x, y), (int(128 + 100 * math.sin(x / 6)), int(128 + 100 * math.cos(y / 5)), int(60 + x * 3)))
    return im
cases = []
def png(name, im, **kw):
    b = io.BytesIO(); im.save(b, "PNG", **kw); data = b.getvalue()
    back = Image.open(io.BytesIO(data)).convert("RGBA")
    cases.append((name, data, list(back.get_flattened_data()), 0))
def jpg(name, im, tol, **kw):
    b = io.BytesIO(); im.save(b, "JPEG", **kw); data = b.getvalue()
    back = Image.open(io.BytesIO(data)).convert("RGBA")
    cases.append((name, data, list(back.get_flattened_data()), tol))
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
back = Image.open(io.BytesIO(data)).convert("RGBA"); cases.append(("jpeg restarts", data, list(back.get_flattened_data()), 6))
b = io.BytesIO(); smooth_rgb().save(b, "JPEG", progressive=True); cases.append(("jpeg progressive", b.getvalue(), None, "progressive JPEG"))
# A PNG whose chunks are whole but whose compressed pixels stop half way (zlib level 9).
import struct, zlib
def png_chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
raw = b"".join(b"\0" + bytes((x * 7 + y * 3) % 256 for x in range(W * 3)) for y in range(H))
cut = zlib.compress(raw, 9)
cut = cut[: len(cut) // 2]
data = b"\x89PNG\r\n\x1a\n" + png_chunk(b"IHDR", struct.pack(">IIBBBBB", W, H, 8, 2, 0, 0, 0)) + png_chunk(b"IDAT", cut) + png_chunk(b"IEND", b"")
cases.append(("png cut short", data, None, "broken PNG data"))
# A small JPEG whose frame header says it is 65535 x 65535.
b = io.BytesIO(); smooth_rgb().save(b, "JPEG", quality=50); data = bytearray(b.getvalue())
sof = data.index(b"\xff\xc0")
data[sof + 5 : sof + 9] = b"\xff\xff\xff\xff"
cases.append(("jpeg 65535x65535", bytes(data), None, "JPEG too big"))
out = ["module ImageDecodeTest exposing (suite)", "", "{-| Pictures made by Python's Pillow (scripts/make-image-decode-test.py), with the pixels Pillow reads", "from them.", "-}", "", "import Array", "import Bytes exposing (Bytes)", "import Bytes.Encode as BE", "import Expect", "import Jpeg", "import Png", "import Test exposing (Test)", "", ""]
out.append("suite : Test")
out.append("suite =")
out.append('    Test.describe "Png and Jpeg"')
lines = []
for i, (name, data, pixels, tol) in enumerate(cases):
    dec = "Jpeg.decode" if name.startswith("jpeg") else "Png.decode"
    if pixels is None:
        lines.append(f'Test.test "{name} is refused" (\\_ -> {dec} (bytes file{i}) |> Result.map (\\_ -> ()) |> Expect.equal (Err "{tol}"))')
    else:
        lines.append(f'Test.test "{name}" (\\_ -> check {tol} {W} {H} (bytes file{i}) {dec} pixels{i})')
out.append("        [ " + "\n        , ".join(lines) + "\n        ]")
out += ["", "", """check : Int -> Int -> Int -> Bytes -> (Bytes -> Result String { width : Int, height : Int, pixels : Array.Array Int }) -> List Int -> Expect.Expectation
check tolerance width height data decode expected =
    case decode data of
        Ok picture ->
            let
                channel shift pixel =
                    modBy 256 (pixel // shift)

                worst =
                    List.map2
                        (\\a b -> List.maximum (List.map (\\shift -> abs (channel shift a - channel shift b)) [ 16777216, 65536, 256, 1 ]) |> Maybe.withDefault 0)
                        (Array.toList picture.pixels)
                        expected
                        |> List.maximum
                        |> Maybe.withDefault 0
            in
            Expect.equal ( ( width, height, Array.length picture.pixels ), True )
                ( ( picture.width, picture.height, List.length expected ), worst <= tolerance )

        Err error ->
            Expect.fail error


bytes : List Int -> Bytes
bytes list =
    BE.encode (BE.sequence (List.map BE.unsignedInt8 list))
"""]
for i, (name, data, pixels, tol) in enumerate(cases):
    out += ["", "", f"file{i} : List Int", f"file{i} =", "    [ " + ", ".join(str(b) for b in data) + " ]"]
    if pixels is not None:
        out += ["", "", f"pixels{i} : List Int", f"pixels{i} =", "    [ " + ", ".join(str(r * 16777216 + g * 65536 + b * 256 + a) for (r, g, b, a) in pixels) + " ]"]
open(sys.argv[1], "w").write("\n".join(out) + "\n")
