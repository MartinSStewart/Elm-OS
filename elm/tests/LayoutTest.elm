module LayoutTest exposing (suite)

import Code
import Coord
import Expect
import Fuzz
import Layout
import Nonempty exposing (Nonempty(..))
import Test exposing (Test)


{-| An app that hasn't had a slot yet.
-}
new : String -> Layout.Size -> List Layout.Size -> Layout.Window String
new app size sizes =
    { app = app, sizes = Nonempty size sizes, slot = Nothing }


{-| Opens the apps one after the other, as Main does: each finds the ones before it in the
slots they had, and those without one are closed.
-}
open : List (Layout.Window String) -> List ( String, Layout.Slot )
open windows =
    openIn windows
        |> List.map (\window -> ( window.app, window.slot ))
        |> List.filterMap (\( app, slot ) -> Maybe.map (Tuple.pair app) slot)


openIn : List (Layout.Window String) -> List (Layout.Window String)
openIn windows =
    List.foldl (\window before -> settle (before ++ [ window ])) [] windows


close : String -> List (Layout.Window String) -> List ( String, Layout.Slot )
close app windows =
    List.filter (\window -> window.app /= app) windows |> Layout.arrange


settle : List (Layout.Window String) -> List (Layout.Window String)
settle windows =
    Layout.arrange windows
        |> List.filterMap
            (\( app, slot ) ->
                List.filter (\window -> window.app == app) windows
                    |> List.head
                    |> Maybe.map (\window -> { window | slot = Just slot })
            )


hackerNews : Layout.Window String
hackerNews =
    new "hn" Layout.HalfScreen [ Layout.QuarterScreen ]


paint : Layout.Window String
paint =
    new "paint" Layout.HalfScreen [ Layout.FullScreen ]


reddit : Layout.Window String
reddit =
    new "reddit" Layout.QuarterScreen [ Layout.HalfScreen ]


calculator : Layout.Window String
calculator =
    new "calc" Layout.EighthScreen []


weather : Layout.Window String
weather =
    new "weather" Layout.EighthScreen []


