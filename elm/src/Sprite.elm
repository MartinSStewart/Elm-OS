module Sprite exposing
    ( Decoration(..)
    , Disc
    , EditedPart
    , Font(..)
    , FontSize(..)
    , Sampling(..)
    , Segment
    , Style(..)
    , Tile
    , TileEdge(..)
    , Triangle
    , Unplaced(..)
    , asVideo
    , asciiChar
    , asciiIndex
    , atlasRectangle
    , caretPositions
    , caretPositionsInParts
    , circle
    , clipTo
    , colorAt
    , customText
    , customTextSize
    , disc
    , dotGrid
    , ellipsis
    , encoder
    , fromAtlas
    , image
    , imagePart
    , inAtlas
    , lineHeight
    , linkAt
    , monoChar
    , monoCharSize
    , move
    , rectangle
    , roundedRectangle
    , sampled
    , sampledForZoom
    , scaleAndMove
    , segmentLines
    , stretchAndMove
    , text
    , textSize
    , toDevice
    , triangle
    , unplaced
    , video
    , videoIn
    , wholeSprite
    , withoutSpecks
    , wrap
    , wrapLines
    , wrapMarker
    , wrapSegments
    , wrapWithSize
    , wrapWords
    )

{-| Turning things into textured triangles for the render port, after town-collab's Sprite.

Every triangle samples the texture atlas (Atlas.elm, 2048 x 6144 colour pixels, which Elm makes
and sends to the host) and multiplies the sample by its colour. Glyphs and sprites are white in it, so they
show in the triangle's colour; pictures are drawn with white triangles, so they show as they are.

  - glyphs of town-collab's 10 x 18 pixel font fill x 0-300, y 0-200, 25 to a row,
    in the order of `asciiChars` below, each at 1, 1 in a 12 x 20 cell
  - the sprites (elm/assets/Sprites), at the bottom: everything that isn't a glyph,
    such as the solid block for flat colours, the dot grid tile and the cursors, each
    drawn at UI scale 1 and 2. Sprites.elm says where each is. Shapes sample a sprite in its 1x picture's pixels (`InSprite`), which
    `toDevice` turns into the picture for the UI scale.
  - Noto Sans's glyphs and the pictures of `image`, everywhere else, each put there the first time it is
    shown, where ImageCache.elm says

A triangle's corners are in UI pixels or device pixels (see Units). Shapes are made in
UI pixels and `toDevice` scales them; text is drawn straight in device pixels, so on a
2x screen it uses the font drawn at twice the size rather than blown up pixels. Noto
Sans is laid out like a browser lays it out: with the font's own unhinted advances and
kerning, so text at 2x is twice as wide as at 1x (to 1/64 of a device pixel) and wraps
in the in the same places. Glyphs start at fractional pixels across; each one is drawn at four
quarter-pixel offsets, and the nearest is shown (`sansRunWidth`). Down, each
line's baseline is on a whole pixel, which GlyphDraw.elm fits the glyphs to.

Emoji in text are colour pictures (Emoji.elm), put in the atlas like `image`'s, and the
same in every font and colour: a bit bigger than the letters, in Noto Sans as wide as that
takes, and in the pixel font cut to the characters they are.

-}

import Array
import Bounds exposing (Bounds)
import Bytes
import Bytes.Decode
import Bytes.Encode
import Color exposing (Color)
import Coord exposing (Coord)
import Duration exposing (Duration)
import Emoji
import FlatArray exposing (FlatArray)
import Fonts
import Image exposing (Image)
import Quantity exposing (Quantity(..))
import Sprites
import TrueType
import Units
import VideoFile exposing (VideoFile)
import VideoFile.FileId


