module AppListTest exposing (suite)

import AppList
import Expect
import Keyboard
import Test exposing (Test)


found : String -> List String
found text =
    List.map (\name -> ( (), name )) [ "Debug", "News", "Hacker News", "Email", "Web viewer", "Screenshot viewer" ]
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
            (\_ -> found "View" |> Expect.equal [ "Web viewer", "Screenshot viewer" ])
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
        ]