suite : Test
suite =
    Test.describe "Layout"
        [ Test.test "nothing open" (\_ -> open [] |> Expect.equal [])
        , Test.test "a Code window saved in a quarter moves to a size it has"
            (\_ ->
                Layout.arrange
                    [ { app = "code", sizes = Code.windowSizes, slot = Just (Layout.Quarter Layout.Left Layout.Top) } ]
                    |> Expect.equal [ ( "code", Layout.Full ) ]
            )
        , Test.test "an app alone is as big as it can be, whatever the order of its sizes"
            (\_ -> open [ paint ] |> Expect.equal [ ( "paint", Layout.Full ) ])
        , Test.test "two halves go side by side"
            (\_ ->
                open [ hackerNews, reddit ]
                    |> Expect.equal [ ( "hn", Layout.Half Layout.Left ), ( "reddit", Layout.Half Layout.Right ) ]
            )
        , Test.test "a full screen app makes room for a new one"
            (\_ ->
                open [ paint, calculator ]
                    |> Expect.equal
                        [ ( "paint", Layout.Half Layout.Left )
                        , ( "calc", Layout.Eighth Layout.Right Layout.Top Layout.Left )
                        ]
            )
        , Test.test "small apps share a quarter, so the others stay free"
            (\_ ->
                open [ hackerNews, calculator, weather, reddit ]
                    |> Expect.equal
                        [ ( "hn", Layout.Half Layout.Left )
                        , ( "calc", Layout.Eighth Layout.Right Layout.Top Layout.Left )
                        , ( "weather", Layout.Eighth Layout.Right Layout.Top Layout.Right )
                        , ( "reddit", Layout.Quarter Layout.Right Layout.Bottom )
                        ]
            )
        , Test.test "with no slot free, the oldest of the biggest windows shrinks where it is and nothing else moves"
            (\_ ->
                open [ hackerNews, reddit, calculator ]
                    |> Expect.equal
                        [ ( "hn", Layout.Quarter Layout.Left Layout.Top )
                        , ( "reddit", Layout.Half Layout.Right )
                        , ( "calc", Layout.Eighth Layout.Left Layout.Bottom Layout.Left )
                        ]
            )
        , Test.test "windows move only when there is room but not in one piece"
            (\_ ->
                Layout.arrange
                    [ { hackerNews | slot = Just (Layout.Quarter Layout.Left Layout.Top) }
                    , { reddit | slot = Just (Layout.Quarter Layout.Right Layout.Bottom) }
                    , new "code" Layout.HalfScreen []
                    ]
                    |> Expect.equal
                        [ ( "hn", Layout.Quarter Layout.Right Layout.Top )
                        , ( "reddit", Layout.Quarter Layout.Right Layout.Bottom )
                        , ( "code", Layout.Half Layout.Left )
                        ]
            )
        , Test.test "the oldest closes when they don't all fit at their smallest"
            (\_ ->
                open [ new "a" Layout.HalfScreen [], new "b" Layout.HalfScreen [], new "c" Layout.HalfScreen [] ]
                    |> Expect.equal [ ( "b", Layout.Half Layout.Right ), ( "c", Layout.Half Layout.Left ) ]
            )
        , Test.test "an old small app stays when closing a newer, bigger one is what makes room"
            (\_ ->
                open
                    [ calculator
                    , new "a" Layout.HalfScreen []
                    , new "b" Layout.QuarterScreen []
                    , new "c" Layout.HalfScreen []
                    ]
                    |> List.map Tuple.first
                    |> Expect.equal [ "calc", "b", "c" ]
            )
        , Test.test "when a window closes, the shrunk one beside it grows back and the others stay"
            (\_ ->
                openIn [ hackerNews, reddit, calculator ]
                    |> close "calc"
                    |> Expect.equal [ ( "hn", Layout.Half Layout.Left ), ( "reddit", Layout.Half Layout.Right ) ]
            )
        , Test.test "closing the left window leaves the right one where it is"
            (\_ ->
                openIn [ hackerNews, reddit ] |> close "hn" |> Expect.equal [ ( "reddit", Layout.Half Layout.Right ) ]
            )
        , Test.test "of two windows with the same slot, the newest keeps it"
            (\_ ->
                Layout.arrange
                    [ { hackerNews | slot = Just (Layout.Half Layout.Left) }
                    , { reddit | slot = Just (Layout.Half Layout.Left) }
                    ]
                    |> Expect.equal [ ( "hn", Layout.Half Layout.Right ), ( "reddit", Layout.Half Layout.Left ) ]
            )
        , Test.fuzz (Fuzz.listOfLengthBetween 1 12 fuzzSizes)
            "however apps open: the newest shows, each at a size it has, none overlap, and all stay put afterwards"
            (\allSizes ->
                let
                    windows : List (Layout.Window String)
                    windows =
                        List.indexedMap (\i sizes -> { app = String.fromInt i, sizes = sizes, slot = Nothing }) allSizes

                    opened : List (Layout.Window String)
                    opened =
                        openIn windows

                    slots : List Layout.Slot
                    slots =
                        List.filterMap .slot opened

                    smallest : Nonempty Layout.Size -> Int
                    smallest sizes =
                        Nonempty.toList sizes |> List.map cellCount |> List.minimum |> Maybe.withDefault 8
                in
                Expect.all
                    [ \_ ->
                        List.map .app opened
                            |> List.member (String.fromInt (List.length allSizes - 1))
                            |> Expect.equal True
                    , \_ ->
                        List.filter
                            (\window ->
                                Maybe.map (\slot -> Nonempty.member (sizeOf slot) window.sizes) window.slot /= Just True
                            )
                            opened
                            |> Expect.equal []
                    , \_ -> pairs slots |> List.filter (\( a, b ) -> overlap a b) |> Expect.equal []
                    , \_ -> settle opened |> Expect.equal opened
                    , \_ ->
                        -- None closes if they all fit.
                        if List.sum (List.map smallest allSizes) <= 8 then
                            List.length opened |> Expect.equal (List.length allSizes)

                        else
                            Expect.pass
                    ]
                    ()
            )
        , Test.test "an odd screen: windows of a size are as big as each other, and reach its edges"
            (\_ ->
                List.map
                    (corners 1367 769)
                    [ Layout.Full
                    , Layout.Half Layout.Left
                    , Layout.Half Layout.Right
                    , Layout.Quarter Layout.Right Layout.Bottom
                    , Layout.Eighth Layout.Right Layout.Bottom Layout.Right
                    ]
                    |> Expect.equal
                        [ ( ( 0, 0 ), ( 1367, 769 ) )
                        , ( ( 0, 0 ), ( 679, 769 ) )
                        , ( ( 688, 0 ), ( 1367, 769 ) )
                        , ( ( 688, 389 ), ( 1367, 769 ) )
                        , ( ( 1032, 389 ), ( 1367, 769 ) )
                        ]
            )
        ]


corners : Int -> Int -> Layout.Slot -> ( ( Int, Int ), ( Int, Int ) )
corners w h slot =
    let
        { topLeft, bottomRight } =
            Layout.bounds 8 (Coord.xy w h) slot
    in
    ( Coord.toTuple topLeft, Coord.toTuple bottomRight )


{-| Any of the 15 sets of one or more sizes.
-}
fuzzSizes : Fuzz.Fuzzer (Nonempty Layout.Size)
fuzzSizes =
    Fuzz.map2 Nonempty fuzzSize (Fuzz.listOfLengthBetween 0 3 fuzzSize)


fuzzSize : Fuzz.Fuzzer Layout.Size
fuzzSize =
    Fuzz.oneOfValues [ Layout.FullScreen, Layout.HalfScreen, Layout.QuarterScreen, Layout.EighthScreen ]


sizeOf : Layout.Slot -> Layout.Size
sizeOf slot =
    case slot of
        Layout.Full ->
            Layout.FullScreen

        Layout.Half _ ->
            Layout.HalfScreen

        Layout.Quarter _ _ ->
            Layout.QuarterScreen

        Layout.Eighth _ _ _ ->
            Layout.EighthScreen


cellCount : Layout.Size -> Int
cellCount size =
    case size of
        Layout.FullScreen ->
            8

        Layout.HalfScreen ->
            4

        Layout.QuarterScreen ->
            2

        Layout.EighthScreen ->
            1


pairs : List a -> List ( a, a )
pairs list =
    case list of
        first :: rest ->
            List.map (Tuple.pair first) rest ++ pairs rest

        [] ->
            []


overlap : Layout.Slot -> Layout.Slot -> Bool
overlap a b =
    let
        ( ( aLeft, aTop ), ( aRight, aBottom ) ) =
            corners 1920 1080 a

        ( ( bLeft, bTop ), ( bRight, bBottom ) ) =
            corners 1920 1080 b
    in
    aLeft < bRight && bLeft < aRight && aTop < bBottom && bTop < aBottom
