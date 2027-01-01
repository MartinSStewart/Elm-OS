module EmojiTest exposing (suite)

import Array exposing (Array)
import Bytes exposing (Bytes)
import Color
import Coord
import Emoji
import Expect
import Image
import ImageCache
import Keyboard
import Quantity exposing (Quantity(..))
import Sprite
import Test exposing (Test)
import TextInput
import Units


{-| 👩‍💻 with a skin tone, as String.length counts: 2 + 2 + 1 + 2.
-}
technician : String
technician =
    "👩🏽\u{200D}💻"


pieces : String -> List String
pieces string =
    Emoji.pieces (\char -> Char.toCode char < 0x0100) string
        |> List.map
            (\piece ->
                case piece of
                    Emoji.Plain text ->
                        text

                    Emoji.Emoji _ text ->
                        "[" ++ text ++ "]"
            )


caretsOf : Sprite.Font -> String -> List Int
caretsOf font string =
    Sprite.caretPositions Sprite.Small font string |> List.map Quantity.unwrap


{-| How many image writes the first frame showing the text needs, and the second.
-}
writes : Sprite.Font -> String -> ( Int, Int )
writes font string =
    let
        triangles =
            Sprite.text
                (Quantity 2)
                Color.white
                Sprite.Small
                font
                { topLeft = Coord.xy 0 0, bottomRight = Coord.xy 1000 100 }
                string
                (Coord.xy 0 0)

        ( cache, _, first ) =
            ImageCache.place ImageCache.empty [ triangles ]

        ( _, _, second ) =
            ImageCache.place cache [ triangles ]
    in
    ( List.length first, List.length second )


