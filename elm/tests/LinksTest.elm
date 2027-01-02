module LinksTest exposing (suite)

import Expect
import Links
import Test exposing (Test)


suite : Test
suite =
    Test.describe "Links.inText"
        [ Test.test "finds addresses, without the punctuation around them"
            (\_ ->
                Links.inText "See https://a.example/x?y=1, (http://b.example/c_(d)) or <https://e.example>."
                    |> Expect.equal
                        [ { text = "See ", link = Nothing }
                        , { text = "https://a.example/x?y=1", link = Just "https://a.example/x?y=1" }
                        , { text = ", (", link = Nothing }
                        , { text = "http://b.example/c_(d)", link = Just "http://b.example/c_(d)" }
                        , { text = ") or <", link = Nothing }
                        , { text = "https://e.example", link = Just "https://e.example" }
                        , { text = ">.", link = Nothing }
                        ]
            )
        , Test.test "text without any is one piece"
            (\_ ->
                Links.inText "nothing at http:// here"
                    |> Expect.equal [ { text = "nothing at http:// here", link = Nothing } ]
            )
        , Test.test "an address in another is part of it"
            (\_ ->
                Links.inText "https://a.example/https://b.example"
                    |> Expect.equal
                        [ { text = "https://a.example/https://b.example"
                          , link = Just "https://a.example/https://b.example"
                          }
                        ]
            )
        ]
