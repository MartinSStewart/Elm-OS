module WrapTest exposing (suite)

import Bounds
import Color
import Coord
import Expect
import Fuzz exposing (Fuzzer)
import Quantity
import Sprite exposing (Font(..), FontSize(..), Segment, Style(..))
import Test exposing (Test)
import Units


{-| The text of each line, wrapped to `width` UI pixels in the pixel font (10 UI
pixels a character at Small), so widths are easy to count.
-}
wrapMono : Int -> List Segment -> List String
wrapMono width segments =
    Sprite.wrapLines Small (Units.ui width) segments
        |> List.map (\line -> List.map .text line |> String.concat)


mono : String -> Segment
mono text =
    { text = text, color = Color.black, font = Mono, decorations = [], link = Nothing }


suite : Test
suite =
    Test.describe "Sprite.wrapLines"
        [ Test.test "breaks the pixel font wherever a line is full, marking the lines it goes on to"
            (\() -> wrapMono 100 [ mono "aaaa bbbb cccc" ] |> Expect.equal [ "aaaa bbbb ", Sprite.wrapMarker ++ "cccc" ])
        , Test.test "keeps a line that fits exactly" (\() -> wrapMono 90 [ mono "aaaa bbbb" ] |> Expect.equal [ "aaaa bbbb" ])
        , Test.test "keeps '\\n' and empty lines" (\() -> wrapMono 100 [ mono "aa\n\nbb" ] |> Expect.equal [ "aa", "", "bb" ])
        , Test.test "the marker takes a character's room" (\() -> wrapMono 40 [ mono "abcdefghij" ] |> Expect.equal [ "abcd", Sprite.wrapMarker ++ "efg", Sprite.wrapMarker ++ "hij" ])
        , Test.test "the pixel font breaks inside a segment and between segments"
            (\() ->
                wrapMono 60 [ mono "aa b", { text = "bb", color = Color.white, font = Mono, decorations = [], link = Nothing }, mono "b" ]
                    |> Expect.equal [ "aa bbb", Sprite.wrapMarker ++ "b" ]
            )
        , Test.test "breaks Noto Sans between words, dropping the space at the break"
            (\() ->
                let
                    sans text =
                        { text = text, color = Color.black, font = Sans Regular, decorations = [], link = Nothing }

                    width =
                        Sprite.textSize Small (Sans Regular) "aaaa bbbb" |> Tuple.first |> Quantity.unwrap
                in
                Sprite.wrapLines Small (Units.ui width) [ sans "aaaa bbbb cccc" ]
                    |> List.map (\line -> List.map .text line |> String.concat)
                    |> Expect.equal [ "aaaa bbbb", "cccc" ]
            )
        , Test.test "joins segments of the same look, keeps others apart"
            (\() ->
                Sprite.wrapLines Small (Units.ui 1000) [ mono "a ", mono "b", { text = "c", color = Color.white, font = Mono, decorations = [], link = Nothing } ]
                    |> List.map (List.map .text)
                    |> Expect.equal [ [ "a b", "c" ] ]
            )
        , Test.test "wrapSegments joins the lines with '\\n'"
            (\() ->
                Sprite.wrapSegments Small (Units.ui 100) [ mono "aaaa bbbb cccc" ]
                    |> List.map .text
                    |> String.concat
                    |> Expect.equal ("aaaa bbbb \n" ++ Sprite.wrapMarker ++ "cccc")
            )
        , Test.test "no line is wider than the width, in Noto Sans" (\() -> fitsWidth)
        , Test.fuzz3
            (Fuzz.pair (Fuzz.intRange 1 300) (Fuzz.intRange 1 300))
            textFuzzer
            editFuzzer
            "wrapping a text again, after a change of width or an edit, gives what wrapping it afresh does"
            (\( width, newWidth ) segments edit ->
                Sprite.rewrap (Just (Sprite.rewrap Nothing Small (Units.ui width) segments)) Small (Units.ui newWidth) (edit segments)
                    |> Expect.equal (Sprite.rewrap Nothing Small (Units.ui newWidth) (edit segments))
            )
        , Test.fuzz3
            (Fuzz.intRange 1 300)
            (Fuzz.pair (Fuzz.intRange -40 300) (Fuzz.intRange 0 200))
            textFuzzer
            "kept wrapped text is as big, draws the same and has the same links as wrapSegments"
            (\width ( top, height ) segments ->
                let
                    kept : Sprite.Wrapped
                    kept =
                        Sprite.rewrap Nothing Small (Units.ui width) segments

                    ( joined, size ) =
                        Sprite.wrapWithSize Small (Units.ui width) segments

                    draw : List Segment -> List (Sprite.Triangle Units.DevicePixels)
                    draw text =
                        Sprite.customText (Units.scaleFor (Quantity.Quantity 2560)) Small (Bounds.fromTopLeftAndSize (Coord.xy 0 top) (Coord.xy (width + 10) height)) text (Coord.xy 3 5)

                    links : List Segment -> List (Maybe String)
                    links text =
                        List.range 0 30 |> List.map (\i -> Sprite.linkAt Small text (Coord.xy (modBy (width + 10) (i * 37)) (top + modBy (height + 10) (i * 23))))
                in
                ( Sprite.wrappedSize kept, draw (Sprite.wrappedText kept) == draw joined, links (Sprite.wrappedText kept) )
                    |> Expect.equal ( size, True, links joined )
            )
        , Test.fuzz3
            (Fuzz.intRange 1 400)
            (Fuzz.intRange 0 60)
            (Fuzz.list (Fuzz.oneOf [ Fuzz.constant " ", Fuzz.constant "\n", Fuzz.constant "a", Fuzz.constant "bc", Fuzz.constant "defghijklmnopqrstuvwxyz0123456789" ]))
            "one pixel-font segment wraps as the same text in two segments does"
            (\width cut parts ->
                let
                    text =
                        String.concat parts

                    -- Two segments that look different, so the general word wrap is used.
                    split =
                        [ mono (String.left cut text), { text = String.dropLeft cut text, color = Color.white, font = Mono, decorations = [], link = Nothing } ]

                    sizes segments =
                        Sprite.wrapWithSize Small (Units.ui width) segments |> Tuple.second
                in
                ( wrapMono width [ mono text ], sizes [ mono text ] )
                    |> Expect.equal ( wrapMono width split, sizes split )
            )
        , Test.test "wrapSegments keeps a text in one look as one segment between the markers"
            (\() ->
                Sprite.wrapSegments Small (Units.ui 100) [ mono "aaaa bbbb cccc dddd" ]
                    |> List.map .text
                    |> Expect.equal [ "aaaa bbbb \n", Sprite.wrapMarker, "cccc dddd" ]
            )
        , Test.fuzz2
            (Fuzz.intRange 1 400)
            (Fuzz.list (Fuzz.oneOf [ Fuzz.constant " ", Fuzz.constant "a", Fuzz.constant "defghijklmnopqrstuvwxyz0123456789" ]))
            "pixel-font lines are never wider than the width, and are the text again without their markers"
            (\width parts ->
                let
                    text =
                        String.concat parts

                    lines =
                        wrapMono width [ mono text ]

                    columns =
                        max 2 (width // 10)
                in
                ( List.all (\line -> String.length line <= columns) lines
                , List.map (\line -> String.replace Sprite.wrapMarker "" line) lines |> String.concat
                )
                    |> Expect.equal ( True, text )
            )
        ]


{-| Text in a few segments in both fonts and two colours, some of them links or
underlined, made of words, runs of spaces, '\\n's and words too long for a line.
-}
textFuzzer : Fuzzer (List Segment)
textFuzzer =
    let
        word : Fuzzer String
        word =
            Fuzz.oneOf (List.map Fuzz.constant [ " ", "  ", "\n", "a", "AV", "To", "Wavy.", "défghijklmnopqrstuvwxyz0123456789", "日本" ])

        segment : Int -> String -> Segment
        segment look text =
            { text = text
            , color =
                if look == 1 then
                    Color.white

                else
                    Color.black
            , font =
                if look == 2 then
                    Mono

                else
                    Sans Regular
            , decorations =
                if look == 3 then
                    [ Sprite.Underline ]

                else
                    []
            , link =
                if look == 3 then
                    Just "a link"

                else
                    Nothing
            }
    in
    Fuzz.listOfLengthBetween 1 4 (Fuzz.map2 segment (Fuzz.intRange 0 3) (Fuzz.map String.concat (Fuzz.listOfLengthBetween 0 20 word)))


{-| A change to a text: none, more text after it, words or a new paragraph put in the
middle of one segment, the end of one cut off, or its first segment dropped.
-}
editFuzzer : Fuzzer (List Segment -> List Segment)
editFuzzer =
    let
        changeOne : Int -> (String -> String) -> List Segment -> List Segment
        changeOne which change segments =
            List.indexedMap
                (\index segment ->
                    if index == modBy (max 1 (List.length segments)) which then
                        { segment | text = change segment.text }

                    else
                        segment
                )
                segments

        insert : String -> String -> String
        insert added text =
            String.left (String.length text // 2) text ++ added ++ String.dropLeft (String.length text // 2) text
    in
    Fuzz.oneOf
        [ Fuzz.constant identity
        , Fuzz.map (\more segments -> segments ++ more) textFuzzer
        , Fuzz.map2 (\which added -> changeOne which (insert added)) (Fuzz.intRange 0 3) (Fuzz.oneOf (List.map Fuzz.constant [ "x", " ", "\n", "new words\nand a paragraph" ]))
        , Fuzz.map (\which -> changeOne which (String.dropRight 3)) (Fuzz.intRange 0 3)
        , Fuzz.constant (List.drop 1)
        ]


fitsWidth : Expect.Expectation
fitsWidth =
    Sprite.wrapSegments Small (Units.ui 200) [ { text = String.repeat 20 "lorem ipsum dolor ", color = Color.black, font = Sans Regular, decorations = [], link = Nothing } ]
        |> List.map .text
        |> String.concat
        |> String.split "\n"
        |> List.map (\line -> Sprite.textSize Small (Sans Regular) line |> Tuple.first |> Quantity.unwrap)
        |> List.all (\w -> w <= 200)
        |> Expect.equal True
