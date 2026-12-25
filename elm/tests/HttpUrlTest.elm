module HttpUrlTest exposing (suite)

import Calendar
import Calendar.Types
import Calendar.Url
import Expect
import HttpUrl
import Test exposing (Test)
import TestEvent
import UiId


suite : Test
suite =
    Test.describe "HttpUrl"
        [ Test.describe "an address on one of the app's servers"
            (List.map (allowed True)
                [ "https://example.com/a?b=https://other.example"
                , "http://example.com"
                , "wss://EXAMPLE.com:8080/a"
                , "https://example.com?a"
                , "https://i.redd.it/a.png"
                , "https://a.b.redd.it/a.png"
                ]
            )
        , Test.describe "an address that isn't"
            (List.map (allowed False)
                [ "https://evil.example/a"
                , "https://example.com.evil.example/"
                , "https://notexample.com/"
                , "https://redd.it/"
                , "https://notredd.it/"
                , "https://example.com@evil.example/"
                , "https://example.com:a@evil.example/"
                , "https://example.com:80:80/"
                , "https://evil.example\\@example.com/"
                , "https://evil.example\\.redd.it/"
                , "https://evil.example#.redd.it/"
                , "https://evil.example?.redd.it/"
                , "https://evil.example\t.redd.it/"
                , "https:///example.com/"
                , "https:example.com"
                , " https://example.com/"
                , "file://example.com/a"
                , "example.com/a"
                , ""
                ]
            )
        , Test.test "what is typed"
            (\_ ->
                List.map
                    (\text -> Maybe.map HttpUrl.typedToString (HttpUrl.typed text))
                    [ " example.com/a ", "http://a.example", "webcal://a.example/b.ics", "  " ]
                    |> Expect.equal [ Just "https://example.com/a", Just "http://a.example", Just "https://a.example/b.ics", Nothing ]
            )
        , Test.test "an online calendar is only asked for at the address typed for it"
            (\_ ->
                case
                    Calendar.onClick Nothing
                        (TestEvent.typed (UiId.Calendar Calendar.Types.LinkInput) "webcal://cal.example/secret.ics")
                        Calendar.Types.AddLinkButton
                        Calendar.init
                        |> Tuple.second
                of
                    Calendar.LinkAdded _ url ->
                        HttpUrl.toString (Calendar.Url.toHttpUrl url) |> Expect.equal "https://cal.example/secret.ics"

                    _ ->
                        Expect.fail "It isn't asked for"
            )
        ]


allowed : Bool -> String -> Test
allowed expected address =
    Test.test
        ("\"" ++ address ++ "\"")
        (\_ -> (HttpUrl.toString (HttpUrl.on [ "example.com", "*.redd.it" ] address) == address) |> Expect.equal expected)
