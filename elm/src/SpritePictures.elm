module SpritePictures exposing (Picture, all, get)

{-| The pixels of each sprite (Sprites.elm, elm/assets/Sprites), for the paint program to
open them, read from their files when it does.
-}

import Array
import LargeData
import Sprites exposing (Name(..))
import WebP


{-| A sprite's size and pixels: 8 hex digits for each, 0xRRGGBBAA, row by row.
-}
type alias Picture =
    { width : Int, height : Int, rgba : String }


{-| Every sprite, with a name to show.
-}
all : List ( Name, String )
all =
    List.map (\( name, _ ) -> ( name, label name )) Sprites.all


label : Name -> String
label name =
    case name of
        CursorArrow ->
            "Cursor arrow"

        CursorCrosshair ->
            "Cursor crosshair"

        CursorMove ->
            "Cursor move"

        CursorNotAllowed ->
            "Cursor not allowed"

        CursorPointer ->
            "Cursor pointer"

        CursorResizeEastWest ->
            "Cursor resize east west"

        CursorResizeNorthSouth ->
            "Cursor resize north south"

        CursorResizeNortheastSouthwest ->
            "Cursor resize northeast southwest"

        CursorResizeNorthwestSoutheast ->
            "Cursor resize northwest southeast"

        CursorText ->
            "Cursor text"

        CursorWait ->
            "Cursor wait"

        DotGrid ->
            "Dot grid"

        Solid ->
            "Solid"


{-| A sprite at one UI scale: the 2x picture from scale 2 up.
-}
get : Int -> Name -> Picture
get scale name =
    case WebP.decode (LargeData.get (Sprites.file scale name)) of
        Just image ->
            { width = image.width
            , height = image.height
            , rgba =
                Array.toList image.argb
                    |> List.map
                        (\p ->
                            -- 0xAARRGGBB to 0xRRGGBBAA
                            hex8 (modBy 16777216 p * 256 + p // 16777216)
                        )
                    |> String.concat
            }

        Nothing ->
            { width = 0, height = 0, rgba = "" }


hex8 : Int -> String
hex8 n =
    List.range 0 7
        |> List.map (\i -> hexDigit (modBy 16 (n // (16 ^ (7 - i)))))
        |> String.fromList


hexDigit : Int -> Char
hexDigit d =
    if d < 10 then
        Char.fromCode (48 + d)

    else
        Char.fromCode (87 + d)
