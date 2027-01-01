module Doom.Screen exposing (Colors, colors, height, toImage, width)

{-| Doom's screen as an Image (Image.elm) for the window to draw. A pixel of it is a number, which the WAD's
palettes give a colour. It is `width` wide in the window, and wider over the whole display (Doom.fullScreenView).
-}

import Array exposing (Array)
import Bitwise
import Bytes exposing (Bytes)
import Bytes.Decode
import ElmDoom.Video
import ElmDoom.Wad
import Image exposing (Image)


width : Int
width =
    ElmDoom.Video.width


height : Int
height =
    ElmDoom.Video.height


{-| Of each number, 0xRRGGBBAA. `palette` and `gamma` are what they were made for.
-}
type alias Colors =
    { palette : Int, gamma : Int, table : Array Int }


{-| The WAD has 14 palettes: the usual one, and those that are redder when the player is hurt, and so on. `gamma`
is how much brighter to make it, from 0 to 4 (F11 in the game).
-}
colors : ElmDoom.Wad.Wad -> { a | palette : Int, gamma : Int } -> Colors
colors wad { palette, gamma } =
    let
        -- The numbers of v_video.c's gammatable.
        brighten : Int -> Int
        brighten level =
            round (255 * ((toFloat level + 1) / 256) ^ (1 - toFloat (clamp 0 4 gamma) / 8))

        color : Bytes.Decode.Decoder Int
        color =
            Bytes.Decode.map3
                (\red green blue -> ((brighten red * 256 + brighten green) * 256 + brighten blue) * 256 + 255)
                Bytes.Decode.unsignedInt8
                Bytes.Decode.unsignedInt8
                Bytes.Decode.unsignedInt8

        all : Bytes.Decode.Decoder (List Int)
        all =
            Bytes.Decode.loop ( 256, [] )
                (\( left, done ) ->
                    if left <= 0 then
                        Bytes.Decode.succeed (Bytes.Decode.Done (List.reverse done))

                    else
                        Bytes.Decode.map (\next -> Bytes.Decode.Loop ( left - 1, next :: done )) color
                )

        lump : Maybe Bytes
        lump =
            ElmDoom.Wad.lump "PLAYPAL" wad
    in
    { palette = palette
    , gamma = gamma
    , table =
        Maybe.andThen
            (Bytes.Decode.decode
                (Bytes.Decode.map2 (\_ found -> found) (Bytes.Decode.bytes (modBy 14 palette * 768)) all)
            )
            lump
            |> Maybe.withDefault []
            |> Array.fromList
    }


{-| The chunks of the last row reach under the screen, and those of the last column of a wide screen may reach right
of it: those pixels are transparent.
-}
toImage : { a | table : Array Int } -> ElmDoom.Video.Framebuffer -> Image
toImage { table } screen =
    let
        columns : Array (Array Int)
        columns =
            ElmDoom.Video.columns screen

        across : Int
        across =
            (Array.length columns + Image.chunkSize - 1) // Image.chunkSize

        down : Int
        down =
            (height + Image.chunkSize - 1) // Image.chunkSize
    in
    { across = across
    , chunks =
        Array.initialize (across * down)
            (\index ->
                let
                    left : Int
                    left =
                        modBy across index * Image.chunkSize

                    top : Int
                    top =
                        index // across * Image.chunkSize

                    -- The chunk's columns, as `Array.get` of the screen's for every pixel is slower.
                    chunkColumns : Array (Array Int)
                    chunkColumns =
                        Array.slice left (left + Image.chunkSize) columns
                in
                Image.chunkFromPixels
                    (Array.initialize
                        (Image.chunkSize * Image.chunkSize)
                        (\i ->
                            Array.get (Bitwise.and (Image.chunkSize - 1) i) chunkColumns
                                |> Maybe.andThen (Array.get (top + i // Image.chunkSize))
                                |> Maybe.andThen (\number -> Array.get number table)
                                |> Maybe.withDefault 0
                        )
                    )
            )
    }
