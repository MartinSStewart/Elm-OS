module AuditLogTest exposing (suite)

{-| The log of what was done (AuditLog.elm), alone and as the program fills it.
-}

import AuditLog exposing (AuditLog)
import Bytes.Encode
import Coord
import Effect
import Expect
import HostMessage
import Main
import Test exposing (Test)
import Time


at : Int -> { time : Maybe Time.Posix, isNow : Bool }
at seconds =
    { time = Just (Time.millisToPosix (seconds * 1000)), isNow = False }


{-| All pages of a search, newest first.
-}
search : String -> AuditLog -> List AuditLog.Entry
search text log =
    let
        pages : Int -> Maybe AuditLog.EntryId -> List AuditLog.Entry
        pages left start =
            let
                page : AuditLog.Reader
                page =
                    List.foldl (\_ reader -> AuditLog.read log reader) (AuditLog.reader 0 text start) (List.range 1 50)
            in
            page.found
                ++ (if left > 0 && AuditLog.older page /= Nothing then
                        pages (left - 1) (AuditLog.older page)

                    else
                        []
                   )
    in
    pages 100 AuditLog.newest


said : List AuditLog.Entry -> List ( String, Int )
said =
    List.map (\entry -> ( entry.text, entry.count ))


host : String -> AuditLog.Line
host =
    AuditLog.line AuditLog.Host


user : String -> AuditLog.Line
user =
    AuditLog.line AuditLog.User


{-| One each hour, enough for a few parts. Made anew for each test: a snapshot in another test drops the
LargeData that it doesn't reach.
-}
long : () -> AuditLog
long () =
    List.foldl
        (\n -> AuditLog.record (at (n * 3600)) [ host ("line " ++ String.fromInt n ++ "." ++ String.repeat 100 "x") ])
        AuditLog.empty
        (List.range 0 2999)


run : List HostMessage.ToElm -> Main.Model
run messages =
    List.foldl
        (\message model -> Main.persistConfig.update (Main.persistConfig.fromHost (Ok message)) model |> Tuple.first)
        Main.persistConfig.init
        messages


displays : HostMessage.ToElm
displays =
    HostMessage.Displays
        [ { id = 33
          , name = "eDP-1"
          , position = Coord.xy 0 0
          , size = Coord.xy 1920 1080
          , sizeMm = ( 0, 0 )
          , refreshHz = 60
          , chosenScale = Nothing
          }
        ]


suite : Test
suite =
    Test.describe "AuditLog"
        [ Test.test "a line that comes again soon is counted, with others between"
            (\_ ->
                AuditLog.empty
                    |> AuditLog.record (at 0) [ host "a" ]
                    |> AuditLog.record (at 1) [ host "b" ]
                    |> AuditLog.record (at 2) [ { source = AuditLog.Host, text = "a", bytes = 5 } ]
                    |> AuditLog.record (at 3600) [ host "a" ]
                    |> search ""
                    |> List.map (\entry -> ( entry.text, entry.count, entry.bytes ))
                    |> Expect.equal [ ( "a", 1, 0 ), ( "b", 1, 0 ), ( "a", 2, 5 ) ]
            )
        , Test.test "what the user did stays in order"
            (\_ ->
                AuditLog.empty
                    |> AuditLog.record (at 0) [ user "Typed" ]
                    |> AuditLog.record (at 1) [ host "a" ]
                    |> AuditLog.record (at 1) [ user "Typed" ]
                    |> AuditLog.record (at 2) [ user "Click" ]
                    |> AuditLog.record (at 3) [ user "Typed" ]
                    |> search ""
                    |> said
                    |> Expect.equal [ ( "Typed", 1 ), ( "Click", 1 ), ( "a", 1 ), ( "Typed", 2 ) ]
            )
        , Test.test "all of a long log is found, once and in order"
            (\_ ->
                search "" (long ())
                    |> List.map (\entry -> String.split "." entry.text |> List.head)
                    |> Expect.equal
                        (List.range 0 2999 |> List.reverse |> List.map (\n -> Just ("line " ++ String.fromInt n)))
            )
        , Test.test "a search finds words in the old parts"
            (\_ ->
                search "LINE 1917." (long ()) |> List.length |> Expect.equal 1
            )
        , Test.test "a date gives what came until the end of that day"
            (\_ ->
                search "1970-01-02" (long ())
                    |> List.head
                    |> Maybe.map .from
                    |> Expect.equal (Just (Just (Time.millisToPosix (47 * 3600 * 1000))))
            )
        , Test.test "what comes before the program is told the time gets the time it is told"
            (\_ ->
                AuditLog.empty
                    |> AuditLog.record (at 10) [ host "before" ]
                    |> AuditLog.starts
                    |> AuditLog.record (at 10) [ host "started" ]
                    |> AuditLog.record { time = Just (Time.millisToPosix 90000), isNow = True } []
                    |> search ""
                    |> List.map (\entry -> ( entry.text, Maybe.map Time.posixToMillis entry.from ))
                    |> Expect.equal [ ( "started", Just 90000 ), ( "before", Just 10000 ) ]
            )
        , Test.test "a request's address is in it, and not its headers"
            (\_ ->
                Effect.Http
                    { id = "reddit_1"
                    , method = "POST"
                    , url = "https://reddit.com/api"
                    , headers = [ ( "Cookie", "secret" ) ]
                    , body = Bytes.Encode.encode (Bytes.Encode.string "hello")
                    , timeoutMs = Nothing
                    , maxBytes = Nothing
                    }
                    |> AuditLog.asked
                    |> Expect.equal
                        (Just { source = AuditLog.Asked, text = "POST https://reddit.com/api (reddit_1)", bytes = 5 })
            )
        , Test.test "the program says where was typed, not what, and nothing of frames and mouse moves"
            (\_ ->
                run
                    [ displays
                    , HostMessage.Frame 1000 (Time.millisToPosix 5000)
                    , HostMessage.Mouse 300 20
                    , HostMessage.Key 30 True False
                    , HostMessage.Key 30 False False
                    , HostMessage.Key 31 True False
                    , HostMessage.Key 28 True False
                    , HostMessage.Frame 1016 (Time.millisToPosix 5016)
                    ]
                    |> .auditLog
                    |> search ""
                    |> List.filter (\entry -> entry.source /= AuditLog.Asked)
                    |> List.map (\entry -> ( entry.text, entry.count, Maybe.map Time.posixToMillis entry.from ))
                    |> Expect.equal
                        [ ( "Pressed Enter", 1, Just 5000 )
                        , ( "Typed", 2, Just 5000 )
                        , ( "Elm OS started", 1, Just 5000 )
                        ]
            )
        ]
