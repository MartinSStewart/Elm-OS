module AppListTest exposing (suite)

import AppList
import Expect
import Keyboard
import Test exposing (Test)


found : String -> List String
found text =
    List.map (\name -> ( (), name )) [ "Debug", "News", "Hacker News", "Email", "Web viewer", "Media viewer" ]
        |> AppList.matching text
        |> List.map Tuple.second


suite : Test
suite =
    Test.describe "The app list"
        [ Test.test "nothing typed finds every app"
            (\_ -> found "" |> List.length |> Expect.equal 6)
        , Test.test "names with a word starting with the text come first"
            (\_ -> found "e" |> List.head |> Expect.equal (Just "Email"))
        , Test.test "case and spaces don't matter"
            (\_ -> found "hackern" |> Expect.equal [ "Hacker News" ])
        , Test.test "a later word is found"
            (\_ -> found "View" |> Expect.equal [ "Web viewer", "Media viewer" ])
        , Test.test "Escape clears the text, then closes the list"
            (\_ ->
                [ AppList.key Keyboard.Escape "ne", AppList.key Keyboard.Escape "" ]
                    |> Expect.equal [ AppList.Typed "", AppList.Close ]
            )
        , Test.test "Enter opens nothing until something is typed"
            (\_ ->
                [ AppList.key Keyboard.Enter "", AppList.key Keyboard.Enter "ne" ]
                    |> Expect.equal [ AppList.Ignored, AppList.OpenFirst ]
            )
        , Test.test "the chosen key opens the list, and the left Windows key still does"
            (\_ ->
                [ 125, 127, 30 ]
                    |> List.map (\code -> AppList.opens code { code = 127, chooser = AppList.NotChoosing })
                    |> Expect.equal [ True, True, False ]
            )
        , Test.test "keys used for typing or something else can't be chosen"
            (\_ ->
                -- a, Spacebar, volume up, Escape, Fn, Menu
                [ 30, 57, 115, 1, 464, 127 ]
                    |> List.map AppList.choose
                    |> Expect.equal
                        [ AppList.NotUsable "is used for typing"
                        , AppList.NotUsable "is used for typing"
                        , AppList.NotUsable "already does something else"
                        , AppList.Cancelled
                        , AppList.Chosen 464
                        , AppList.Chosen 127
                        ]
            )
        ]
