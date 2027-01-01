module FontsTest exposing (suite)

import Assets.Fonts
import Atlas
import Bytes exposing (Bytes)
import Bytes.Decode
import Color
import Coord
import Effect exposing (Effect)
import Expect
import FlatArray
import Fonts
import ImageCache exposing (ImageCache)
import LargeData
import Quantity exposing (Quantity(..))
import Sprite
import Test exposing (Test)
import TrueType


toRows : { width : Int, height : Int, pixels : Bytes } -> List String
toRows drawn =
    Bytes.Decode.decode
        (Bytes.Decode.loop ( drawn.width * drawn.height, [] )
            (\( left, done ) ->
                if left <= 0 then
                    Bytes.Decode.succeed (Bytes.Decode.Done (List.reverse done))

                else
                    Bytes.Decode.map
                        (\pixel -> Bytes.Decode.Loop ( left - 1, shade (modBy 256 pixel) :: done ))
                        (Bytes.Decode.unsignedInt32 Bytes.BE)
            )
        )
        drawn.pixels
        |> Maybe.withDefault []
        |> String.concat
        |> (\all ->
                List.map
                    (\y -> String.slice (y * drawn.width) ((y + 1) * drawn.width) all)
                    (List.range 0 (drawn.height - 1))
           )


{-| A pixel as a character: empty, up to half covered, more, or all but whole.
-}
shade : Int -> String
shade pixel =
    if pixel < 32 then
        "."

    else if pixel < 128 then
        "-"

    else if pixel < 240 then
        "+"

    else
        "#"


drawnRows : Fonts.File -> Int -> Char -> List String
drawnRows file size char =
    toRows (Fonts.pixels (Fonts.glyph (Fonts.sized file size) (Char.toCode char)).key)


frame : Int -> Sprite.FontSize -> ImageCache -> String -> ( ImageCache, Int, List Effect )
frame scale size cache string =
    let
        ( after, placed, effects ) =
            ImageCache.place cache
                [ Sprite.text
                    (Quantity scale)
                    Color.white
                    size
                    (Sprite.Sans Sprite.Regular)
                    { topLeft = Coord.xy 0 0, bottomRight = Coord.xy 100000 100000 }
                    string
                    (Coord.xy 0 0)
                ]
    in
    ( after, List.length (List.concat placed), effects )


