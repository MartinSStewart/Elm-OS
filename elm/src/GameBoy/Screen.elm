module GameBoy.Screen exposing (height, toImage, width)

{-| The Game Boy's screen as an Image (Image.elm) for the window to draw.
-}

import Array exposing (Array)
import Bitwise
import Color
import Elmboy
import Image exposing (Image)


width : Int
width =
    160


height : Int
height =
    144


{-| Elmboy gives the screen as Ints of 16 pixels, two bits each, the first pixel in the
highest bits. The chunks of the last row reach under the screen: those pixels are transparent. The look is Color.gameBoyShade's.
-}
toImage : { a | brightness : Float, contrast : Float } -> Elmboy.GameBoyScreen -> Image
toImage look screen =
    let
        -- Lightest first, as an Image has them.
        shades : Array Int
        shades =
            Array.fromList (List.map (\shade -> Color.toInt (Color.gameBoyShade look shade)) [ 0, 1, 2, 3 ])

        batches : Array Int
        batches =
            Array.fromList (Elmboy.serializePixelBatches screen)

        pixelAt : Int -> Int -> Int
        pixelAt x y =
            case Array.get (y * (width // 16) + x // 16) batches of
                Just batch ->
                    Array.get
                        (Bitwise.and 3 (Bitwise.shiftRightZfBy (30 - 2 * modBy 16 x) batch))
                        shades
                        |> Maybe.withDefault 0

                Nothing ->
                    0

        across : Int
        across =
            width // Image.chunkSize

        down : Int
        down =
            (height + Image.chunkSize - 1) // Image.chunkSize
    in
    { across = across
    , chunks =
        Array.initialize (across * down)
            (\index ->
                Image.chunkFromPixels
                    (Array.initialize
                        (Image.chunkSize * Image.chunkSize)
                        (\i ->
                            pixelAt
                                (modBy across index * Image.chunkSize + modBy Image.chunkSize i)
                                (index // across * Image.chunkSize + i // Image.chunkSize)
                        )
                    )
            )
    }
