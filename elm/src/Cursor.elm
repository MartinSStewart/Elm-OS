module Cursor exposing (Cursor(..), Image, encode, image, view, withPicture)

{-| The mouse cursor's shapes, the usual set a desktop has: which one shows is up to
`Ui.cursorAt` (a hand over buttons, an I-beam over text inputs) and Main.

Each shape is a sprite, elm/assets/Sprites/cursor-NAME.1x.webp and .2x.webp: a black
outline around a white fill, which is drawn in the cursor's colour, and a hot spot, the
pixel that points (Sprites.all). The host draws it on the display's cursor plane
(host/common/src/cursor.rs) from the atlas, where `encode` says it is; where there is no
cursor plane, `view` draws it.

-}

import Bytes.Encode
import Color exposing (Color)
import Coord exposing (Coord)
import Postcard
import Sprite
import Sprites
import Units


type Cursor
    = Arrow
    | Pointer
    | Text
    | Crosshair
    | Move
    | NotAllowed
    | Wait
    | ResizeNorthSouth
    | ResizeEastWest
    | ResizeNorthwestSoutheast
    | ResizeNortheastSouthwest
      -- No cursor, over a video.
    | Hidden


{-| Every shape there is a picture of, for a picture of them all (and the tests).
-}
withPicture : List Cursor
withPicture =
    [ Arrow
    , Pointer
    , Text
    , Crosshair
    , Move
    , NotAllowed
    , Wait
    , ResizeNorthSouth
    , ResizeEastWest
    , ResizeNorthwestSoutheast
    , ResizeNortheastSouthwest
    ]


{-| A shape's picture at one UI scale: where it is in the atlas (Sprites.Sprite).
-}
type alias Image =
    Sprites.Sprite


{-| What the host needs to draw the cursor (protocol's `CursorImage`): the picture's
size and hot spot in device pixels, then where its fill and outline are in the atlas.
-}
encode : Image -> List Bytes.Encode.Encoder
encode { width, height, hotSpot, fill, outline } =
    let
        spot ( x, y ) =
            Bytes.Encode.sequence [ Postcard.unsigned x, Postcard.unsigned y ]
    in
    [ Postcard.unsigned width
    , Postcard.unsigned height
    , Postcard.unsigned (Tuple.first hotSpot)
    , Postcard.unsigned (Tuple.second hotSpot)
    , spot fill
    , Postcard.maybe spot outline
    ]


{-| The cursor drawn with its hot spot at `position`, for when the host has no cursor
plane to put it on: its outline in black, then its fill in the given colour.
-}
view : Color -> Units.UiScale -> Coord Units.DevicePixels -> Cursor -> List (Sprite.Triangle Units.DevicePixels)
view fill scale position cursor =
    let
        { width, height, hotSpot, outline } =
            image scale cursor

        ( x0, y0 ) =
            Coord.toTuple position

        at =
            Coord.xy (x0 - Tuple.first hotSpot) (y0 - Tuple.second hotSpot)

        layer color spot =
            Sprite.atlasRectangle color at (Coord.xy width height) spot
    in
    if cursor == Hidden then
        []

    else
        (case outline of
            Just spot ->
                layer Color.black spot

            Nothing ->
                []
        )
            ++ layer fill (image scale cursor).fill


{-| A shape's picture for the UI scale: an empty one for `Hidden`.
-}
image : Units.UiScale -> Cursor -> Image
image scale cursor =
    case sprite cursor of
        Just name ->
            Sprites.get (Units.scaleInt scale) name

        Nothing ->
            { width = 0, height = 0, hotSpot = ( 0, 0 ), fill = ( 0, 0 ), outline = Nothing }


sprite : Cursor -> Maybe Sprites.Name
sprite cursor =
    case cursor of
        Arrow ->
            Just Sprites.CursorArrow

        Pointer ->
            Just Sprites.CursorPointer

        Text ->
            Just Sprites.CursorText

        Crosshair ->
            Just Sprites.CursorCrosshair

        Move ->
            Just Sprites.CursorMove

        NotAllowed ->
            Just Sprites.CursorNotAllowed

        Wait ->
            Just Sprites.CursorWait

        ResizeNorthSouth ->
            Just Sprites.CursorResizeNorthSouth

        ResizeEastWest ->
            Just Sprites.CursorResizeEastWest

        ResizeNorthwestSoutheast ->
            Just Sprites.CursorResizeNorthwestSoutheast

        ResizeNortheastSouthwest ->
            Just Sprites.CursorResizeNortheastSouthwest

        Hidden ->
            Nothing
