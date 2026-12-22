module SpritePictures exposing (Picture, all, get)

{-| The pixels of each sprite (Sprites.elm, elm/assets/Sprites), for the paint program to
open them, read from their files when it does.
-}

import Array
import LargeData
import Sprites
import WebP


{-| A sprite's size and pixels: 8 hex digits for each, 0xRRGGBBAA, row by row.
-}
type alias Picture =
    { width : Int, height : Int, rgba : String }


{-| Every sprite, with a name to show.
-}
all : List ( Sprites.Name, String )
all =
    List.map (\( name, _ ) -> ( name, label name )) Sprites.all


label : Sprites.Name -> String
label name =
    case name of
        Sprites.CursorArrow ->
            "Cursor arrow"

        Sprites.CursorCrosshair ->
            "Cursor crosshair"

        Sprites.CursorMove ->
            "Cursor move"

        Sprites.CursorNotAllowed ->
            "Cursor not allowed"

        Sprites.CursorPointer ->
            "Cursor pointer"

        Sprites.CursorResizeEastWest ->
            "Cursor resize east west"

        Sprites.CursorResizeNorthSouth ->
            "Cursor resize north south"

        Sprites.CursorResizeNortheastSouthwest ->
            "Cursor resize northeast southwest"

        Sprites.CursorResizeNorthwestSoutheast ->
            "Cursor resize northwest southeast"

        Sprites.CursorText ->
            "Cursor text"

        Sprites.CursorWait ->
            "Cursor wait"

        Sprites.DotGrid ->
            "Dot grid"

        Sprites.Solid ->
            "Solid"

        Sprites.ChessPawnFill ->
            "Chess pawn fill"

        Sprites.ChessPawnLine ->
            "Chess pawn line"

        Sprites.ChessKnightFill ->
            "Chess knight fill"

        Sprites.ChessKnightLine ->
            "Chess knight line"

        Sprites.ChessBishopFill ->
            "Chess bishop fill"

        Sprites.ChessBishopLine ->
            "Chess bishop line"

        Sprites.ChessRookFill ->
            "Chess rook fill"

        Sprites.ChessRookLine ->
            "Chess rook line"

        Sprites.ChessQueenFill ->
            "Chess queen fill"

        Sprites.ChessQueenLine ->
            "Chess queen line"

        Sprites.ChessKingFill ->
            "Chess king fill"

        Sprites.ChessKingLine ->
            "Chess king line"


{-| A sprite at one UI scale: the 2x picture from scale 2 up.
-}
get : Int -> Sprites.Name -> Picture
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