{-| A corner of a triangle: where it is (in the triangle's units) and where it samples the atlas (atlas pixels).
-}
type alias Vertex =
    { x : Float, y : Float, u : Float, v : Float }


type Triangle units
    = Triangle
        { a : Vertex
        , b : Vertex
        , c : Vertex
        , color : Color
        , sampling : Sampling
        , tile : Maybe Tile
        , uvSpace : UvSpace
        }


{-| What a triangle's u, v (and tile) are measured in: atlas pixels, or the pixels of a
sprite's 1x picture (elm/assets/Sprites/NAME.1x.webp). `toDevice` turns the second into atlas
pixels in the sprite's picture for the UI scale: at scale 2, the same place in the 2x
picture, which is twice the size. Anything not made in UI pixels is drawn from the 1x
picture.
-}
type UvSpace
    = AtlasPixels
    | InSprite Sprites.Name
      -- Pixels of an image chunk (Image.elm), 0 to 32 across and down, before it has a
      -- place in the atlas: ImageCache.place gives it one (as `AtlasPixels`).
    | InChunk Image.Chunk
      -- The same, of a chunk of an emoji's picture.
    | InEmoji Emoji.Part
      -- Pixels of a glyph's box, before the glyph (Fonts.Glyph.key) has a place in the atlas:
      -- ImageCache.place gives it one (as `AtlasPixels`).
    | InGlyph Int
      -- The picture of a video (VideoFile.id) at a moment, whatever its size: 0 to 1 across and down.
      -- VideoStream.place has the host decode it, and turns this into which of the frame's videos it is.
    | InVideo { video : VideoFile.FileId.FileId, time : Duration }
    | InPlacedVideo Int


{-| The triangle sampling atlas pixels, from the sprite's picture for this UI scale if
it samples a sprite.
-}
inAtlas : Int -> Triangle a -> Triangle a
inAtlas scale (Triangle t) =
    case t.uvSpace of
        AtlasPixels ->
            Triangle t

        InChunk _ ->
            Triangle t

        InEmoji _ ->
            Triangle t

        InGlyph _ ->
            Triangle t

        InVideo _ ->
            Triangle t

        InPlacedVideo _ ->
            Triangle t

        InSprite name ->
            let
                sprite_ =
                    Sprites.get scale name

                ( left, top ) =
                    sprite_.fill

                k =
                    sprite_.width // max 1 (Sprites.get 1 name).width

                f v =
                    { v | u = toFloat left + v.u * toFloat k, v = toFloat top + v.v * toFloat k }
            in
            Triangle
                { t
                    | a = f t.a
                    , b = f t.b
                    , c = f t.c
                    , tile =
                        Maybe.map
                            (\tile ->
                                { left = left + tile.left * k
                                , top = top + tile.top * k
                                , width = tile.width * k
                                , height = tile.height * k
                                , edge = tile.edge
                                }
                            )
                            t.tile
                    , uvSpace = AtlasPixels
                }


{-| The triangles sampling a sprite (their u, v are in its 1x picture's pixels).
-}
fromSprite : Sprites.Name -> List (Triangle units) -> List (Triangle units)
fromSprite name =
    List.map (\(Triangle t) -> Triangle { t | uvSpace = InSprite name })


{-| A rectangle of the atlas, in atlas pixels, that a triangle repeats: its u, v can go
past the rectangle, and wrap round into it, so the triangle shows it tiled over and
over (a pattern, as in `dotGrid`). Each pixel wraps on its own, so even `Linear`
sampling repeats seamlessly. The width is at most 32767, and the height 8191.

With `Clamp` it shows the rectangle's edge pixels past it instead. A picture's chunks do that, so `Linear`
never blends in what is next to them in the atlas.

-}
type alias Tile =
    { left : Int, top : Int, width : Int, height : Int, edge : TileEdge }


type TileEdge
    = Repeat
    | Clamp


{-| How a triangle reads the atlas between its pixels: the nearest pixel (what text and
UI are drawn with, so they stay sharp), or blended from the four around the point
(bilinear), which is smoother when shapes are drawn smaller than the atlas has them.
Blending also pulls in the pixels just outside a shape in the atlas, so every glyph and
image there has its edge pixels repeated once around it, and a shape blends with its own
edge rather than with whatever sits next to it. A triangle showing only part of a glyph
still blends with the rest of it.
-}
type Sampling
    = Nearest
    | Linear


{-| A triangle as Effect.renderBytes sends it (60 bytes, host/protocol/src/lib.rs
read\_render): x, y, u, v of each corner as 32-bit floats, then as unsigned 32-bit
integers the colour (0xRRGGBBAA), the tile's left + top \* 2^16, and its width +
height \* 2^16 + 2^29 if it's a `Clamp` one + 2^31 if `Linear`; all little-endian. No tile is
all 0s. A triangle showing a video has 2^15 in place of the size, and which video as `left`.
-}
encoder : Triangle Units.DevicePixels -> Bytes.Encode.Encoder
encoder (Triangle t) =
    -- Its u, v must already be atlas pixels (`inAtlas`); Effect.renderBytes does that.
    -- Calling inAtlas here instead makes eco's bytes fusion compute it once per field.
    let
        f =
            Bytes.Encode.float32 Bytes.LE

        tile =
            Maybe.withDefault { left = 0, top = 0, width = 0, height = 0, edge = Repeat } t.tile
    in
    Bytes.Encode.sequence
        [ f t.a.x
        , f t.a.y
        , f t.a.u
        , f t.a.v
        , f t.b.x
        , f t.b.y
        , f t.b.u
        , f t.b.v
        , f t.c.x
        , f t.c.y
        , f t.c.u
        , f t.c.v
        , Bytes.Encode.unsignedInt32 Bytes.LE (Color.toInt t.color)
        , Bytes.Encode.unsignedInt32 Bytes.LE
            (case t.uvSpace of
                InPlacedVideo index ->
                    index

                InVideo _ ->
                    -- Never sent: VideoStream.place turns these into InPlacedVideo.
                    0

                InChunk _ ->
                    tile.left + tile.top * 65536

                InEmoji _ ->
                    tile.left + tile.top * 65536

                InGlyph _ ->
                    0

                AtlasPixels ->
                    tile.left + tile.top * 65536

                InSprite _ ->
                    tile.left + tile.top * 65536
            )
        , Bytes.Encode.unsignedInt32 Bytes.LE
            (tile.width
                + tile.height
                * 65536
                + (case t.sampling of
                    Nearest ->
                        0

                    Linear ->
                        2147483648
                  )
                + (case tile.edge of
                    Repeat ->
                        0

                    Clamp ->
                        536870912
                  )
                + (case t.uvSpace of
                    InVideo _ ->
                        32768

                    InPlacedVideo _ ->
                        32768

                    InChunk _ ->
                        0

                    InEmoji _ ->
                        0

                    InGlyph _ ->
                        0

                    AtlasPixels ->
                        0

                    InSprite _ ->
                        0
                  )
            )
        ]


mapCorners : (Vertex -> Vertex) -> List (Triangle a) -> List (Triangle b)
mapCorners f =
    List.map
        (\(Triangle t) ->
            Triangle
                { a = f t.a
                , b = f t.b
                , c = f t.c
                , color = t.color
                , sampling = t.sampling
                , tile = t.tile
                , uvSpace = t.uvSpace
                }
        )


{-| The triangles sampling the atlas the given way.
-}
sampled : Sampling -> List (Triangle units) -> List (Triangle units)
sampled sampling =
    List.map (\(Triangle t) -> Triangle { t | sampling = sampling })


{-| The triangles of a picture (a screenshot, a photo: made with a unit for each of its pixels), sampled
for showing it with `zoom` pixels of the screen to each of those. At a zoom of 1 each is drawn as it
was made. At other zooms, by the nearest pixel where that shows blocks of 2 screen pixels or more: all
of it from a zoom of 2, and what the picture already had enlarged (a Game Boy's screen in a screenshot)
sooner. The rest is blended.
-}
sampledForZoom : Float -> List (Triangle units) -> List (Triangle units)
sampledForZoom zoom =
    List.map
        (\(Triangle t) ->
            Triangle
                { t
                    | sampling =
                        if zoom >= 2 then
                            Nearest

                        else
                            case t.sampling of
                                Linear ->
                                    Linear

                                Nearest ->
                                    if abs (zoom - 1) < 0.001 || atlasPixelCovers (2 / zoom) (Triangle t) then
                                        Nearest

                                    else
                                        Linear
                }
        )


{-| Whether the triangle shows each atlas pixel `size` of its units wide or more (going by areas).
-}
atlasPixelCovers : Float -> Triangle units -> Bool
atlasPixelCovers size (Triangle { a, b, c }) =
    abs ((b.x - a.x) * (c.y - a.y) - (c.x - a.x) * (b.y - a.y))
        >= size
        * size
        * abs ((b.u - a.u) * (c.v - a.v) - (c.u - a.u) * (b.v - a.v))


{-| Shapes scaled around the origin, then moved: a point at x, y goes to x \* factor + dx,
y \* factor + dy. The atlas pixels they show don't change, so scaling up makes them blocky
with `Nearest` and soft with `Linear`.
-}
scaleAndMove : Float -> ( Float, Float ) -> List (Triangle a) -> List (Triangle b)
scaleAndMove factor =
    stretchAndMove { across = factor, down = factor }


{-| `scaleAndMove`, by another factor `down` than `across`.
-}
stretchAndMove : { across : Float, down : Float } -> ( Float, Float ) -> List (Triangle a) -> List (Triangle b)
stretchAndMove { across, down } ( dx, dy ) =
    mapCorners (\v -> { v | x = v.x * across + dx, y = v.y * down + dy })


{-| Leaves out the triangles that are smaller than `size` both ways: shapes scaled so far down that
they'd hardly show, however many there are.
-}
withoutSpecks : Float -> List (Triangle units) -> List (Triangle units)
withoutSpecks size triangles =
    List.filter
        (\(Triangle { a, b, c }) ->
            let
                length p q r =
                    max p (max q r) - min p (min q r)
            in
            length a.x b.x c.x >= size || length a.y b.y c.y >= size
        )
        triangles


{-| Shapes cut to a rectangle: what is outside it is not drawn, and a triangle across an
edge is cut there, its atlas coordinates following. Nothing else stops shapes from drawing
outside where they were meant to.
-}
clipTo : { left : Float, top : Float, right : Float, bottom : Float } -> List (Triangle units) -> List (Triangle units)
clipTo area triangles =
    List.foldr (clipTriangle area) [] triangles


{-| The parts of a triangle inside `area`, in front of `acc`.
-}
clipTriangle :
    { left : Float, top : Float, right : Float, bottom : Float }
    -> Triangle units
    -> List (Triangle units)
    -> List (Triangle units)
clipTriangle area ((Triangle t) as whole) acc =
    let
        -- Not with lists of the corners: this runs for every triangle on screen, every frame.
        smallest : Float -> Float -> Float -> Float
        smallest p q r =
            min p (min q r)

        largest : Float -> Float -> Float -> Float
        largest p q r =
            max p (max q r)

        left : Float
        left =
            smallest t.a.x t.b.x t.c.x

        right : Float
        right =
            largest t.a.x t.b.x t.c.x

        top : Float
        top =
            smallest t.a.y t.b.y t.c.y

        bottom : Float
        bottom =
            largest t.a.y t.b.y t.c.y
    in
    if right <= area.left || left >= area.right || bottom <= area.top || top >= area.bottom then
        acc

    else if left >= area.left && right <= area.right && top >= area.top && bottom <= area.bottom then
        whole :: acc

    else
        case
            [ t.a, t.b, t.c ]
                |> clipSide .x True area.left
                |> clipSide .x False area.right
                |> clipSide .y True area.top
                |> clipSide .y False area.bottom
        of
            first :: second :: rest ->
                -- A fan of triangles around the polygon's first corner.
                List.map2
                    (\b c ->
                        Triangle
                            { a = first
                            , b = b
                            , c = c
                            , color = t.color
                            , sampling = t.sampling
                            , tile = t.tile
                            , uvSpace = t.uvSpace
                            }
                    )
                    (second :: rest)
                    rest
                    ++ acc

            _ ->
                acc


{-| Cuts a polygon at one side of a rectangle, keeping the corners at or beyond `limit`
(or at or before it), and putting new corners where its edges cross it.
-}
clipSide : (Vertex -> Float) -> Bool -> Float -> List Vertex -> List Vertex
clipSide axis keepAbove limit polygon =
    case polygon of
        [] ->
            []

        first :: rest ->
            let
                inside v =
                    if keepAbove then
                        axis v >= limit

                    else
                        axis v <= limit

                crossing p q =
                    let
                        k =
                            (limit - axis p) / (axis q - axis p)
                    in
                    { x = p.x + (q.x - p.x) * k
                    , y = p.y + (q.y - p.y) * k
                    , u = p.u + (q.u - p.u) * k
                    , v = p.v + (q.v - p.v) * k
                    }
            in
            List.map2
                (\p q ->
                    case ( inside p, inside q ) of
                        ( True, True ) ->
                            [ q ]

                        ( True, False ) ->
                            [ crossing p q ]

                        ( False, True ) ->
                            [ crossing p q, q ]

                        ( False, False ) ->
                            []
                )
                polygon
                (rest ++ [ first ])
                |> List.concat


{-| Shapes moved by an offset.
-}
move : Coord units -> List (Triangle units) -> List (Triangle units)
move offset triangles =
    let
        ( dx, dy ) =
            Coord.toTuple offset |> Tuple.mapBoth toFloat toFloat
    in
    mapCorners (\v -> { v | x = v.x + dx, y = v.y + dy }) triangles


{-| Shapes made in UI pixels, on the screen.
-}
toDevice : Units.UiScale -> List (Triangle Units.UiPixels) -> List (Triangle Units.DevicePixels)
toDevice scale triangles =
    let
        s =
            toFloat (Units.scaleInt scale)
    in
    mapCorners (\v -> { v | x = v.x * s, y = v.y * s }) triangles
        |> List.map (inAtlas (Units.scaleInt scale))


{-| The middle of the solid block (elm/assets/Sprites/solid.1x.webp, 8 x 8), in its pixels. A
triangle with every corner here is a flat colour.
-}
solidTexturePosition : { u : Float, v : Float }
solidTexturePosition =
    { u = 4, v = 4 }


{-| A flat coloured triangle.
-}
triangle : Color -> ( Float, Float ) -> ( Float, Float ) -> ( Float, Float ) -> Triangle units
triangle color ( ax, ay ) ( bx, by ) ( cx, cy ) =
    let
        { u, v } =
            solidTexturePosition
    in
    Triangle
        { a = { x = ax, y = ay, u = u, v = v }
        , b = { x = bx, y = by, u = u, v = v }
        , c = { x = cx, y = cy, u = u, v = v }
        , color = color
        , sampling = Nearest
        , tile = Nothing
        , uvSpace = InSprite Sprites.Solid
        }


{-| A rectangle of the atlas stretched over a rectangle (x, y, w, h), as two triangles.
-}
sprite : Color -> ( Int, Int ) -> ( Int, Int ) -> ( Int, Int ) -> ( Int, Int ) -> List (Triangle units)
sprite color ( x, y ) ( w, h ) ( tx, ty ) ( tw, th ) =
    let
        left =
            toFloat x

        top =
            toFloat y

        right =
            toFloat (x + w)

        bottom =
            toFloat (y + h)

        uLeft =
            toFloat tx

        vTop =
            toFloat ty

        uRight =
            toFloat (tx + tw)

        vBottom =
            toFloat (ty + th)

        topLeft =
            { x = left, y = top, u = uLeft, v = vTop }

        bottomRight =
            { x = right, y = bottom, u = uRight, v = vBottom }
    in
    [ Triangle
        { a = topLeft
        , b = { x = right, y = top, u = uRight, v = vTop }
        , c = bottomRight
        , color = color
        , sampling = Nearest
        , tile = Nothing
        , uvSpace = AtlasPixels
        }
    , Triangle
        { a = topLeft
        , b = bottomRight
        , c = { x = left, y = bottom, u = uLeft, v = vBottom }
        , color = color
        , sampling = Nearest
        , tile = Nothing
        , uvSpace = AtlasPixels
        }
    ]


{-| An image (Image.elm), its top left corner at 0, 0, a pixel per unit: two triangles
for each chunk.
-}
image : Image -> List (Triangle units)
image picture =
    Array.toList picture.chunks
        |> List.indexedMap (\index chunk -> chunkTriangles picture.across index chunk)
        |> List.concat


{-| The part of `image` that covers an area (in image pixels): the triangles of only the
chunks that reach into it.
-}
imagePart : { left : Float, top : Float, right : Float, bottom : Float } -> Image -> List (Triangle units)
imagePart area picture =
    let
        size =
            toFloat Image.chunkSize

        down =
            (Array.length picture.chunks + picture.across - 1) // max 1 picture.across

        firstColumn =
            max 0 (floor (area.left / size))

        lastColumn =
            min (picture.across - 1) (ceiling (area.right / size) - 1)

        firstRow =
            max 0 (floor (area.top / size))

        lastRow =
            min (down - 1) (ceiling (area.bottom / size) - 1)
    in
    List.range firstRow lastRow
        |> List.concatMap
            (\row ->
                List.range firstColumn lastColumn
                    |> List.concatMap
                        (\column ->
                            let
                                index =
                                    row * picture.across + column
                            in
                            case Array.get index picture.chunks of
                                Just chunk ->
                                    chunkTriangles picture.across index chunk

                                Nothing ->
                                    []
                        )
            )


chunkTriangles : Int -> Int -> Image.Chunk -> List (Triangle units)
chunkTriangles across index chunk =
    let
        size =
            Image.chunkSize
    in
    sprite
        Color.white
        ( modBy across index * size, index // across * size )
        ( size, size )
        ( 0, 0 )
        ( size, size )
        |> List.map
            (\(Triangle t) ->
                Triangle
                    { t
                        | uvSpace = InChunk chunk
                        , tile = Just { left = 0, top = 0, width = size, height = size, edge = Clamp }
                    }
            )


{-| The colour that triangles drawn in this order (the last one on top) leave at a point, as
the screen shows it: flat colours and images (`image`), blended over what's under them. `scale` is the UI scale
the triangles were made for (`toDevice`).
Glyphs, emoji and the shapes of the sprites (the dot grid, the cursors) aren't looked at, so
they are left out, and the point shows what is under the text. Nothing if no flat colour or
image covers the point.
-}
colorAt : Int -> ( Float, Float ) -> List (Triangle units) -> Maybe Color
colorAt scale ( px, py ) triangles =
    let
        point =
            ( px + 0.5, py + 0.5 )

        blend ( r, g, b ) a under =
            case under of
                Nothing ->
                    Just ( r, g, b )

                Just ( ur, ug, ub ) ->
                    Just ( r * a + ur * (1 - a), g * a + ug * (1 - a), b * a + ub * (1 - a) )

        step shape under =
            case triangleColorAt scale point shape of
                Just ( rgb, a ) ->
                    blend rgb a under

                Nothing ->
                    under
    in
    List.foldl step Nothing triangles
        |> Maybe.map (\( r, g, b ) -> Color.rgba255 (round r) (round g) (round b) 255)


{-| The colour (red, green, blue 0 to 255) and how opaque (0 to 1) a triangle is at a point,
if it covers it and is flat or an image.
-}
triangleColorAt : Int -> ( Float, Float ) -> Triangle a -> Maybe ( ( Float, Float, Float ), Float )
triangleColorAt scale ( x, y ) (Triangle t) =
    let
        d =
            (t.b.y - t.c.y) * (t.a.x - t.c.x) + (t.c.x - t.b.x) * (t.a.y - t.c.y)

        wa =
            ((t.b.y - t.c.y) * (x - t.c.x) + (t.c.x - t.b.x) * (y - t.c.y)) / d

        wb =
            ((t.c.y - t.a.y) * (x - t.c.x) + (t.a.x - t.c.x) * (y - t.c.y)) / d

        wc =
            1 - wa - wb

        tint =
            Color.toInt t.color

        channel shift =
            toFloat (modBy 256 (tint // shift))

        tintAlpha =
            channel 1 / 255

        covered =
            d /= 0 && wa >= 0 && wb >= 0 && wc >= 0
    in
    if not covered then
        Nothing

    else
        case t.uvSpace of
            InSprite Sprites.Solid ->
                Just ( ( channel 16777216, channel 65536, channel 256 ), tintAlpha )

            AtlasPixels ->
                let
                    ( left, top ) =
                        (Sprites.get scale Sprites.Solid).fill

                    solid =
                        Sprites.get scale Sprites.Solid

                    inside v =
                        v.u
                            >= toFloat left
                            && v.u
                            <= toFloat (left + solid.width)
                            && v.v
                            >= toFloat top
                            && v.v
                            <= toFloat (top + solid.height)
                in
                if inside t.a && inside t.b && inside t.c then
                    Just ( ( channel 16777216, channel 65536, channel 256 ), tintAlpha )

                else
                    Nothing

            InChunk chunk ->
                let
                    size =
                        Image.chunkSize

                    u =
                        clamp 0 (size - 1) (floor (wa * t.a.u + wb * t.b.u + wc * t.c.u))

                    v =
                        clamp 0 (size - 1) (floor (wa * t.a.v + wb * t.b.v + wc * t.c.v))

                    pixel =
                        Bytes.Decode.decode
                            (Bytes.Decode.bytes ((v * size + u) * 4)
                                |> Bytes.Decode.andThen (\_ -> Bytes.Decode.unsignedInt32 Bytes.BE)
                            )
                            chunk.pixels
                            |> Maybe.withDefault 0

                    part shift =
                        toFloat (modBy 256 (pixel // shift))
                in
                Just
                    ( ( part 16777216 * channel 16777216 / 255
                      , part 65536 * channel 65536 / 255
                      , part 256 * channel 256 / 255
                      )
                    , part 1 / 255 * tintAlpha
                    )

            InEmoji _ ->
                Nothing

            InGlyph _ ->
                Nothing

            InSprite _ ->
                Nothing

            InVideo _ ->
                Nothing

            InPlacedVideo _ ->
                Nothing


{-| What a triangle can show that needs a place in the atlas.
-}
type Unplaced
    = ImageChunk Image.Chunk
    | EmojiPart Emoji.Part
    | GlyphPixels Int


{-| What the triangle shows, if it shows something that has no place in the atlas yet.
-}
unplaced : Triangle a -> Maybe Unplaced
unplaced (Triangle t) =
    case t.uvSpace of
        InChunk chunk ->
            Just (ImageChunk chunk)

        InEmoji part ->
            Just (EmojiPart part)

        InGlyph key ->
            Just (GlyphPixels key)

        AtlasPixels ->
            Nothing

        InSprite _ ->
            Nothing

        InVideo _ ->
            Nothing

        InPlacedVideo _ ->
            Nothing


{-| A triangle showing what `unplaced` says, showing it from the atlas, where its top left pixel is at the given place.
-}
fromAtlas : ( Int, Int ) -> Triangle a -> Triangle a
fromAtlas ( left, top ) (Triangle t) =
    let
        dx : Float
        dx =
            toFloat left

        dy : Float
        dy =
            toFloat top

        { a, b, c } =
            t
    in
    -- Without a function for the corners: this runs for every letter on the screen, every frame.
    Triangle
        { a = { x = a.x, y = a.y, u = a.u + dx, v = a.v + dy }
        , b = { x = b.x, y = b.y, u = b.u + dx, v = b.v + dy }
        , c = { x = c.x, y = c.y, u = c.u + dx, v = c.v + dy }
        , color = t.color
        , sampling = t.sampling
        , tile =
            case t.tile of
                Just tile ->
                    Just { tile | left = tile.left + left, top = tile.top + top }

                Nothing ->
                    Nothing
        , uvSpace = AtlasPixels
        }


{-| A video's picture at a moment, filling a rectangle at 0, 0 (VideoFile.size has the video's own size). To play it, show
a later moment each frame, and play its sound from the same one (VideoFile.audio). The file has to be one of
`Main.videoFiles`.
-}
video : VideoFile -> Duration -> Coord units -> List (Triangle units)
video file time size =
    let
        ( width, height ) =
            Coord.toTuple size

        -- Turned pictures show another corner at each corner.
        turn : Vertex -> Vertex
        turn v =
            case VideoFile.turns file of
                1 ->
                    { v | u = v.v, v = 1 - v.u }

                2 ->
                    { v | u = 1 - v.u, v = 1 - v.v }

                3 ->
                    { v | u = 1 - v.v, v = v.u }

                _ ->
                    v
    in
    sprite Color.white ( 0, 0 ) ( width, height ) ( 0, 0 ) ( 1, 1 )
        |> mapCorners turn
        |> List.map
            (\(Triangle t) ->
                Triangle { t | uvSpace = InVideo { video = VideoFile.id file, time = time }, sampling = Linear }
            )


{-| The video a triangle shows, if it has yet to be told which of the frame's videos that is (`asVideo`).
-}
videoIn : Triangle a -> Maybe { video : VideoFile.FileId.FileId, time : Duration }
videoIn (Triangle t) =
    case t.uvSpace of
        InVideo found ->
            Just found

        InPlacedVideo _ ->
            Nothing

        InChunk _ ->
            Nothing

        InEmoji _ ->
            Nothing

        InGlyph _ ->
            Nothing

        AtlasPixels ->
            Nothing

        InSprite _ ->
            Nothing


asVideo : Int -> Triangle a -> Triangle a
asVideo index (Triangle t) =
    Triangle { t | uvSpace = InPlacedVideo index }


rectangle : Color -> Bounds units -> Coord units -> Coord units -> List (Triangle units)
rectangle color clip position size =
    clippedSprite
        color
        { left = Coord.x clip.topLeft |> Quantity.unwrap
        , right = Coord.x clip.bottomRight |> Quantity.unwrap
        , top = Coord.y clip.topLeft |> Quantity.unwrap
        , bottom = Coord.y clip.bottomRight |> Quantity.unwrap
        }
        (Coord.toTuple position)
        (Coord.toTuple size)
        ( 2, 2 )
        ( 4, 4 )
        |> fromSprite Sprites.Solid


{-| A whole sprite's fill in one colour, with its top left corner at `position`, the size of
its 1x picture. Made in UI pixels, so on a 2x screen it shows the 2x picture.
-}
wholeSprite : Color -> Sprites.Name -> Coord units -> List (Triangle units)
wholeSprite color name position =
    let
        { width, height } =
            Sprites.get 1 name

        ( left, top ) =
            Coord.toTuple position
    in
    clippedSprite
        color
        { left = left, right = left + width, top = top, bottom = top + height }
        ( left, top )
        ( width, height )
        ( 0, 0 )
        ( width, height )
        |> fromSprite name


{-| The dot grid tile (elm/assets/Sprites/dot-grid.1x.webp), all of it, in its pixels.
-}
dotGridTile : Tile
dotGridTile =
    let
        { width, height } =
            Sprites.get 1 Sprites.DotGrid
    in
    { left = 0, top = 0, width = width, height = height, edge = Repeat }


{-| A rectangle (position, size) covered in the dot grid tile (elm/assets/Sprites/dot-grid.\*.webp),
repeated from its top left corner, cut to `clip`: two triangles, however big the
rectangle. Made in UI pixels, so on a 2x screen it shows the 2x picture.
-}
dotGrid : Color -> Bounds units -> Coord units -> Coord units -> List (Triangle units)
dotGrid color clip position size =
    clippedSprite
        color
        { left = Coord.x clip.topLeft |> Quantity.unwrap
        , right = Coord.x clip.bottomRight |> Quantity.unwrap
        , top = Coord.y clip.topLeft |> Quantity.unwrap
        , bottom = Coord.y clip.bottomRight |> Quantity.unwrap
        }
        (Coord.toTuple position)
        (Coord.toTuple size)
        ( dotGridTile.left, dotGridTile.top )
        (Coord.toTuple size)
        |> List.map (\(Triangle t) -> Triangle { t | tile = Just dotGridTile, uvSpace = InSprite Sprites.DotGrid })


{-| A rectangle the size of `size` showing the same size of the atlas, with its top left
corner at `atlasTopLeft` (atlas pixels), pixel for pixel: such as a sprite at a UI
scale (Sprites.get), drawn in device pixels.
-}
atlasRectangle : Color -> Coord units -> Coord units -> ( Int, Int ) -> List (Triangle units)
atlasRectangle color position size atlasTopLeft =
    sprite color (Coord.toTuple position) (Coord.toTuple size) atlasTopLeft (Coord.toTuple size)



-- TEXT


{-| Which font text is drawn in. How big it is is a separate `FontSize`, and every font
takes up the same line height at a given size, so fonts can be mixed on one line
(`customText`) without the line changing height.

  - `Sans` is Noto Sans (what at-chat uses) in a `Style`, 16 UI pixels (`Small`), 24
    (`Big`) or 32 (`VeryBig`), drawn natively at that many device pixels times the UI scale, with
    antialiasing and kerning.
  - `Mono` is town-collab's 10 x 18 pixel font, a monospace "Courier New", one font
    pixel per UI pixel (`Small`) or two (`Big` and `VeryBig`). The System info app uses it.

Both sit on the same baseline in a line as tall as the taller of the two needs (see
`lineMetrics`). Their letters still differ in size, since the pixel font only scales by
whole numbers: capitals are 9 UI pixels tall in `Mono Small` and 12 in `Sans Small`,
18 in `Mono Big` and 17 in `Sans Big`, 18 in `Mono VeryBig` and 23 in `Sans VeryBig`.

-}
type Font
    = Sans Style
    | Mono


{-| Noto Sans's styles. Each is its own font file, drawn into the atlas at every size,
rather than slanting or thickening the regular glyphs.
-}
type Style
    = Regular
    | Bold
    | Italic
    | BoldItalic


{-| How big text is. It sets the line height, which is the same for every font.
-}
type FontSize
    = Small
    | Big
    | VeryBig


{-| A run of text in one font and colour, for `customText`, with lines drawn across it.
-}
type alias Segment =
    { text : String, color : Color, font : Font, decorations : List Decoration, link : Maybe String }


{-| A line drawn across text, in the text's colour, where Noto Sans says it goes (for the
pixel font too, so one line runs straight across mixed fonts). Each is one solid
rectangle per line of text for every run of segments next to each other that have it and
share a colour, drawn on top of the glyphs rather than baked into the atlas.
-}
type Decoration
    = Underline
    | Strikethrough


{-| The pixel font's pixels per UI pixel.
-}
monoScale : FontSize -> Int
monoScale fontSize =
    case fontSize of
        Small ->
            1

        Big ->
            2

        VeryBig ->
            2


{-| In UI pixels.
-}
sansSize : FontSize -> Int
sansSize fontSize =
    case fontSize of
        Small ->
            16

        Big ->
            24

        VeryBig ->
            32


{-| How many UI pixels across and down emoji are: 1.4 times the text's size, as in at-chat
(Big's 33.6 made 32, which is one image chunk).
-}
emojiSize : FontSize -> Int
emojiSize fontSize =
    case fontSize of
        Small ->
            22

        Big ->
            32

        VeryBig ->
            44


{-| How far an emoji moves the pen in Noto Sans, in font units (1/1000 of the text's size).
-}
emojiAdvance : Int
emojiAdvance =
    1400


{-| How far the middle of an emoji is above the baseline, in UI pixels: 3/8 of the text's
size, as in at-chat.
-}
emojiMiddle : FontSize -> Int
emojiMiddle fontSize =
    sansSize fontSize * 3 // 8


{-| Whether the font has a glyph for a character. One it has is only drawn as an emoji if the
text asks for that (Emoji.pieces).
-}
hasGlyph : Font -> Char -> Bool
hasGlyph font char =
    case font of
        Mono ->
            asciiIndex char /= Nothing

        Sans _ ->
            Char.toCode char < Fonts.firstEmojiCode && Fonts.has char


monoCharSize : ( Int, Int )
monoCharSize =
    ( 10, 18 )


{-| How far down a pixel font character's 18 rows its baseline is: the row just under
the bottom of a capital letter.
-}
pixelBaseline : Int
pixelBaseline =
    14


charsPerRow : Int
charsPerRow =
    25


{-| The pixel font's characters in atlas order (town-collab's Sprite.asciiChars).
-}
asciiChars : List Char
asciiChars =
    List.map Char.fromCode
        ([ 0x2502
         , 0x2524
         , 0x2561
         , 0x2562
         , 0x2556
         , 0x2555
         , 0x2563
         , 0x2551
         , 0x2557
         , 0x255D
         , 0x255C
         , 0x255B
         , 0x2510
         , 0x2514
         ]
            ++ [ 0x2534
               , 0x252C
               , 0x251C
               , 0x2500
               , 0x253C
               , 0x255E
               , 0x255F
               , 0x255A
               , 0x2554
               , 0x2569
               , 0x2566
               , 0x2560
               , 0x2550
               ]
            ++ [ 0x256C
               , 0x2567
               , 0x2568
               , 0x2564
               , 0x2565
               , 0x2559
               , 0x2558
               , 0x2552
               , 0x2553
               , 0x256B
               , 0x256A
               , 0x2518
               , 0x250C
               ]
            ++ [ 0x2591, 0x2592, 0x2593, 0x2588 ]
            ++ List.range 32 126
            ++ List.range 161 172
            ++ List.range 174 255
        )


{-| Each character's place in `asciiChars`, by character code, or -1 where the pixel font
doesn't have it.
-}
charIndexes : FlatArray Int
charIndexes =
    asciiChars
        |> List.foldl
            (\char ( index, array ) -> ( index + 1, Array.set (Char.toCode char) index array ))
            ( 0, Array.repeat (List.foldl (\char high -> max (Char.toCode char) high) 0 asciiChars + 1) -1 )
        |> Tuple.second
        |> FlatArray.fromArray


{-| A character's place in `asciiChars`, if the pixel font has it.
-}
asciiIndex : Char -> Maybe Int
asciiIndex char =
    case FlatArray.get (Char.toCode char) charIndexes of
        Just index ->
            if index < 0 then
                Nothing

            else
                Just index

        Nothing ->
            Nothing


{-| The character at a place in `asciiChars` (a space if there is none there).
-}
asciiChar : Int -> Char
asciiChar index =
    FlatArray.get index asciiCharArray |> Maybe.withDefault ' '


asciiCharArray : FlatArray Char
asciiCharArray =
    FlatArray.fromList asciiChars


questionMark : Int
questionMark =
    asciiIndex '?' |> Maybe.withDefault 0


charTexturePosition : Char -> ( Int, Int )
charTexturePosition char =
    let
        index =
            asciiIndex char |> Maybe.withDefault questionMark
    in
    -- Each glyph's edge pixels are repeated around it in the atlas, so they are 2 pixels apart.
    ( modBy charsPerRow index * (Tuple.first monoCharSize + 2) + 1
    , index // charsPerRow * (Tuple.second monoCharSize + 2) + 1
    )


{-| The font file for a style.
-}
fontFile : Style -> Fonts.File
fontFile style =
    case style of
        Regular ->
            Fonts.Regular

        Bold ->
            Fonts.Bold

        Italic ->
            Fonts.Italic

        BoldItalic ->
            Fonts.BoldItalic


{-| A distance in font units (1/1000 em) in 1/64 device pixels, for a face of `size`
device pixels. In Float: the product can go past what JS's `//` keeps (32 bits).
-}
unitsTo64 : Int -> Int -> Int
unitsTo64 size units =
    round (toFloat (units * size * 64) / 1000)


{-| How far a line's baseline is below its top, and how far its bottom is below the
baseline, in UI pixels: enough for both Noto Sans (all its styles share these) and the
pixel font. 18 and 5 at `Small` (Noto Sans's), 28 and 8 at `Big` (the pixel font's
ascent, Noto Sans's descent), 35 and 10 at `VeryBig` (Noto Sans's).
-}
lineMetrics : FontSize -> { ascent : Int, descent : Int }
lineMetrics fontSize =
    let
        m =
            monoScale fontSize
    in
    { ascent = max (Fonts.ascent (sansSize fontSize)) (pixelBaseline * m)
    , descent = max (Fonts.descent (sansSize fontSize)) ((Tuple.second monoCharSize - pixelBaseline) * m)
    }


{-| How tall a line of text is, in UI pixels. It's the same for every font.
-}
lineHeight : FontSize -> Quantity Int Units.UiPixels
lineHeight fontSize =
    Quantity (lineHeightRaw fontSize)


lineHeightRaw : FontSize -> Int
lineHeightRaw fontSize =
    let
        { ascent, descent } =
            lineMetrics fontSize
    in
    ascent + descent


{-| What the caret goes past in one step, and what isn't broken across lines.
-}
type Cluster
    = OneChar Char
    | OneEmoji String


clusterToString : Cluster -> String
clusterToString cluster =
    case cluster of
        OneChar char ->
            String.fromChar char

        OneEmoji emoji ->
            emoji


{-| Where each character (or emoji) of one line of text starts, in 1/64 UI pixels from the
left, and where the line ends. Noto Sans's advances and kerning are the font's own,
unhinted, so text is laid out the same at every UI scale and only drawn bigger.
-}
layoutLine : FontSize -> Font -> String -> ( List ( Int, Cluster ), Int )
layoutLine fontSize font string =
    case font of
        Mono ->
            let
                advance : Int
                advance =
                    Tuple.first monoCharSize * monoScale fontSize * 64
            in
            List.foldl
                (\piece state ->
                    case piece of
                        Emoji.Plain plain ->
                            String.foldl
                                (\char ( at, acc ) ->
                                    ( at + Emoji.charLength char * advance, ( at, OneChar char ) :: acc )
                                )
                                state
                                plain

                        Emoji.Emoji _ emoji ->
                            let
                                ( at, acc ) =
                                    state
                            in
                            ( at + String.length emoji * advance, ( at, OneEmoji emoji ) :: acc )
                )
                ( 0, [] )
                (Emoji.pieces (hasGlyph font) string)
                |> (\( end, placed ) -> ( List.reverse placed, end ))

        Sans style ->
            layoutSans style (metrics style) (sansSize fontSize) string


{-| Where each of a line's Noto Sans characters starts (1/64 device pixels), kerned, for a face
of `size`. The pen moves in font units and is only turned into pixels for each character, so
rounding never adds up along the line. Advances are the same in every face, so `Metrics` has them.
-}
layoutSans : Style -> Metrics -> Int -> String -> ( List ( Int, Cluster ), Int )
layoutSans style m size string =
    let
        step : Char -> ( Int, Int, List ( Int, Cluster ) ) -> ( Int, Int, List ( Int, Cluster ) )
        step char ( pen, previous, acc ) =
            let
                code : Int
                code =
                    Char.toCode char

                at : Int
                at =
                    pen + kernAfter m previous code
            in
            ( at + advanceOf m code
            , code
            , ( unitsTo64 size at, OneChar char ) :: acc
            )

        ( end, _, placed ) =
            List.foldl
                (\piece state ->
                    case piece of
                        Emoji.Plain plain ->
                            String.foldl step state plain

                        Emoji.Emoji _ emoji ->
                            let
                                ( pen, _, acc ) =
                                    state
                            in
                            ( pen + emojiAdvance, Char.toCode ' ', ( unitsTo64 size pen, OneEmoji emoji ) :: acc )
                )
                ( 0, Char.toCode ' ', [] )
                (Emoji.pieces (hasGlyph (Sans style)) string)
    in
    ( List.reverse placed, unitsTo64 size end )


{-| Where each segment of one line starts, in 1/64 UI pixels from the left, and
where the line ends. Each segment is laid out on its own (no kerning across segments).
-}
layoutSegments : FontSize -> List Segment -> ( List ( Int, Segment ), Int )
layoutSegments fontSize segments =
    List.foldl
        (\segment ( acc, pen ) ->
            ( ( pen, segment ) :: acc, pen + Tuple.second (layoutLine fontSize segment.font segment.text) )
        )
        ( [], 0 )
        segments
        |> Tuple.mapFirst List.reverse


{-| The address of the link under a point, given from the top left of the text in UI
pixels, if there is one: segments with a `link` are links. `segments` are laid out as
`customText` does.
-}
linkAt : FontSize -> List Segment -> Coord Units.UiPixels -> Maybe String
linkAt fontSize segments point =
    let
        lineIndex : Int
        lineIndex =
            Coord.yRaw point // lineHeightRaw fontSize

        x64 : Int
        x64 =
            Coord.xRaw point * 64
    in
    if Coord.yRaw point < 0 then
        Nothing

    else
        segmentLines segments
            |> List.drop lineIndex
            |> List.head
            |> Maybe.andThen
                (\line ->
                    let
                        ( placed, end ) =
                            layoutSegments fontSize line
                    in
                    List.map2
                        (\( start, segment ) next -> { start = start, end = next, segment = segment })
                        placed
                        (List.map Tuple.first (List.drop 1 placed) ++ [ end ])
                        |> List.filter (\span -> x64 >= span.start && x64 < span.end)
                        |> List.head
                        |> Maybe.andThen (\span -> span.segment.link)
                )


{-| Segments broken into lines at each '\\n'.
-}
segmentLines : List Segment -> List (List Segment)
segmentLines segments =
    let
        ( current, done ) =
            List.foldl
                (\segment state ->
                    case String.split "\n" segment.text of
                        first :: rest ->
                            List.foldl
                                (\part ( line, lines ) -> ( [ { segment | text = part } ], List.reverse line :: lines ))
                                (Tuple.mapFirst ((::) { segment | text = first }) state)
                                rest

                        [] ->
                            state
                )
                ( [], [] )
                segments
    in
    List.reverse (List.reverse current :: done)


{-| A width in 1/64 UI pixels, in whole UI pixels (rounding up).
-}
toUiCeiling : Int -> Int
toUiCeiling width =
    (width + 63) // 64


{-| A position in 1/64 UI pixels, in the nearest whole UI pixel.
-}
toUiRound : Int -> Int
toUiRound at =
    (at + 32) // 64


textWidthRaw : FontSize -> Font -> String -> Int
textWidthRaw fontSize font string =
    toUiCeiling (Tuple.second (layoutLine fontSize font string))


{-| Where the cursor goes before each character of one line of text, and after the last,
from its left: one more number than the text's String.length. A character that counts as
two, or an emoji that counts as more, has all its positions where it starts.
-}
caretPositions : FontSize -> Font -> String -> List (Quantity Int Units.UiPixels)
caretPositions fontSize font string =
    caretPositionsInParts fontSize [ { text = string, shown = Nothing, font = font } ]


{-| A part of a line of text that is edited, in one font. With `shown`, that is drawn in
place of its text, and the cursor steps over it whole.
-}
type alias EditedPart =
    { text : String, shown : Maybe String, font : Font }


{-| `caretPositions` of a line whose parts have their own fonts, placed as `customText` places
segments. The characters of a part with `shown` are all where it starts.
-}
caretPositionsInParts : FontSize -> List EditedPart -> List (Quantity Int Units.UiPixels)
caretPositionsInParts fontSize parts =
    let
        ( end, positions ) =
            List.foldl
                (\part ( start, done ) ->
                    case part.shown of
                        Just shown ->
                            ( start + Tuple.second (layoutLine fontSize part.font shown)
                            , List.repeat (String.length part.text) (Quantity (toUiRound start)) :: done
                            )

                        Nothing ->
                            let
                                ( placed, width ) =
                                    layoutLine fontSize part.font part.text
                            in
                            ( start + width
                            , List.concatMap
                                (\( at, cluster ) ->
                                    case cluster of
                                        OneChar char ->
                                            List.repeat (Emoji.charLength char) (Quantity (toUiRound (start + at)))

                                        OneEmoji emoji ->
                                            List.repeat (String.length emoji) (Quantity (toUiRound (start + at)))
                                )
                                placed
                                :: done
                            )
                )
                ( 0, [] )
                parts
    in
    List.concat (List.reverse ([ Quantity (toUiRound end) ] :: positions))


{-| Text in one colour and font at a position (its top left). '\\n' starts a new line.
-}
text :
    Units.UiScale
    -> Color
    -> FontSize
    -> Font
    -> Bounds Units.UiPixels
    -> String
    -> Coord Units.UiPixels
    -> List (Triangle Units.DevicePixels)
text uiScale color fontSize font clip string position =
    customText
        uiScale
        fontSize
        clip
        [ { text = string, color = color, font = font, decorations = [], link = Nothing } ]
        position


{-| Runs of text, each in its own colour and font but all the same size, one after
another from a position (the top left). '\\n' in any of them starts a new line.
-}
customText :
    Units.UiScale
    -> FontSize
    -> Bounds Units.UiPixels
    -> List Segment
    -> Coord Units.UiPixels
    -> List (Triangle Units.DevicePixels)
customText uiScale fontSize clip segments position =
    let
        s =
            Units.scaleInt uiScale

        ( x, y ) =
            Coord.toTuple position

        deviceClip =
            { left = Quantity.unwrap (Coord.x clip.topLeft) * s
            , right = Quantity.unwrap (Coord.x clip.bottomRight) * s
            , top = Quantity.unwrap (Coord.y clip.topLeft) * s
            , bottom = Quantity.unwrap (Coord.y clip.bottomRight) * s
            }

        height =
            lineHeightRaw fontSize

        ascent =
            (lineMetrics fontSize).ascent

        -- The lines that can reach into the clip, found without splitting the rest of
        -- the text into lines: a long text drawn in a small viewport is mostly outside.
        firstLine : Int
        firstLine =
            max 0 ((Quantity.unwrap (Coord.y clip.topLeft) - y) // height - 2)

        lastLine : Int
        lastLine =
            (Quantity.unwrap (Coord.y clip.bottomRight) - y) // height + 2
    in
    List.indexedMap
        (\index line ->
            let
                lineIndex =
                    firstLine + index

                top =
                    y + lineIndex * height
            in
            -- Lines well outside the clip (a line's height away, as a glyph can reach a
            -- little past its line) draw nothing, so they aren't laid out.
            if (top + 2 * height) * s <= deviceClip.top || (top - height) * s >= deviceClip.bottom then
                []

            else
                let
                    baseline =
                        (top + ascent) * s

                    -- Each segment laid out and drawn in one go, from where the last one ended
                    -- (1/64 UI pixels from the text's left), and where each starts and ends
                    -- (1/64 device pixels), for the lines across them.
                    ( _, spansRev, glyphsRev ) =
                        List.foldl
                            (\segment ( pen64, spansAcc, glyphsAcc ) ->
                                let
                                    left64 =
                                        (x * 64 + pen64) * s

                                    ( glyphs, width ) =
                                        case segment.font of
                                            Mono ->
                                                ( monoRun
                                                    s
                                                    fontSize
                                                    deviceClip
                                                    segment.color
                                                    ( (left64 + 32) // 64
                                                    , (top + ascent - pixelBaseline * monoScale fontSize) * s
                                                    )
                                                    segment.text
                                                , String.length segment.text
                                                    * Tuple.first monoCharSize
                                                    * monoScale fontSize
                                                    * 64
                                                )

                                            Sans style ->
                                                sansRunWidth
                                                    s
                                                    fontSize
                                                    style
                                                    deviceClip
                                                    segment.color
                                                    ( left64, baseline )
                                                    segment.text
                                in
                                ( pen64 + width
                                , { left64 = left64, right64 = (x * 64 + pen64 + width) * s, segment = segment }
                                    :: spansAcc
                                , glyphs :: glyphsAcc
                                )
                            )
                            ( 0, [], [] )
                            line

                    spans =
                        List.reverse spansRev
                in
                List.concat (List.reverse glyphsRev)
                    ++ decorationRun s fontSize deviceClip baseline Underline Fonts.underline spans
                    ++ decorationRun s fontSize deviceClip baseline Strikethrough Fonts.strikethrough spans
        )
        (segmentLines (linesBetween firstLine lastLine segments))
        |> List.concat


{-| The part of the segments from the start of line `first` to the end of line `last`
(counting from 0, lines ending at each '\\n'). The segments after it aren't looked at.
-}
linesBetween : Int -> Int -> List Segment -> List Segment
linesBetween first last segments =
    if last < first then
        []

    else
        linesBetweenHelper first last 0 segments []


linesBetweenHelper : Int -> Int -> Int -> List Segment -> List Segment -> List Segment
linesBetweenHelper first last line segments acc =
    case segments of
        segment :: rest ->
            if line > last then
                List.reverse acc

            else
                let
                    -- Where the segment's '\\n's are: it starts on `line` and ends on
                    -- `line + List.length newlines`.
                    newlines : List Int
                    newlines =
                        String.indexes "\n" segment.text

                    endLine : Int
                    endLine =
                        line + List.length newlines
                in
                if endLine < first then
                    linesBetweenHelper first last endLine rest acc

                else
                    let
                        start : Int
                        start =
                            if line >= first then
                                0

                            else
                                List.drop (first - line - 1) newlines
                                    |> List.head
                                    |> Maybe.map ((+) 1)
                                    |> Maybe.withDefault 0

                        end : Int
                        end =
                            if endLine <= last then
                                String.length segment.text

                            else
                                List.drop (last - line) newlines
                                    |> List.head
                                    |> Maybe.withDefault (String.length segment.text)
                    in
                    linesBetweenHelper
                        first
                        last
                        endLine
                        rest
                        ({ segment | text = String.slice start end segment.text } :: acc)

        [] ->
            List.reverse acc


{-| One kind of line across one line of text: a rectangle for each run of segments next to
each other that have it and share a colour. It's as thick as the font says, rounded to
whole device pixels (at least one), and its edges are on whole pixels.
-}
decorationRun :
    Int
    -> FontSize
    -> { left : Int, right : Int, top : Int, bottom : Int }
    -> Int
    -> Decoration
    -> TrueType.Line
    -> List { left64 : Int, right64 : Int, segment : Segment }
    -> List (Triangle Units.DevicePixels)
decorationRun s fontSize deviceClip baseline decoration line spans =
    let
        size =
            sansSize fontSize * s

        thickness =
            max 1 (round (toFloat (line.thickness * size) / 1000))

        top =
            baseline + round (toFloat (-line.middle * size) / 1000 - toFloat thickness / 2)

        runs =
            List.foldr
                (\{ left64, right64, segment } acc ->
                    if not (List.member decoration segment.decorations) || right64 <= left64 then
                        acc

                    else
                        case acc of
                            next :: rest ->
                                if next.left64 == right64 && next.color == segment.color then
                                    { next | left64 = left64 } :: rest

                                else
                                    { left64 = left64, right64 = right64, color = segment.color } :: acc

                            [] ->
                                [ { left64 = left64, right64 = right64, color = segment.color } ]
                )
                []
                spans
    in
    List.concatMap
        (\run ->
            let
                left =
                    (run.left64 + 32) // 64
            in
            clippedSprite
                run.color
                deviceClip
                ( left, top )
                ( (run.right64 + 32) // 64 - left, thickness )
                ( 2, 2 )
                ( 4, 4 )
                |> fromSprite Sprites.Solid
        )
        runs


{-| One line of the pixel font, from its top left in device pixels.
-}
monoRun :
    Int
    -> FontSize
    -> { left : Int, right : Int, top : Int, bottom : Int }
    -> Color
    -> ( Int, Int )
    -> String
    -> List (Triangle Units.DevicePixels)
monoRun s fontSize deviceClip color ( left, top ) string =
    let
        m =
            monoScale fontSize * s

        ( charW, charH ) =
            monoCharSize
    in
    List.foldl
        (\piece state ->
            case piece of
                Emoji.Plain plain ->
                    String.foldl
                        (\char ( x, acc ) ->
                            ( x + Emoji.charLength char * charW * m
                            , if char == ' ' then
                                acc

                              else if asciiIndex char == Nothing && Fonts.has char then
                                monoOther
                                    color
                                    deviceClip
                                    (sansSize fontSize * s)
                                    ( x, top + pixelBaseline * m )
                                    (charW * m)
                                    char
                                    :: acc

                              else
                                clippedSprite color
                                    deviceClip
                                    ( x, top )
                                    ( charW * m, charH * m )
                                    (charTexturePosition char)
                                    monoCharSize
                                    :: acc
                            )
                        )
                        state
                        plain

                Emoji.Emoji number emoji ->
                    let
                        ( x, acc ) =
                            state

                        end : Int
                        end =
                            x + String.length emoji * charW * m
                    in
                    ( end
                    , emojiPicture
                        color
                        { deviceClip | left = max x deviceClip.left, right = min end deviceClip.right }
                        number
                        (emojiSize fontSize * s)
                        ( (x + end - emojiSize fontSize * s) // 2
                        , top
                            + (pixelBaseline * monoScale fontSize - emojiMiddle fontSize - emojiSize fontSize // 2)
                            * s
                        )
                        :: acc
                    )
        )
        ( left, [] )
        (Emoji.pieces (hasGlyph Mono) string)
        |> Tuple.second
        |> List.reverse
        |> List.concat


{-| A character that the pixel font doesn't have but the others do, in the middle of a pixel font character's
place, whose left end and baseline are given: at most `size`, and smaller if it wouldn't fit.
-}
monoOther :
    Color
    -> { left : Int, right : Int, top : Int, bottom : Int }
    -> Int
    -> ( Int, Int )
    -> Int
    -> Char
    -> List (Triangle Units.DevicePixels)
monoOther color deviceClip size ( left, baseline ) width char =
    let
        code : Int
        code =
            Char.toCode char

        advance : Int
        advance =
            (Fonts.glyph (Fonts.sized Fonts.Regular size) code).advance

        fitting : Int
        fitting =
            min size (width * 1000 // max 1 advance)

        glyph : Fonts.Glyph
        glyph =
            Fonts.glyph (Fonts.sized Fonts.Regular fitting) code
    in
    if glyph.width == 0 then
        []

    else
        glyphPicture color
            deviceClip
            glyph
            0
            ( left + (width - advance * fitting // 1000) // 2, baseline )


{-| An emoji's picture, `size` device pixels across and down, with its top left corner at a
point. It has its own colours, but is as see-through as `color`.
-}
emojiPicture :
    Color
    -> { left : Int, right : Int, top : Int, bottom : Int }
    -> Int
    -> Int
    -> ( Int, Int )
    -> List (Triangle Units.DevicePixels)
emojiPicture color deviceClip number size ( left, top ) =
    let
        chunkSize : Int
        chunkSize =
            Image.chunkSize

        across : Int
        across =
            (size + chunkSize - 1) // chunkSize

        tint : Color
        tint =
            Color.rgba255 255 255 255 (modBy 256 (Color.toInt color))
    in
    List.range 0 (across * across - 1)
        |> List.concatMap
            (\chunk ->
                let
                    x : Int
                    x =
                        modBy across chunk * chunkSize

                    y : Int
                    y =
                        chunk // across * chunkSize

                    shown : ( Int, Int )
                    shown =
                        ( min chunkSize (size - x), min chunkSize (size - y) )
                in
                clippedSprite tint deviceClip ( left + x, top + y ) shown ( 0, 0 ) shown
                    |> List.map
                        (\(Triangle t) ->
                            Triangle
                                { t
                                    | uvSpace = InEmoji { emoji = number, size = size, chunk = chunk }
                                    , tile =
                                        Just
                                            { left = 0, top = 0, width = chunkSize, height = chunkSize, edge = Clamp }
                                }
                        )
            )


{-| One line of Noto Sans in a style, from where it starts on the baseline (across in
1/64 device pixels, down in device pixels), drawn with the face for the device size, and
how wide it is (1/64 UI pixels, as `layoutLine` measures it): it's laid out once, for both.
Each glyph goes on the whole pixel left of where its pen is, in the atlas copy shifted
right by the nearest number of 1/`Fonts.Glyph.copies` pixels to the rest, so its shape is
never resampled. Advances and kerning are in font units and the same for every face.
-}
sansRunWidth :
    Int
    -> FontSize
    -> Style
    -> { left : Int, right : Int, top : Int, bottom : Int }
    -> Color
    -> ( Int, Int )
    -> String
    -> ( List (Triangle Units.DevicePixels), Int )
sansRunWidth s fontSize style deviceClip color ( left64, baseline ) string =
    let
        m : Metrics
        m =
            metrics style

        font : Fonts.Sized
        font =
            Fonts.sized (fontFile style) (sansSize fontSize * s)

        step :
            Char
            -> ( Int, Int, List (List (Triangle Units.DevicePixels)) )
            -> ( Int, Int, List (List (Triangle Units.DevicePixels)) )
        step char ( pen, previous, acc ) =
            let
                code : Int
                code =
                    Char.toCode char

                at : Int
                at =
                    pen + kernAfter m previous code

                glyph : Fonts.Glyph
                glyph =
                    Fonts.glyph font code
            in
            ( at + glyph.advance
            , code
            , if glyph.width == 0 then
                acc

              else
                let
                    -- Where the pen is, in 1/copies device pixels.
                    steps : Int
                    steps =
                        round (toFloat ((left64 + unitsTo64 font.size at) * glyph.copies) / 64)

                    copy : Int
                    copy =
                        modBy glyph.copies steps
                in
                glyphPicture color
                    deviceClip
                    glyph
                    copy
                    ( (steps - copy) // glyph.copies, baseline )
                    :: acc
            )

        ( end, _, drawn ) =
            List.foldl
                (\piece state ->
                    case piece of
                        Emoji.Plain plain ->
                            String.foldl step state plain

                        Emoji.Emoji number _ ->
                            let
                                ( pen, _, acc ) =
                                    state

                                size : Int
                                size =
                                    emojiSize fontSize * s

                                -- In the middle of the room it has, on the nearest whole pixel.
                                pictureLeft : Int
                                pictureLeft =
                                    round
                                        (toFloat
                                            (left64 + unitsTo64 font.size pen + unitsTo64 font.size emojiAdvance // 2)
                                            / 64
                                            - toFloat size
                                            / 2
                                        )
                            in
                            ( pen + emojiAdvance
                            , Char.toCode ' '
                            , emojiPicture
                                color
                                deviceClip
                                number
                                size
                                ( pictureLeft, baseline - emojiMiddle fontSize * s - size // 2 )
                                :: acc
                            )
                )
                ( 0, Char.toCode ' ', [] )
                (Emoji.pieces (hasGlyph (Sans style)) string)
    in
    ( List.concat (List.reverse drawn), unitsTo64 (sansSize fontSize) end )


{-| One of a glyph's copies, with the pen on a whole pixel on the baseline.
-}
glyphPicture :
    Color
    -> { left : Int, right : Int, top : Int, bottom : Int }
    -> Fonts.Glyph
    -> Int
    -> ( Int, Int )
    -> List (Triangle Units.DevicePixels)
glyphPicture color deviceClip glyph copy ( penX, baseline ) =
    clippedSprite color
        deviceClip
        ( penX + glyph.left, baseline + glyph.top )
        ( glyph.width, glyph.height )
        ( 0, 0 )
        ( glyph.width, glyph.height )
        |> List.map (\(Triangle t) -> Triangle { t | uvSpace = InGlyph (glyph.key + copy) })


clippedSprite :
    Color
    -> { left : Int, right : Int, top : Int, bottom : Int }
    -> ( Int, Int )
    -> ( Int, Int )
    -> ( Int, Int )
    -> ( Int, Int )
    -> List (Triangle units)
clippedSprite color { left, right, top, bottom } ( x, y ) ( w, h ) ( tx, ty ) ( tw, th ) =
    let
        shownLeft =
            max x left

        shownRight =
            min (x + w) right

        shownTop =
            max y top

        shownBottom =
            min (y + h) bottom
    in
    if shownRight <= shownLeft || shownBottom <= shownTop then
        []

    else
        sprite
            color
            ( shownLeft, shownTop )
            ( shownRight - shownLeft, shownBottom - shownTop )
            ( tx + (shownLeft - x) * tw // w, ty + (shownTop - y) * th // h )
            ( (shownRight - shownLeft) * tw // w, (shownBottom - shownTop) * th // h )


{-| One character of the pixel font, 10 x 18 UI pixels, with its top left corner at the
given point. A space draws nothing.
-}
monoChar : Color -> Coord units -> Char -> List (Triangle units)
monoChar color position char =
    if char == ' ' then
        []

    else
        sprite color (Coord.toTuple position) monoCharSize (charTexturePosition char) monoCharSize


{-| The size of text: its widest line by its lines.
-}
textSize : FontSize -> Font -> String -> Coord Units.UiPixels
textSize fontSize font string =
    customTextSize
        fontSize
        [ { text = string, color = Color.textColor, font = font, decorations = [], link = Nothing } ]


{-| The size of `customText`'s segments: its widest line by its lines.
-}
customTextSize : FontSize -> List Segment -> Coord Units.UiPixels
customTextSize fontSize segments =
    let
        lines =
            segmentLines segments
    in
    Coord.xy
        (lines
            |> List.map
                (\line ->
                    toUiCeiling (List.foldl (\segment sum -> sum + width64 fontSize segment.font segment.text) 0 line)
                )
            |> List.maximum
            |> Maybe.withDefault 0
        )
        (List.length lines * lineHeightRaw fontSize)


{-| Text cut short with "…" to fit in `maxWidth`.
-}
ellipsis : FontSize -> Font -> Quantity Int Units.UiPixels -> String -> String
ellipsis fontSize font maxWidth string =
    let
        ( placed, end ) =
            layoutLine fontSize font string

        max64 : Int
        max64 =
            Quantity.unwrap maxWidth * 64
    in
    if end <= max64 then
        string

    else
        let
            -- Where the dots would end after each character's start, from one layout of
            -- the whole line, so a long string isn't measured again for every character
            -- dropped. ellipsisHelper then checks the guess (kerning can move it by one).
            dotsWidth : Int
            dotsWidth =
                Tuple.second (layoutLine fontSize font (ellipsisDots font))
        in
        placed
            |> List.take (countFitting (max64 - dotsWidth) placed)
            |> List.concatMap
                (\( _, cluster ) ->
                    case cluster of
                        OneChar char ->
                            [ char ]

                        OneEmoji emoji ->
                            String.toList emoji
                )
            |> String.fromList
            |> ellipsisHelper (String.length string + 1) fontSize font (Quantity.unwrap maxWidth)


{-| How many characters, from the first, start no further right than `limit`.
-}
countFitting : Int -> List ( Int, Cluster ) -> Int
countFitting limit placed =
    countFittingHelper limit placed 0


countFittingHelper : Int -> List ( Int, Cluster ) -> Int -> Int
countFittingHelper limit placed count =
    case placed of
        ( at, _ ) :: rest ->
            if at <= limit then
                countFittingHelper limit rest (count + 1)

            else
                count

        [] ->
            count


ellipsisDots : Font -> String
ellipsisDots font =
    case font of
        Mono ->
            "..."

        Sans _ ->
            "…"


ellipsisHelper : Int -> FontSize -> Font -> Int -> String -> String
ellipsisHelper stepsLeft fontSize font maxWidth string =
    if stepsLeft <= 0 then
        ellipsisDots font

    else
        let
            candidate =
                String.trimRight string ++ ellipsisDots font
        in
        if String.isEmpty string || textWidthRaw fontSize font candidate <= maxWidth then
            candidate

        else
            ellipsisHelper
                (stepsLeft - 1)
                fontSize
                font
                maxWidth
                (String.left (Emoji.stepBack string (String.length string)) string)


{-| Breaks text into lines at most `maxWidth` wide, between words. A word wider than
that gets a line of its own.
-}
wrap : FontSize -> Font -> Quantity Int Units.UiPixels -> String -> String
wrap fontSize font maxWidth string =
    String.words string
        |> List.foldl
            (\word lines ->
                case lines of
                    line :: rest ->
                        if textWidthRaw fontSize font (line ++ " " ++ word) <= Quantity.unwrap maxWidth then
                            (line ++ " " ++ word) :: rest

                        else
                            word :: line :: rest

                    [] ->
                        [ word ]
            )
            []
        |> List.reverse
        |> String.join "\n"


{-| Like `wrapLines`, with the lines joined by '\\n' again, ready for `customText`.
-}
wrapSegments : FontSize -> Quantity Int Units.UiPixels -> List Segment -> List Segment
wrapSegments fontSize maxWidth segments =
    joinLines (wrapLines fontSize maxWidth segments)


{-| Lines of segments joined into one list, with a '\\n' between each two. Segments next
to each other that look the same are joined into one, across lines too, so a long text
in one colour and font stays one segment (`customText` finds the lines it draws in it).
The '\\n' looks like the segment before it.
-}
joinLines : List (List Segment) -> List Segment
joinLines lines =
    let
        style : Segment
        style =
            List.concat lines
                |> List.head
                |> Maybe.withDefault
                    { text = "", color = Color.textColor, font = Sans Regular, decorations = [], link = Nothing }

        -- The segments in order, each '\\n' a segment of its own.
        withNewlines : List Segment
        withNewlines =
            case lines of
                first :: rest ->
                    List.foldl
                        (\line ( acc, last ) ->
                            ( List.reverse line ++ ({ last | text = "\n" } :: acc)
                            , List.foldl (\segment _ -> segment) last line
                            )
                        )
                        ( List.reverse first, List.foldl (\segment _ -> segment) style first )
                        rest
                        |> Tuple.first
                        |> List.reverse

                [] ->
                    []
    in
    -- Texts of a run of segments that look the same are kept (last first) and joined
    -- once at the end of the run, rather than added one by one. A run is cut every
    -- `joinedLength` characters: eco makes a longer String.concat a rope as deep as the
    -- list is long, which String.slice then overflows the stack on
    -- (/mnt/project-files/elm-os/eco-concat-deep-rope-sscce.tar.gz).
    case withNewlines of
        first :: rest ->
            let
                run : { look : Segment, texts : List String, length : Int }
                run =
                    { look = first, texts = [ first.text ], length = String.length first.text }

                finish : { look : Segment, texts : List String, length : Int } -> Segment
                finish done =
                    let
                        look : Segment
                        look =
                            done.look
                    in
                    { look | text = String.concat (List.reverse done.texts) }

                ( lastRun, finished ) =
                    List.foldl
                        (\segment ( current, acc ) ->
                            if sameLook current.look segment && current.length < joinedLength then
                                ( { current
                                    | texts = segment.text :: current.texts
                                    , length = current.length + String.length segment.text
                                  }
                                , acc
                                )

                            else
                                ( { look = segment, texts = [ segment.text ], length = String.length segment.text }
                                , finish current :: acc
                                )
                        )
                        ( run, [] )
                        rest
            in
            List.reverse (finish lastRun :: finished)

        [] ->
            []


{-| How long `joinLines` lets a segment get by joining (see there).
-}
joinedLength : Int
joinedLength =
    16384


{-| Whether two segments are drawn alike, so they can be one.
-}
sameLook : Segment -> Segment -> Bool
sameLook a b =
    a.color == b.color && a.font == b.font && a.decorations == b.decorations && a.link == b.link


{-| Segments broken into lines at most `maxWidth` wide: at each '\\n', and at the space
before a word that would go past the end of the line (that space is left out). A word
wider than a whole line is broken between characters. Next to each other, segments of
the same colour and font are joined into one.

Each word is measured once, so this takes time in proportion to the length of the text.

-}
wrapLines : FontSize -> Quantity Int Units.UiPixels -> List Segment -> List (List Segment)
wrapLines fontSize maxWidth segments =
    wrapLinesHelper fontSize maxWidth segments |> Tuple.first


{-| `wrapSegments`, and the size of the text it gives (as `customTextSize` would
measure it), from the same measurements: wrapping already measures every word, so
measuring the lines again would double the work.
-}
wrapWithSize : FontSize -> Quantity Int Units.UiPixels -> List Segment -> ( List Segment, Coord Units.UiPixels )
wrapWithSize fontSize maxWidth segments =
    let
        ( lines, widest ) =
            wrapLinesHelper fontSize maxWidth segments
    in
    ( joinLines lines, Coord.xy (toUiCeiling widest) (List.length lines * lineHeightRaw fontSize) )


{-| The wrapped lines, and how wide the widest is (1/64 UI pixels).
-}
wrapLinesHelper : FontSize -> Quantity Int Units.UiPixels -> List Segment -> ( List (List Segment), Int )
wrapLinesHelper fontSize maxWidth segments =
    List.foldl
        (\line ( lines, widest ) ->
            let
                state : WrapState
                state =
                    if List.all (\segment -> segment.font == Mono) line then
                        wrapMonoLine fontSize (Quantity.unwrap maxWidth * 64) line

                    else
                        wrapLine fontSize (Quantity.unwrap maxWidth * 64) line
            in
            ( List.reverse state.current :: state.lines ++ lines, max widest (max state.widest state.x) )
        )
        ( [], 0 )
        (segmentLines segments)
        |> Tuple.mapFirst List.reverse


{-| Where the greedy line breaking has got to: the lines done (last first), the
segments of the current line (last first), how wide the current line is so far, and
the widest line done (1/64 UI pixels).
-}
type alias WrapState =
    { lines : List (List Segment), current : List Segment, x : Int, widest : Int }


{-| Part of a line's `index`th segment: its text from `start` to `end` (as String.slice
counts), and how wide that is (1/64 UI pixels). A word is one or more of these, and so
is the space before it.
-}
type alias Piece =
    { index : Int, segment : Segment, start : Int, end : Int, width : Int }


{-| `WrapState` while a line is being broken, with the word being read: the space before
it, its pieces (last first) and their width. The end of the current line is kept as
`open`, a piece of one segment that grows while the words placed come one after another
in it, so that its text is cut out (String.slice) once rather than added up word by word.
-}
type alias Scan =
    { lines : List (List Segment)
    , current : List Segment
    , open : Maybe Piece
    , x : Int
    , widest : Int
    , space : Maybe Piece
    , pieces : List Piece
    , wordWidth : Int
    }


{-| `wrapLine` for a line all in the pixel font, where every character is as wide as the
next: broken wherever a line is full, with no regard for words (so no word is measured),
and every line it goes on to starts with a faint `wrapMarker`, which takes a character's
room. Each line is slices of the segments' texts.
-}
wrapMonoLine : FontSize -> Int -> List Segment -> WrapState
wrapMonoLine fontSize limit64 line =
    let
        charWidth : Int
        charWidth =
            Tuple.first monoCharSize * monoScale fontSize * 64

        -- How many characters fit on a line: at least two, the marker and one more.
        perLine : Int
        perLine =
            max 2 (limit64 // charWidth)

        marker : Segment
        marker =
            { text = wrapMarker, color = Color.wrapMarkerColor, font = Mono, decorations = [], link = Nothing }

        -- The rest of `segment` from `offset` on, onto the line, and as many more
        -- lines as it takes. `cut` is the last place to cut its text at or before another.
        place : Int -> (Int -> Int) -> Segment -> Int -> Int -> MonoWrap -> MonoWrap
        place stepsLeft cut segment length offset state =
            let
                room : Int
                room =
                    perLine - state.column

                end : Int
                end =
                    let
                        whole : Int
                        whole =
                            cut (offset + room)
                    in
                    if whole > offset || state.column > 1 then
                        max offset whole

                    else
                        -- An emoji longer than a line, which has to be cut.
                        offset + room
            in
            if stepsLeft <= 0 || length - offset <= room then
                { state
                    | current =
                        if offset == 0 then
                            pushSegment segment state.current

                        else if offset == length then
                            state.current

                        else
                            pushSegment { segment | text = String.dropLeft offset segment.text } state.current
                    , column = state.column + length - offset
                }

            else
                place
                    (stepsLeft - 1)
                    cut
                    segment
                    length
                    end
                    { lines =
                        List.reverse
                            (pushSegment
                                { segment | text = String.slice offset end segment.text }
                                state.current
                            )
                            :: state.lines
                    , current = [ marker ]
                    , column = 1
                    }

        done : MonoWrap
        done =
            List.foldl
                (\segment state ->
                    place
                        (2 * String.length segment.text + 1)
                        (if Emoji.mayHaveEmoji segment.text then
                            Emoji.snap segment.text

                         else
                            identity
                        )
                        segment
                        (String.length segment.text)
                        0
                        state
                )
                { lines = [], current = [], column = 0 }
                line
    in
    { lines = done.lines
    , current = List.filter (\segment -> segment.text /= "") done.current
    , x = done.column * charWidth
    , widest =
        if List.isEmpty done.lines then
            0

        else
            perLine * charWidth
    }


{-| Drawn at the start of every line a long line in the pixel font wraps onto, in
`Color.wrapMarkerColor`, so it doesn't read as part of the text.
-}
wrapMarker : String
wrapMarker =
    "└"


{-| `wrapMonoLine`'s state: the lines done (last first), the current line's segments (last
first) and how many characters it holds.
-}
type alias MonoWrap =
    { lines : List (List Segment), current : List Segment, column : Int }


{-| One line (no '\\n' in it) broken at the spaces before words that would go past
`limit64`. Words are found with String.indexes and each is measured once.
-}
wrapLine : FontSize -> Int -> List Segment -> WrapState
wrapLine fontSize limit64 line =
    let
        scanSegment : Segment -> ( Int, Scan ) -> ( Int, Scan )
        scanSegment segment ( index, scan ) =
            let
                addPiece : Int -> Int -> Scan -> Scan
                addPiece start end scan2 =
                    if start == end then
                        scan2

                    else
                        let
                            width : Int
                            width =
                                width64 fontSize segment.font (String.slice start end segment.text)
                        in
                        { scan2
                            | pieces =
                                { index = index, segment = segment, start = start, end = end, width = width }
                                    :: scan2.pieces
                            , wordWidth = scan2.wordWidth + width
                        }

                spaceWidth : Int
                spaceWidth =
                    width64 fontSize segment.font " "

                ( lastStart, scanned ) =
                    List.foldl
                        (\at ( start, scan2 ) ->
                            let
                                placed : Scan
                                placed =
                                    placeWord fontSize limit64 (addPiece start at scan2)
                            in
                            ( at + 1
                            , { placed
                                | space =
                                    Just
                                        { index = index
                                        , segment = segment
                                        , start = at
                                        , end = at + 1
                                        , width = spaceWidth
                                        }
                              }
                            )
                        )
                        ( 0, scan )
                        (String.indexes " " segment.text)
            in
            ( index + 1, addPiece lastStart (String.length segment.text) scanned )

        ( _, lastWord ) =
            List.foldl
                scanSegment
                ( 0
                , { lines = []
                  , current = []
                  , open = Nothing
                  , x = 0
                  , widest = 0
                  , space = Nothing
                  , pieces = []
                  , wordWidth = 0
                  }
                )
                line

        done : Scan
        done =
            placeWord fontSize limit64 lastWord
    in
    { lines = done.lines, current = flushOpen done, x = done.x, widest = done.widest }


{-| The segment a piece is.
-}
pieceSegment : Piece -> Segment
pieceSegment piece =
    let
        segment : Segment
        segment =
            piece.segment
    in
    { segment | text = String.slice piece.start piece.end segment.text }


{-| The current line's segments (last first), with its `open` piece made a segment.
-}
flushOpen : Scan -> List Segment
flushOpen scan =
    case scan.open of
        Just open ->
            pushSegment (pieceSegment open) scan.current

        Nothing ->
            scan.current


{-| Adds a piece to the end of the current line.
-}
pushPiece : Piece -> Scan -> Scan
pushPiece piece scan =
    case scan.open of
        Just open ->
            if open.index == piece.index && open.end == piece.start then
                { scan | open = Just { open | end = piece.end } }

            else
                { scan | current = pushSegment (pieceSegment open) scan.current, open = Just piece }

        Nothing ->
            { scan | open = Just piece }


{-| Puts the word read so far (and the space before it) on the current line if it fits,
otherwise on a new line without the space, otherwise breaks it (`breakWord`).
-}
placeWord : FontSize -> Int -> Scan -> Scan
placeWord fontSize limit64 scan =
    let
        spaceWidth : Int
        spaceWidth =
            case scan.space of
                Just space ->
                    space.width

                Nothing ->
                    0

        pieces : List Piece
        pieces =
            List.reverse scan.pieces

        cleared : Scan
        cleared =
            { scan | space = Nothing, pieces = [], wordWidth = 0 }

        breakPieces : Scan -> Scan
        breakPieces from =
            let
                broken : WrapState
                broken =
                    breakWord
                        fontSize
                        limit64
                        (List.map pieceSegment pieces)
                        { lines = from.lines, current = flushOpen from, x = from.x, widest = from.widest }
            in
            { from
                | lines = broken.lines
                , current = broken.current
                , open = Nothing
                , x = broken.x
                , widest = broken.widest
            }
    in
    if scan.x + spaceWidth + scan.wordWidth <= limit64 then
        List.foldl
            pushPiece
            (case scan.space of
                Just space ->
                    pushPiece space cleared

                Nothing ->
                    cleared
            )
            pieces
            |> (\placed -> { placed | x = scan.x + spaceWidth + scan.wordWidth })

    else if scan.x == 0 then
        -- Nothing on the line yet, and the word is too wide for it on its own.
        breakPieces cleared

    else
        let
            newLine : Scan
            newLine =
                { cleared
                    | lines = List.reverse (flushOpen cleared) :: cleared.lines
                    , current = []
                    , open = Nothing
                    , x = 0
                    , widest = max scan.widest scan.x
                }
        in
        if scan.wordWidth <= limit64 then
            List.foldl pushPiece { newLine | x = scan.wordWidth } pieces

        else
            breakPieces newLine


{-| A word too wide for a line, put on the current line (which is empty) one character
at a time, starting a new line whenever the next character won't fit.
-}
breakWord : FontSize -> Int -> List Segment -> WrapState -> WrapState
breakWord fontSize limit64 pieces state =
    List.foldl
        (\piece state2 ->
            let
                ( placed, end ) =
                    layoutLine fontSize piece.font piece.text

                ends : List Int
                ends =
                    List.map Tuple.first (List.drop 1 placed) ++ [ end ]
            in
            List.map2 (\( start, cluster ) charEnd -> ( cluster, charEnd - start )) placed ends
                |> List.foldl
                    (\( cluster, charWidth ) state3 ->
                        let
                            segment : Segment
                            segment =
                                { piece | text = clusterToString cluster }
                        in
                        if state3.x + charWidth > limit64 && state3.x > 0 then
                            { lines = List.reverse state3.current :: state3.lines
                            , current = [ segment ]
                            , x = charWidth
                            , widest = max state3.widest state3.x
                            }

                        else
                            { state3 | current = pushSegment segment state3.current, x = state3.x + charWidth }
                    )
                    state2
        )
        state
        pieces


{-| Adds a segment to the end of a line kept last first, joining it to the last one if
they look the same.
-}
pushSegment : Segment -> List Segment -> List Segment
pushSegment segment line =
    case line of
        last :: rest ->
            if sameLook last segment then
                { last | text = last.text ++ segment.text } :: rest

            else
                segment :: line

        [] ->
            [ segment ]


{-| How far text moves the pen (1/64 UI pixels): `layoutLine`'s end, without making
a list of where each character goes. Word wrap measures every word with this, so it
looks glyphs up in `Metrics` rather than in the fonts.
-}
width64 : FontSize -> Font -> String -> Int
width64 fontSize font string =
    case font of
        Mono ->
            String.length string * Tuple.first monoCharSize * monoScale fontSize * 64

        Sans style ->
            let
                m : Metrics
                m =
                    metrics style
            in
            List.foldl
                (\piece state ->
                    case piece of
                        Emoji.Plain plain ->
                            String.foldl
                                (\char ( pen, previous ) ->
                                    let
                                        code : Int
                                        code =
                                            Char.toCode char
                                    in
                                    ( pen + advanceAfter m previous code, code )
                                )
                                state
                                plain

                        Emoji.Emoji _ _ ->
                            ( Tuple.first state + emojiAdvance, Char.toCode ' ' )
                )
                ( 0, Char.toCode ' ' )
                (Emoji.pieces (hasGlyph font) string)
                |> Tuple.first
                |> unitsTo64 (sansSize fontSize)


{-| How far a character moves the pen after `previous`, kerning and all, in font units.
-}
advanceAfter : Metrics -> Int -> Int -> Int
advanceAfter m previous code =
    if code < 128 && previous < 128 then
        FlatArray.get (previous * 128 + code) m.asciiPairs |> Maybe.withDefault 0

    else
        advanceOf m code


{-| Where the rows of one line of text start and end when it wraps to `limit` UI pixels:
after the last space that fits, or within a word that is wider than a row by itself. Unlike
`wrapLines`, every character is on a row, for text that is edited: the spaces a row ends with
may go past its edge. A part with `shown` isn't broken.
-}
wrapWords : FontSize -> Int -> List EditedPart -> List ( Int, Int )
wrapWords fontSize limit parts =
    let
        limit64 : Int
        limit64 =
            limit * 64

        -- Onto the row: a character, an emoji or a part with `shown`, `length` long in the
        -- String, which ends `end` from the left of the line.
        step : Bool -> Int -> Int -> WordWrap -> WordWrap
        step isSpace length end state =
            let
                next : Int
                next =
                    state.index + length
            in
            if isSpace then
                { state | index = next, pen = end, break = next, breakPen = end }

            else if end - state.startPen <= limit64 then
                { state | index = next, pen = end }

            else
                let
                    -- What is left of the word on the new row, which may still be too wide.
                    ( start, startPen, done ) =
                        if state.break > state.start && end - state.breakPen <= limit64 then
                            ( state.break, state.breakPen, ( state.start, state.break ) :: state.done )

                        else if state.break > state.start && state.break < state.index then
                            ( state.index
                            , state.pen
                            , ( state.break, state.index ) :: ( state.start, state.break ) :: state.done
                            )

                        else if state.index > state.start then
                            ( state.index, state.pen, ( state.start, state.index ) :: state.done )

                        else
                            ( state.start, state.startPen, state.done )
                in
                { state
                    | index = next
                    , pen = end
                    , start = start
                    , startPen = startPen
                    , done = done
                }

        partStep : EditedPart -> WordWrap -> WordWrap
        partStep part before =
            case part.shown of
                Just shown ->
                    step
                        False
                        (String.length part.text)
                        (before.pen + Tuple.second (layoutLine fontSize part.font shown))
                        before

                Nothing ->
                    case part.font of
                        Mono ->
                            let
                                advance : Int
                                advance =
                                    Tuple.first monoCharSize * monoScale fontSize * 64
                            in
                            List.foldl
                                (\piece state ->
                                    case piece of
                                        Emoji.Plain plain ->
                                            String.foldl
                                                (\char next ->
                                                    step
                                                        (char == ' ')
                                                        (Emoji.charLength char)
                                                        (next.pen + Emoji.charLength char * advance)
                                                        next
                                                )
                                                state
                                                plain

                                        Emoji.Emoji _ emoji ->
                                            step
                                                False
                                                (String.length emoji)
                                                (state.pen + String.length emoji * advance)
                                                state
                                )
                                before
                                (Emoji.pieces (hasGlyph Mono) part.text)

                        Sans style ->
                            let
                                m : Metrics
                                m =
                                    metrics style

                                size : Int
                                size =
                                    sansSize fontSize

                                -- The pen in font units from where the part starts, so that
                                -- rounding never adds up along it.
                                stepChar : Char -> ( Int, Int, WordWrap ) -> ( Int, Int, WordWrap )
                                stepChar char ( units, previous, state ) =
                                    let
                                        code : Int
                                        code =
                                            Char.toCode char

                                        end : Int
                                        end =
                                            units + advanceAfter m previous code
                                    in
                                    ( end
                                    , code
                                    , step (char == ' ') (Emoji.charLength char) (before.pen + unitsTo64 size end) state
                                    )

                                ( _, _, after ) =
                                    List.foldl
                                        (\piece state ->
                                            case piece of
                                                Emoji.Plain plain ->
                                                    String.foldl stepChar state plain

                                                Emoji.Emoji _ emoji ->
                                                    let
                                                        ( units, _, wrap2 ) =
                                                            state
                                                    in
                                                    ( units + emojiAdvance
                                                    , Char.toCode ' '
                                                    , step
                                                        False
                                                        (String.length emoji)
                                                        (before.pen + unitsTo64 size (units + emojiAdvance))
                                                        wrap2
                                                    )
                                        )
                                        ( 0, Char.toCode ' ', before )
                                        (Emoji.pieces (hasGlyph part.font) part.text)
                            in
                            after

        wrapped : WordWrap
        wrapped =
            List.foldl
                partStep
                { done = [], start = 0, startPen = 0, break = 0, breakPen = 0, index = 0, pen = 0 }
                parts
    in
    List.reverse (( wrapped.start, wrapped.index ) :: wrapped.done)


{-| Where `wrapWords` has got to: the rows done (last first), where the current row starts, the
last place it could wrap, and the next character (each with where the pen is there, in 1/64 UI
pixels from the left of the line).
-}
type alias WordWrap =
    { done : List ( Int, Int )
    , start : Int
    , startPen : Int
    , break : Int
    , breakPen : Int
    , index : Int
    , pen : Int
    }


{-| A Noto Sans style's advances and kerning (font units, the same at every size), in
FlatArrays, which are quick to look things up in. `advances` has the characters below 2^16, by their
code. The others are for two ASCII characters, at first \* 128 + second: `kerning` is how much
closer or further apart they go, and `asciiPairs` that plus the second's advance, so one look-up for
most characters.
-}
type alias Metrics =
    { font : Fonts.Sized, advances : FlatArray Int, kerning : FlatArray Int, asciiPairs : FlatArray Int }


advanceOf : Metrics -> Int -> Int
advanceOf m code =
    case FlatArray.get code m.advances of
        Just advance ->
            advance

        Nothing ->
            (Fonts.glyph m.font code).advance


makeMetrics : Style -> Metrics
makeMetrics style =
    let
        font : Fonts.Sized
        font =
            Fonts.sized (fontFile style) (sansSize Small)

        kerning : FlatArray Int
        kerning =
            Fonts.asciiKerning (fontFile style)

        advances : FlatArray Int
        advances =
            Fonts.advances (fontFile style)
    in
    { font = font
    , advances = advances
    , kerning = kerning
    , asciiPairs =
        FlatArray.indexedMap (\i kern -> kern + (FlatArray.get (modBy 128 i) advances |> Maybe.withDefault 0)) kerning
    }


{-| How much closer (negative) or further from the character before it one goes.
-}
kernAfter : Metrics -> Int -> Int -> Int
kernAfter m previous code =
    if previous < 128 && code < 128 then
        FlatArray.get (previous * 128 + code) m.kerning |> Maybe.withDefault 0

    else
        0


{-| The metrics for a style, made once.
-}
metrics : Style -> Metrics
metrics style =
    case style of
        Regular ->
            regularMetrics

        Bold ->
            boldMetrics

        Italic ->
            italicMetrics

        BoldItalic ->
            boldItalicMetrics


regularMetrics : Metrics
regularMetrics =
    makeMetrics Regular


boldMetrics : Metrics
boldMetrics =
    makeMetrics Bold


italicMetrics : Metrics
italicMetrics =
    makeMetrics Italic


boldItalicMetrics : Metrics
boldItalicMetrics =
    makeMetrics BoldItalic


circle : Color -> Float -> ( Float, Float ) -> Float -> List (Triangle unit)
circle color s ( cx, cy ) r =
    List.range 0 11
        |> List.map
            (\i ->
                let
                    startAngle =
                        turns (toFloat i / 12)

                    endAngle =
                        turns (toFloat (i + 1) / 12)
                in
                triangle
                    color
                    ( cx * s, cy * s )
                    ( (cx + r * cos startAngle) * s, (cy + r * sin startAngle) * s )
                    ( (cx + r * cos endAngle) * s, (cy + r * sin endAngle) * s )
            )


{-| A disc for the corners of `roundedRectangle`: a picture of it, as slanted edges of triangles
aren't smoothed. It has two pixels to a UI pixel, which is right on a 2x screen, and blended
together on a 1x one.
-}
type Disc
    = Disc { radius : Int, chunk : Image.Chunk }


{-| `radius` is in UI pixels, 8 at most. It is slow to make, so keep it as a top level value.
-}
disc : Int -> Disc
disc radius =
    let
        middle : Float
        middle =
            2 * toFloat radius

        pixel : Int -> Color
        pixel index =
            let
                x : Float
                x =
                    toFloat (modBy Image.chunkSize index) + 0.5 - middle

                y : Float
                y =
                    toFloat (index // Image.chunkSize) + 0.5 - middle
            in
            Color.whiteWithAlpha (clamp 0 1 (middle + 0.5 - sqrt (x * x + y * y)))
    in
    Disc
        { radius = radius
        , chunk =
            Image.chunkFromPixels
                (Array.initialize (Image.chunkSize * Image.chunkSize) (\index -> Color.toInt (pixel index)))
        }


{-| A rectangle with some of its corners rounded, by as much as the disc's radius. It must be at
least twice that wide and tall.
-}
roundedRectangle :
    Color
    -> Disc
    -> { topLeft : Bool, topRight : Bool, bottomLeft : Bool, bottomRight : Bool }
    -> Coord Units.UiPixels
    -> Coord Units.UiPixels
    -> List (Triangle Units.UiPixels)
roundedRectangle color (Disc { radius, chunk }) rounded position size =
    let
        ( left, top ) =
            Coord.toTuple position

        ( width, height ) =
            Coord.toTuple size

        right : Int
        right =
            left + width

        bottom : Int
        bottom =
            top + height

        part : Int -> Int -> Int -> Int -> List (Triangle Units.UiPixels)
        part x1 y1 x2 y2 =
            rectangle
                color
                { topLeft = position, bottomRight = Coord.xy right bottom }
                (Coord.xy x1 y1)
                (Coord.xy (x2 - x1) (y2 - y1))

        -- How far a corner takes from the straight edge beside it.
        inset : Bool -> Int
        inset isRounded =
            if isRounded then
                radius

            else
                0

        -- A quarter of the disc, whose own top left corner is at `discLeft`, `discTop`.
        corner : Bool -> Int -> Int -> Int -> Int -> List (Triangle Units.UiPixels)
        corner isRounded x y discLeft discTop =
            if isRounded then
                chunkTriangles 1 0 chunk
                    |> scaleAndMove 0.5 ( toFloat discLeft, toFloat discTop )
                    |> clipTo
                        { left = toFloat x
                        , top = toFloat y
                        , right = toFloat (x + radius)
                        , bottom = toFloat (y + radius)
                        }
                    |> List.map (\(Triangle t) -> Triangle { t | color = color, sampling = Linear })

            else
                []
    in
    part (left + inset rounded.topLeft) top (right - inset rounded.topRight) (top + radius)
        ++ part left (top + radius) right (bottom - radius)
        ++ part (left + inset rounded.bottomLeft) (bottom - radius) (right - inset rounded.bottomRight) bottom
        ++ corner rounded.topLeft left top left top
        ++ corner rounded.topRight (right - radius) top (right - 2 * radius) top
        ++ corner rounded.bottomLeft left (bottom - radius) left (bottom - 2 * radius)
        ++ corner rounded.bottomRight (right - radius) (bottom - radius) (right - 2 * radius) (bottom - 2 * radius)