suite : Test
suite =
    Test.describe "Fonts"
        [ Test.test "every font file reads"
            (\_ ->
                [ Assets.Fonts.noto_sans_regular_ttf
                , Assets.Fonts.noto_sans_bold_ttf
                , Assets.Fonts.noto_sans_italic_ttf
                , Assets.Fonts.noto_sans_bold_italic_ttf
                , Assets.Fonts.noto_sans_chinese_ttf
                , Assets.Fonts.noto_sans_korean_ttf
                ]
                    |> List.filter (\file -> TrueType.fromFile file == Nothing)
                    |> List.length
                    |> Expect.equal 0
            )
        , Test.test "a file that isn't a font, or is cut short, doesn't"
            (\_ ->
                [ Assets.Fonts.pixel_font_webp
                , LargeData.set (LargeData.slice 0 200 Assets.Fonts.noto_sans_regular_ttf)
                , LargeData.set (LargeData.slice 0 0 Assets.Fonts.noto_sans_regular_ttf)
                ]
                    |> List.filterMap TrueType.fromFile
                    |> List.length
                    |> Expect.equal 0
            )
        , Test.test "which characters there are"
            (\_ ->
                String.toList "aéЖλ–€中體のカ한①→"
                    |> List.filter (\char -> not (Fonts.has char))
                    |> Expect.equal []
            )
        , Test.test "and which there aren't: Arabic"
            (\_ -> Fonts.has 'ع' |> Expect.equal False)
        , Test.test "widths"
            (\_ ->
                List.map
                    (\char -> (Fonts.glyph (Fonts.sized Fonts.Regular 16) (Char.toCode char)).advance)
                    [ ' ', '!', '0', '中', 'カ' ]
                    |> Expect.equal [ 260, 269, 572, 1000, 1000 ]
            )
        , Test.test "kerning (as HarfBuzz has it)"
            (\_ ->
                List.map
                    (\( a, b ) ->
                        FlatArray.get (Char.toCode a * 128 + Char.toCode b) (Fonts.asciiKerning Fonts.Regular)
                    )
                    [ ( 'A', 'V' ), ( 'T', 'o' ), ( 'a', 'b' ), ( 'H', 'H' ) ]
                    |> Expect.equal [ Just -40, Just -70, Just 0, Just 0 ]
            )
        , Test.test "small letters are sharp at the top and bottom, and a bar is one row"
            (\_ ->
                drawnRows Fonts.Regular 16 'e'
                    |> Expect.equal
                        [ "..........."
                        , "..........."
                        , "..........."
                        , "...-+#+-..."
                        , "..-#+--#+.."
                        , "..++...++.."
                        , "..#+----#-."
                        , "..#######-."
                        , "..#-......."
                        , "..++......."
                        , "..-#+---+.."
                        , "...-+##+-.."
                        , "..........."
                        , "..........."
                        , "..........."
                        ]
            )
        , Test.test "a glyph made of two others: each where it belongs"
            (\_ ->
                drawnRows Fonts.Regular 16 'Ú'
                    |> Expect.equal
                        [ "............"
                        , "............"
                        , "......++...."
                        , ".....-#-...."
                        , ".....+-....."
                        , "............"
                        , ".++.....-#-."
                        , ".++.....-#-."
                        , ".++.....-#-."
                        , ".++.....-#-."
                        , ".++.....-#-."
                        , ".++.....-#-."
                        , ".++.....-#-."
                        , ".++.....-#-."
                        , ".-#.....-#-."
                        , ".-#-....++.."
                        , "..+#+--+#-.."
                        , "...-+##+-..."
                        , "............"
                        , "............"
                        , "............"
                        ]
            )
        , Test.test "each glyph is drawn once, at up to four places in a pixel"
            (\_ ->
                let
                    ( cache, _, first ) =
                        frame 1 Sprite.Small ImageCache.empty "llllllll 中中中"

                    ( _, triangles, second ) =
                        frame 1 Sprite.Small cache "llllllll 中中中"
                in
                ( List.length first, List.length second, triangles ) |> Expect.equal ( 5, 0, 22 )
            )
        , Test.test "a frame after the atlas filled up still shows everything, and stays in its rows"
            (\_ ->
                let
                    page : Int -> String
                    page n =
                        List.range (0x4E00 + n * 1500) (0x4E00 + n * 1500 + 1499)
                            |> List.map Char.fromCode
                            |> String.fromList

                    ( _, counts, frames ) =
                        List.foldl
                            (\n ( cache, all, rows ) ->
                                let
                                    ( after, triangles, effects ) =
                                        frame 2 Sprite.Big cache (page n)
                                in
                                ( after, triangles :: all, List.filterMap topAndBottom effects :: rows )
                            )
                            ( ImageCache.empty, [], [] )
                            (List.range 0 2)

                    startsAtTop : List ( Int, Int ) -> Bool
                    startsAtTop rows =
                        List.any (\( top, _ ) -> top == Atlas.glyphsTop) rows

                    topAndBottom : Effect -> Maybe ( Int, Int )
                    topAndBottom effect =
                        case effect of
                            Effect.WriteTexture write ->
                                Just ( write.top, write.top + Bytes.width write.pixels // write.width // 4 )

                            _ ->
                                Nothing
                in
                ( counts
                , List.all
                    (\( top, bottom ) -> top >= Atlas.glyphsTop && bottom <= Atlas.glyphsBottom)
                    (List.concat frames)
                , List.length (List.filter startsAtTop frames) > 1
                )
                    |> Expect.equal ( List.repeat 3 3000, True, True )
            )
        ]