suite : Test
suite =
    Test.describe "Emoji"
        [ Test.describe "finding them"
            [ Test.test "text without any stays whole"
                (\_ -> pieces "It’s 5 © – ok…" |> Expect.equal [ "It’s 5 © – ok…" ])
            , Test.test "between words"
                (\_ -> pieces "a😀b ❤️" |> Expect.equal [ "a", "[😀]", "b ", "[❤️]" ])
            , Test.test "the longest one: joined, toned, flags and keycaps"
                (\_ ->
                    pieces (technician ++ "👍🏿🇸🇪🇳🇱3️⃣3")
                        |> Expect.equal [ "[" ++ technician ++ "]", "[👍🏿]", "[🇸🇪]", "[🇳🇱]", "[3️⃣]", "3" ]
                )
            , Test.test "a character the font has is an emoji only if the text asks for that"
                (\_ -> pieces "©©️" |> Expect.equal [ "©", "[©️]" ])
            , Test.test "one without its U+FE0F is still one"
                (\_ -> pieces "❤" |> Expect.equal [ "[❤]" ])
            , Test.test "joined to something there is no picture of the two of"
                (\_ -> pieces "😀\u{200D}🐶" |> Expect.equal [ "[😀\u{200D}]", "[🐶]" ])
            ]
        , Test.describe "carets"
            [ Test.test "over a whole emoji, back and on"
                (\_ ->
                    ( Emoji.stepBack ("a" ++ technician ++ "b") 8, Emoji.stepForward ("a" ++ technician ++ "b") 1 )
                        |> Expect.equal ( 1, 8 )
                )
            , Test.test "over characters, and not past the ends"
                (\_ ->
                    [ Emoji.stepBack "ab" 2, Emoji.stepBack "ab" 0, Emoji.stepForward "ab" 0, Emoji.stepForward "ab" 2 ]
                        |> Expect.equal [ 1, 0, 1, 2 ]
                )
            , Test.test "far into a long text"
                (\_ ->
                    let
                        long =
                            String.repeat 100 "😀x"
                    in
                    ( Emoji.stepBack long 299, Emoji.stepForward long 150 ) |> Expect.equal ( 297, 152 )
                )
            , Test.test "snap moves out of an emoji"
                (\_ ->
                    List.map (Emoji.snap ("a" ++ technician ++ "b")) [ 0, 1, 2, 5, 7, 8, 9 ]
                        |> Expect.equal [ 0, 1, 1, 1, 1, 8, 9 ]
                )
            , Test.test "Noto Sans: 1.4 times the text's size wide, all of an emoji's positions at its start"
                (\_ -> caretsOf (Sprite.Sans Sprite.Regular) "😀😀" |> Expect.equal [ 0, 0, 22, 22, 45 ])
            , Test.test "pixel font: as wide as the characters it is"
                (\_ -> caretsOf Sprite.Mono "a😀b" |> Expect.equal [ 0, 10, 10, 30, 40 ])
            , Test.test "Backspace takes a whole emoji"
                (\_ ->
                    TextInput.withText ("a" ++ technician)
                        |> TextInput.keyMsg False False Keyboard.Backspace
                        |> Tuple.first
                        |> .current
                        |> .text
                        |> Expect.equal "a"
                )
            ]
        , Test.describe "wrapping"
            [ Test.test "the pixel font's lines aren't broken inside an emoji"
                (\_ ->
                    Sprite.wrapSegments Sprite.Small
                        (Units.ui 40)
                        [ { text = "abc😀def"
                          , color = Color.white
                          , font = Sprite.Mono
                          , decorations = []
                          , link = Nothing
                          }
                        ]
                        |> List.map .text
                        |> String.concat
                        |> Expect.equal "abc\n└😀d\n└ef"
                )
            , Test.test "nor Noto Sans's rows"
                (\_ ->
                    Sprite.wrapWords
                        Sprite.Small
                        50
                        [ { text = technician ++ technician ++ technician
                          , shown = Nothing
                          , font = Sprite.Sans Sprite.Regular
                          }
                        ]
                        |> Expect.equal [ ( 0, 14 ), ( 14, 21 ) ]
                )
            , Test.test "an ellipsis leaves out whole emoji"
                (\_ ->
                    Sprite.ellipsis
                        Sprite.Small
                        (Sprite.Sans Sprite.Regular)
                        (Units.ui 50)
                        (technician ++ technician ++ technician)
                        |> Expect.equal (technician ++ "…")
                )
            ]
        , Test.describe "pictures"
            [ Test.test "the first and last of each page read"
                (\_ ->
                    3844
                        :: List.concatMap (\page -> [ page * 256, page * 256 + 255 ]) (List.range 0 14)
                        |> List.filter
                            (\emoji ->
                                Emoji.chunks emoji 22
                                    |> List.map (\( _, pixels ) -> pixels)
                                    |> List.all (\pixels -> pixels == blankChunk)
                            )
                        |> Expect.equal []
                )
            , Test.test "at every size, the yellow of a face where it is, and clear corners"
                (\_ ->
                    List.map
                        (\size ->
                            case numberOf "😀" |> Maybe.map (\emoji -> Emoji.chunks emoji size) of
                                Just (( _, pixels ) :: _) ->
                                    let
                                        all : Array Int
                                        all =
                                            Image.chunkPixels { hash = ( 0, 0 ), pixels = pixels }
                                    in
                                    -- Across from its left edge, on the last row of the first chunk or its middle.
                                    ( Array.get 0 all, Array.get (32 * min 31 (size // 2) + size // 16) all )

                                _ ->
                                    ( Nothing, Nothing )
                        )
                        [ 22, 32, 44, 64 ]
                        |> Expect.equal (List.repeat 4 ( Just 0, Just 0xFFCC4DFF ))
                )
            , Test.test "all of an emoji's chunks are written once, for as long as it shows"
                (\_ -> writes (Sprite.Sans Sprite.Regular) "😀😀" |> Expect.equal ( 4, 0 ))
            ]
        ]


blankChunk : Bytes
blankChunk =
    (Image.chunkFromPixels (Array.repeat 1024 0)).pixels


numberOf : String -> Maybe Int
numberOf text =
    case Emoji.pieces (\_ -> False) text of
        [ Emoji.Emoji number _ ] ->
            Just number

        _ ->
            Nothing
