module LichessTest exposing (suite)

{-| The Lichess app: the rules of chess it knows, reading Lichess's streamed responses and
JSON, and what it asks of the host as a game is found and played.
-}

import Bytes.Encode
import Coord
import Effect exposing (Effect)
import Expect
import Keyboard
import Lichess
import Lichess.Api
import Lichess.Board
import Lichess.Bot
import Lichess.Chess
import Lichess.Computer
import Lichess.Sounds
import Lichess.Stream
import Lichess.Types
import Test exposing (Test)
import TestEvent
import Workers


suite : Test
suite =
    Test.describe "Lichess"
        [ chess
        , stream
        , api
        , playing
        , bot
        , computer
        ]



-- CHESS


{-| Every move from a position, promotions counted once.
-}
allMoves : Lichess.Chess.Position -> List ( Int, Int )
allMoves position =
    List.concatMap
        (\from -> List.map (Tuple.pair from) (Lichess.Chess.legalFrom from position))
        (List.range 0 63)


{-| How many ways a game can go for `depth` moves.
-}
count : Int -> Lichess.Chess.Position -> Int
count depth position =
    if depth <= 0 then
        1

    else
        List.foldl
            (\( from, to ) total ->
                total
                    + count (depth - 1)
                        (Lichess.Chess.applyUci
                            (Lichess.Chess.toUci { from = from, to = to, promotion = Nothing })
                            position
                        )
            )
            0
            (allMoves position)


targets : String -> Lichess.Chess.Position -> List String
targets square position =
    case Lichess.Chess.squareFromName square of
        Just from ->
            List.sort (List.map Lichess.Chess.squareName (Lichess.Chess.legalFrom from position))

        Nothing ->
            []


fromFen : String -> Lichess.Chess.Position
fromFen fen =
    Lichess.Chess.fromFen fen |> Maybe.withDefault Lichess.Chess.start


{-| The position on a board whose sides wrap round.
-}
wrapping : String -> Lichess.Chess.Position
wrapping fen =
    let
        position =
            fromFen fen
    in
    { position | wraps = True }


after : String -> Lichess.Chess.Position
after moves =
    List.foldl Lichess.Chess.applyUci Lichess.Chess.start (String.words moves)


pieceOn : String -> Lichess.Chess.Position -> Maybe Lichess.Chess.Piece
pieceOn square position =
    Lichess.Chess.squareFromName square
        |> Maybe.andThen (\i -> Lichess.Chess.pieceAt i position)


white : Lichess.Chess.PieceKind -> Maybe Lichess.Chess.Piece
white kind =
    Just { side = Lichess.Chess.White, kind = kind }


chess : Test
chess =
    Test.describe "the rules"
        [ Test.test "the games of the first three moves"
            (\_ ->
                Expect.equal [ 20, 400, 8902 ] (List.map (\depth -> count depth Lichess.Chess.start) [ 1, 2, 3 ])
            )
        , Test.test "castling, checks and pins (a well known test position)"
            (\_ ->
                -- Its count is 48 then 2039 (chessprogramming.org's "Kiwipete"), with no
                -- promotions that early.
                Expect.equal [ 48, 2039 ]
                    (List.map
                        (\depth ->
                            count depth (fromFen "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1")
                        )
                        [ 1, 2 ]
                    )
            )
        , Test.test "both ways of writing a castling move the rook too"
            (\_ ->
                let
                    opening =
                        "e2e4 e7e5 g1f3 b8c6 f1c4 g8f6 "

                    check position =
                        ( pieceOn "g1" position, pieceOn "f1" position, pieceOn "h1" position )
                in
                Expect.equal
                    [ ( white Lichess.Chess.King, white Lichess.Chess.Rook, Nothing )
                    , ( white Lichess.Chess.King, white Lichess.Chess.Rook, Nothing )
                    ]
                    [ check (after (opening ++ "e1g1")), check (after (opening ++ "e1h1")) ]
            )
        , Test.test "en passant takes the pawn beside"
            (\_ ->
                let
                    before =
                        after "e2e4 a7a6 e4e5 d7d5"
                in
                Expect.equal ( [ "d6", "e6" ], Nothing )
                    ( targets "e5" before, pieceOn "d5" (Lichess.Chess.applyUci "e5d6" before) )
            )
        , Test.test "with sides that wrap, pieces go round, but not back to where they were"
            (\_ ->
                Expect.equal
                    [ [ "a3", "b3", "c3", "d3", "e3", "f3", "g3" ]
                    , [ "b1", "b5", "c2", "c4", "g2", "g4", "h1", "h5" ]
                    , [ "a5", "g5", "h5" ]
                    ]
                    [ -- A rook on an otherwise empty rank, with its file blocked.
                      targets "h3" (wrapping "4k3/8/8/8/7P/7R/7P/4K3 w - - 0 1")
                    , targets "a3" (wrapping "4k3/8/8/8/8/N7/8/4K3 w - - 0 1")
                    , targets "h4" (wrapping "4k3/8/8/p5p1/7P/8/8/4K3 w - - 0 1")
                    ]
            )
        , Test.test "with sides that wrap, a rook gives check round the side"
            (\_ ->
                let
                    fen =
                        "8/8/8/8/1k1P3R/8/8/4K3 b - - 0 1"
                in
                Expect.equal ( False, True )
                    ( Lichess.Chess.inCheck Lichess.Chess.Black (fromFen fen)
                    , Lichess.Chess.inCheck Lichess.Chess.Black (wrapping fen)
                    )
            )
        , Test.test "the usual start with sides that wrap: plays on"
            (\_ ->
                -- 8 fewer than the usual 400: once white's c pawn (or g pawn) has moved, its
                -- queen (or bishop) reaches round the side and pins a pawn to black's king.
                let
                    wrapped =
                        wrapping "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
                in
                Expect.equal ( Nothing, 20, 392 )
                    ( Lichess.Chess.ending [ wrapped ], count 1 wrapped, count 2 wrapped )
            )
        , Test.test "moves are named as they are usually written down"
            (\_ ->
                Expect.equal
                    [ "Nf3", "exd5", "O-O", "O-O-O", "Qh4#", "Rad1", "R1e2", "exd8=Q+", "exd6" ]
                    [ Lichess.Chess.moveName "g1f3" Lichess.Chess.start
                    , Lichess.Chess.moveName "e4d5" (after "e2e4 d7d5")
                    , Lichess.Chess.moveName "e1g1" (fromFen "4k3/8/8/8/8/8/8/R3K2R w KQ - 0 1")
                    , Lichess.Chess.moveName "e1c1" (fromFen "4k3/8/8/8/8/8/8/R3K2R w KQ - 0 1")
                    , Lichess.Chess.moveName "d8h4" (after "f2f3 e7e5 g2g4")
                    , Lichess.Chess.moveName "a1d1" (fromFen "4k3/8/8/8/8/8/4K3/R6R w - - 0 1")
                    , Lichess.Chess.moveName "e1e2" (fromFen "7k/8/8/4R3/8/8/8/K3R3 w - - 0 1")
                    , Lichess.Chess.moveName "e7d8q" (fromFen "3r3k/4P3/8/8/8/8/8/K7 w - - 0 1")
                    , Lichess.Chess.moveName "e5d6" (after "e2e4 a7a6 e4e5 d7d5")
                    ]
            )
        , Test.test "the pieces a side is ahead by"
            (\_ ->
                let
                    position =
                        fromFen "rn2k3/pppp4/8/8/8/8/PPP5/R2QK3 w - - 0 1"
                in
                Expect.equal
                    [ { more = [ Lichess.Chess.Queen ], worth = 5 }
                    , { more = [ Lichess.Chess.Knight, Lichess.Chess.Pawn ], worth = -5 }
                    , { more = [], worth = 0 }
                    ]
                    [ Lichess.Chess.materialLead Lichess.Chess.White position
                    , Lichess.Chess.materialLead Lichess.Chess.Black position
                    , Lichess.Chess.materialLead Lichess.Chess.White Lichess.Chess.start
                    ]
            )
        , Test.test "what gives check, and the way it does, also round the side"
            (\_ ->
                let
                    named =
                        Maybe.map
                            (\{ king, attackers } ->
                                ( Lichess.Chess.squareName king
                                , List.map (\{ from, through } -> ( Lichess.Chess.squareName from, List.map Lichess.Chess.squareName through )) attackers
                                )
                            )
                in
                Expect.equal
                    [ Nothing
                    , Just ( "b4", [ ( "h4", [ "a4" ] ) ] )
                    , Just ( "e8", [ ( "e1", [ "e2", "e3", "e4", "e5", "e6", "e7" ] ), ( "f6", [] ) ] )
                    ]
                    [ named (Lichess.Chess.checks (fromFen "8/8/8/8/1k1P3R/8/8/4K3 b - - 0 1"))
                    , named (Lichess.Chess.checks (wrapping "8/8/8/8/1k1P3R/8/8/4K3 b - - 0 1"))
                    , named (Lichess.Chess.checks (fromFen "4k3/8/5N2/8/8/8/8/4R2K b - - 0 1"))
                    ]
            )
        , Test.test "premoves go as if nothing were in the way"
            (\_ ->
                Expect.equal
                    [ [ "d3", "e3", "e4", "f3" ], [ "a3", "c3", "d2" ], [ "c1", "d1", "d2", "e2", "f1", "f2", "g1" ], [] ]
                    (List.map
                        (\name ->
                            Lichess.Chess.squareFromName name
                                |> Maybe.map (\square -> Lichess.Chess.premovesFrom Lichess.Chess.White square Lichess.Chess.start)
                                |> Maybe.withDefault []
                                |> List.map Lichess.Chess.squareName
                                |> List.sort
                        )
                        [ "e2", "b1", "e1", "e7" ]
                    )
            )
        , Test.test "promotion"
            (\_ ->
                Expect.equal (white Lichess.Chess.Knight)
                    (pieceOn "a8" (Lichess.Chess.applyUci "a7a8n" (fromFen "8/P7/8/8/8/8/8/k1K5 w - - 0 1")))
            )
        ]



-- STREAMS


chunk : String -> String
chunk text =
    hex (String.length text) ++ "\u{000D}\n" ++ text ++ "\u{000D}\n"


hex : Int -> String
hex n =
    (if n >= 16 then
        hex (n // 16)

     else
        ""
    )
        ++ String.slice (modBy 16 n) (modBy 16 n + 1) "0123456789abcdef"


head : String -> String
head status =
    "HTTP/1.1 "
        ++ status
        ++ "\u{000D}\nContent-Type: application/x-ndjson; charset=utf-8\u{000D}\nTransfer-Encoding: chunked\u{000D}\nConnection: close\u{000D}\n\u{000D}\n"


{-| The lines and the status from a response arriving in these pieces.
-}
feedAll : List String -> ( Maybe Int, List String )
feedAll pieces =
    let
        ( finished, lines ) =
            List.foldl
                (\piece ( soFar, got ) ->
                    let
                        ( next, more ) =
                            Lichess.Stream.feed piece soFar
                    in
                    ( next, got ++ more )
                )
                ( Lichess.Stream.init, [] )
                pieces
    in
    ( finished.status, lines )


response : String
response =
    head "200 OK"
        ++ chunk "{\"a\":1}\n"
        ++ chunk "\n"
        ++ chunk "{\"b\":2}\n{\"c\":"
        ++ chunk "3}\n"
        ++ "0\u{000D}\n\u{000D}\n"


stream : Test
stream =
    Test.describe "streamed responses"
        [ Test.test "lines from chunks, empty ones left out"
            (\_ ->
                Expect.equal ( Just 200, [ "{\"a\":1}", "{\"b\":2}", "{\"c\":3}" ] ) (feedAll [ response ])
            )
        , Test.test "however the bytes are split up"
            (\_ ->
                Expect.equal (feedAll [ response ])
                    (feedAll (List.map String.fromChar (String.toList response)))
            )
        , Test.test "a refusal's status and reason"
            (\_ ->
                let
                    ( finished, _ ) =
                        Lichess.Stream.feed
                            "HTTP/1.1 401 Unauthorized\u{000D}\nContent-Length: 25\u{000D}\n\u{000D}\n{\"error\":\"No such token\"}"
                            Lichess.Stream.init
                in
                Expect.equal ( Just 401, Just "No such token" )
                    ( finished.status, Lichess.Stream.finish finished |> Maybe.andThen Lichess.Api.errorText )
            )
        , Test.test "the request for a seek"
            (\_ ->
                Expect.equal
                    [ "POST /api/board/seek HTTP/1.1"
                    , "Host: lichess.org"
                    , "Authorization: Bearer abc"
                    , "Accept: application/x-ndjson"
                    , "User-Agent: ElmOS"
                    , "Connection: close"
                    , "Content-Type: application/x-www-form-urlencoded"
                    , "Content-Length: 19"
                    , ""
                    , "time=10&increment=0"
                    ]
                    (String.split "\u{000D}\n"
                        (Lichess.Stream.request
                            { method = "POST", path = "/api/board/seek", token = "abc", body = Just "time=10&increment=0" }
                        )
                    )
            )
        ]



-- JSON (the shapes are those of the examples in lichess-org/api)


gameStartLine : String
gameStartLine =
    """{"type":"gameStart","game":{"fullId":"iCy8DD3KxNmI","gameId":"iCy8DD3K","color":"black","speed":"rapid","opponent":{"id":"aaron","username":"Aaron","rating":889},"isMyTurn":false}}"""


gameFullLine : String
gameFullLine =
    """{"id":"iCy8DD3K","variant":{"key":"standard","name":"Standard"},"speed":"rapid","white":{"id":"aaron","name":"Aaron","title":null,"rating":889},"black":{"id":"me","name":"Me","title":null,"rating":752,"provisional":true},"initialFen":"startpos","clock":{"initial":600000,"increment":0},"type":"gameFull","state":{"type":"gameState","moves":"e2e4","wtime":600000,"btime":600000,"winc":0,"binc":0,"status":"started"}}"""


{-| The game's state after these moves.
-}
stateLine : String -> String
stateLine moves =
    "{\"type\":\"gameState\",\"moves\":\"" ++ moves ++ "\",\"wtime\":600000,\"btime\":600000,\"winc\":0,\"binc\":0,\"status\":\"started\"}\n"


challengeLine : String
challengeLine =
    """{"type":"challenge","challenge":{"id":"cMB4MrbB","status":"created","challenger":{"name":"Adriana","id":"adriana","rating":737},"destUser":{"name":"Me","id":"me"},"variant":{"key":"standard","name":"Standard"},"rated":false,"speed":"blitz","timeControl":{"type":"clock","limit":300,"increment":3,"show":"5+3"},"color":"random"},"compat":{"bot":false,"board":true}}"""


api : Test
api =
    Test.describe "what Lichess says"
        [ Test.test "a game starting"
            (\_ ->
                Expect.equal
                    (Just
                        (Lichess.Api.GameStart
                            { id = "iCy8DD3K", opponent = "Aaron", isMyTurn = False, speed = "rapid" }
                        )
                    )
                    (Lichess.Api.event gameStartLine)
            )
        , Test.test "a challenge"
            (\_ ->
                Expect.equal
                    (Just
                        (Lichess.Api.ChallengeCame
                            { id = "cMB4MrbB"
                            , challengerId = "adriana"
                            , challenger = "Adriana"
                            , rating = Just 737
                            , time = "5+3"
                            , rated = False
                            , variant = "standard"
                            , board = True
                            }
                        )
                    )
                    (Lichess.Api.event challengeLine)
            )
        , Test.test "the game's first line"
            (\_ ->
                case Lichess.Api.gameEvent gameFullLine of
                    Just (Lichess.Api.Full full) ->
                        Expect.equal ( "Me", "e2e4", "startpos" ) ( full.black.name, full.state.moves, full.initialFen )

                    _ ->
                        Expect.fail "not read as a gameFull"
            )
        , Test.test "the end of a challenge"
            (\_ ->
                Expect.equal (Lichess.Api.WaitingDone "declined") (Lichess.Api.waitingEvent "{\"done\":\"declined\"}")
            )
        ]



-- PLAYING


bytesOf : String -> Bytes.Encode.Encoder
bytesOf =
    Bytes.Encode.string


{-| What opens: the ids of the connections asked for, in order.
-}
opened : List Effect -> List String
opened effects =
    List.filterMap
        (\effect ->
            case effect of
                Effect.TlsOpen { id } ->
                    Just id

                _ ->
                    Nothing
        )
        effects


requests : List Effect -> List String
requests effects =
    List.filterMap
        (\effect ->
            case effect of
                Effect.Http http ->
                    Just (http.method ++ " " ++ http.url)

                _ ->
                    Nothing
        )
        effects


line : String -> String
line text =
    head "200 OK" ++ chunk (text ++ "\n")


receive : String -> String -> Lichess.Model -> ( Lichess.Model, List Effect )
receive id text model =
    Lichess.tlsData 1000 id (Bytes.Encode.encode (bytesOf text)) model


loggedIn : Lichess.Model
loggedIn =
    let
        init =
            Lichess.init
    in
    { init | token = "abc", account = Just { id = "me", username = "Me" } }


squareId : String -> Lichess.Types.UiId
squareId name =
    Lichess.Types.Square (Lichess.Chess.squareFromName name |> Maybe.withDefault -1)


click : Lichess.Types.UiId -> Lichess.Model -> ( Lichess.Model, List Effect )
click id model =
    let
        ( next, outMsg ) =
            Lichess.onClick TestEvent.event id model
    in
    case outMsg of
        Lichess.Host effects ->
            ( next, effects )

        Lichess.ClearTokenBox effects ->
            ( next, effects )

        Lichess.NoOutMsg ->
            ( next, [] )

        Lichess.TakeFocus ->
            ( next, [] )


playing : Test
playing =
    Test.describe "playing"
        [ Test.test "nothing connects while the window is closed or logged out"
            (\_ ->
                Expect.equal ( [], [] )
                    ( opened (Tuple.second (Lichess.tick False 1000 loggedIn))
                    , opened (Tuple.second (Lichess.tick True 1000 Lichess.init))
                    )
            )
        , Test.test "the game that starts is followed, and a move is sent"
            (\_ ->
                let
                    ( listening, effects ) =
                        Lichess.tick True 1000 loggedIn

                    eventsId =
                        List.head (opened effects) |> Maybe.withDefault ""

                    ( found, gameEffects ) =
                        receive eventsId (line gameStartLine) listening

                    gameId =
                        List.head (opened gameEffects) |> Maybe.withDefault ""

                    ( game, _ ) =
                        receive gameId (line gameFullLine) found

                    -- We play black, and white has moved: pick up the e pawn, put it on e5.
                    ( picked, _ ) =
                        click (squareId "e7") game

                    ( moved, moveEffects ) =
                        click (squareId "e5") picked
                in
                Expect.equal
                    ( [ "POST https://lichess.org/api/board/game/iCy8DD3K/move/e7e5" ], Just (Just "e7e5") )
                    ( requests moveEffects, Maybe.map .pending moved.game )
            )
        , Test.test "a premove is sent once they have moved, and dropped if a move is taken back"
            (\_ ->
                let
                    ( listening, effects ) =
                        Lichess.tick True 1000 loggedIn

                    ( found, gameEffects ) =
                        receive (Maybe.withDefault "" (List.head (opened effects))) (line gameStartLine) listening

                    gameId =
                        List.head (opened gameEffects) |> Maybe.withDefault ""

                    ( game, _ ) =
                        receive gameId (line gameFullLine) found

                    -- Our move is on its way when the premove is chosen, and is then told back.
                    ( premoved, atFirst ) =
                        clicks [ "e7", "e5", "b8", "c6" ] game

                    ( toldBack, onOurs ) =
                        receive gameId (chunk (stateLine "e2e4 e7e5")) premoved

                    ( _, onTheirs ) =
                        receive gameId (chunk (stateLine "e2e4 e7e5 g1f3")) toldBack

                    ( takenBack, onTakeback ) =
                        receive gameId (chunk (stateLine "e2e4")) toldBack
                in
                Expect.equal
                    ( [ [], [], [ "POST https://lichess.org/api/board/game/iCy8DD3K/move/b8c6" ], [] ]
                    , Just Nothing
                    )
                    ( List.map requests [ atFirst, onOurs, onTheirs, onTakeback ]
                    , Maybe.map .premove takenBack.game
                    )
            )
        , Test.test "our move is heard when it is made, theirs when it comes, and what is told again isn't"
            (\_ ->
                let
                    ( listening, effects ) =
                        Lichess.tick True 1000 loggedIn

                    ( found, gameEffects ) =
                        receive (Maybe.withDefault "" (List.head (opened effects))) (line gameStartLine) listening

                    gameId =
                        List.head (opened gameEffects) |> Maybe.withDefault ""

                    ( game, _ ) =
                        receive gameId (line gameFullLine) found

                    ( moved, _ ) =
                        clicks [ "e7", "e5" ] game

                    ( toldBack, _ ) =
                        receive gameId (chunk (stateLine "e2e4 e7e5")) moved

                    ( answered, _ ) =
                        receive gameId (chunk (stateLine "e2e4 e7e5 d1h5")) toldBack

                    sounds model =
                        List.map .sound (Maybe.withDefault [] (Maybe.map .sounds model.game))
                in
                Expect.equal
                    [ [ Lichess.Sounds.Started ]
                    , [ Lichess.Sounds.Moved, Lichess.Sounds.Started ]
                    , [ Lichess.Sounds.Moved, Lichess.Sounds.Started ]
                    , [ Lichess.Sounds.Moved, Lichess.Sounds.Moved, Lichess.Sounds.Started ]
                    ]
                    (List.map sounds [ game, moved, toldBack, answered ])
            )
        , Test.test "a silent stream is closed, and opened again"
            (\_ ->
                let
                    ( listening, effects ) =
                        Lichess.tick True 1000 loggedIn

                    ( _, more ) =
                        Lichess.tick True 60000 listening
                in
                Expect.equal ( 1, 1, [ Effect.TlsClose (Maybe.withDefault "" (List.head (opened effects))) ] )
                    ( List.length (opened effects)
                    , List.length (opened more)
                    , List.filter (\effect -> List.isEmpty (opened [ effect ])) more
                    )
            )
        , Test.test "a refused move is taken back"
            (\_ ->
                let
                    failed =
                        Lichess.httpResponse "move" (Err Effect.Timeout) loggedIn |> Tuple.first
                in
                Expect.equal True (failed.error /= Nothing)
            )
        ]



-- THE COMPUTER


levels : List Lichess.Bot.Level
levels =
    [ Lichess.Bot.Beginner, Lichess.Bot.Easy, Lichess.Bot.Medium, Lichess.Bot.Hard ]


botMove : Lichess.Bot.Level -> Int -> String -> Maybe String
botMove level seed moves =
    Maybe.map Lichess.Chess.toUci (Lichess.Bot.choose { level = level, seed = seed, moves = String.words moves, wraps = False })


{-| The positions of a game, the last one first.
-}
positionsOf : String -> List Lichess.Chess.Position
positionsOf moves =
    List.foldl
        (\uci positions ->
            case positions of
                position :: _ ->
                    Lichess.Chess.applyUci uci position :: positions

                [] ->
                    []
        )
        [ Lichess.Chess.start ]
        (String.words moves)


bot : Test
bot =
    Test.describe "the bot and the end of a game"
        [ Test.test "every level but the first gives a mate in one"
            (\_ ->
                Expect.equal [ Just "d8h4", Just "d8h4", Just "d8h4" ]
                    (List.map (\level -> botMove level 5 "f2f3 e7e5 g2g4") (List.drop 1 levels))
            )
        , Test.test "plays the same given the same game"
            (\_ ->
                Expect.equal (List.map (\level -> botMove level 9 "e2e4") levels)
                    (List.map (\level -> botMove level 9 "e2e4") levels)
            )
        , Test.test "has no move once it is mated"
            (\_ ->
                Expect.equal (List.map (\_ -> Nothing) levels)
                    (List.map (\level -> botMove level 1 "f2f3 e7e5 g2g4 d8h4") levels)
            )
        , Test.test "takes a queen left hanging"
            (\_ ->
                -- After 1 e4 e5 2 Qh5 Nf6 3 Qxf7+?? the king can take the queen.
                Expect.equal (Just "e8f7") (botMove Lichess.Bot.Medium 3 "e2e4 e7e5 d1h5 g8f6 h5f7")
            )
        , Test.test "checkmate, stalemate, repetition and bare kings"
            (\_ ->
                Expect.equal
                    [ Just Lichess.Chess.Checkmate
                    , Just Lichess.Chess.Stalemate
                    , Just Lichess.Chess.Repetition
                    , Nothing
                    , Just Lichess.Chess.InsufficientMaterial
                    , Nothing
                    ]
                    (List.map Lichess.Chess.ending
                        [ positionsOf "f2f3 e7e5 g2g4 d8h4"
                        , [ fromFen "7k/5Q2/6K1/8/8/8/8/8 b - - 0 1" ]
                        , positionsOf "g1f3 g8f6 f3g1 f6g8 g1f3 g8f6 f3g1 f6g8"
                        , positionsOf "g1f3 g8f6 f3g1 f6g8"
                        , [ fromFen "7k/8/6K1/8/8/5N2/8/8 b - - 0 1" ]
                        , [ fromFen "7k/8/6K1/8/8/5P2/8/8 b - - 0 1" ]
                        ]
                    )
            )
        ]


{-| A game as white, after choosing this clock.
-}
computerGame : String -> Lichess.Model
computerGame minutes =
    List.foldl (\id model -> Tuple.first (click (Lichess.Types.Computer id) model))
        (Lichess.onTextInput TestEvent.event (Lichess.Types.Computer Lichess.Types.MinutesBox) minutes Lichess.init
            |> Tuple.first
        )
        [ Lichess.Types.SetUp
        , Lichess.Types.ChooseSide (Just Lichess.Chess.White)
        , Lichess.Types.StartGame
        ]


{-| Runs the jobs asked for, as a worker would.
-}
answer : ( Lichess.Model, List Effect ) -> Lichess.Model
answer asked =
    Tuple.first (answerWithEffects asked)


answerWithEffects : ( Lichess.Model, List Effect ) -> ( Lichess.Model, List Effect )
answerWithEffects ( model, effects ) =
    List.foldl
        (\effect soFar ->
            case effect of
                Effect.Async { id, job } ->
                    case Workers.run job of
                        Workers.ChessMoved move ->
                            ( Lichess.computerMoved (String.replace "async_" "" id) move (Tuple.first soFar), [] )

                        _ ->
                            soFar

                _ ->
                    soFar
        )
        ( model, [] )
        effects
        |> (\( found, _ ) ->
                -- The computer takes half a second at least.
                Lichess.tick False 500 (Tuple.first (Lichess.tick False 0 found))
           )


{-| Clicks these squares in turn, giving the last click's effects.
-}
clicks : List String -> Lichess.Model -> ( Lichess.Model, List Effect )
clicks names model =
    List.foldl (\name ( soFar, _ ) -> click (squareId name) soFar) ( model, [] ) names


gameOf : Lichess.Model -> Maybe Lichess.Computer.Game
gameOf model =
    model.computer.game


{-| The same, on a board with two files of its copies on each side.
-}
dragBeside : Int -> Int -> Lichess.Board.Drag
dragBeside x y =
    let
        drag =
            dragAt x y
    in
    { drag | layout = { squareSize = 48, copies = 2 } }


{-| The mouse holding a piece at this point of a board with squares of 48.
-}
dragAt : Int -> Int -> Lichess.Board.Drag
dragAt x y =
    { from = 0, again = False, start = Coord.origin, at = Coord.xy x y, moved = True, layout = { squareSize = 48, copies = 0 } }


key : Keyboard.Key -> Lichess.Model -> Lichess.Model
key pressed model =
    Tuple.first (Lichess.onKey TestEvent.event { key = pressed, repeat = False } model)


computer : Test
computer =
    Test.describe "a game against the computer"
        [ Test.test "it answers a move, without an account"
            (\_ ->
                let
                    ( picked, _ ) =
                        click (squareId "e2") (computerGame "")

                    played =
                        answer (click (squareId "e4") picked)
                in
                Expect.equal (Just ( 2, Lichess.Chess.White, Nothing ))
                    (Maybe.map (\game -> ( List.length game.moves, game.position.turn, game.thinking )) (gameOf played))
            )
        , Test.test "a premove is played once the computer has moved, if it is legal"
            (\_ ->
                let
                    ( asked, job ) =
                        clicks [ "e2", "e4" ] (computerGame "")

                    -- What is left of a premove, and white's moves, once the computer has moved.
                    outcome names =
                        let
                            ( premoved, _ ) =
                                clicks names asked

                            ( played, effects ) =
                                answerWithEffects ( premoved, job )
                        in
                        Maybe.map
                            (\game -> ( game.premove, List.length game.moves, List.length effects ))
                            (gameOf played)
                in
                Expect.equal
                    [ Just ( Nothing, 3, 1 ), Just ( Nothing, 2, 0 ), Just ( Nothing, 2, 0 ) ]
                    [ outcome [ "g1", "f3" ]
                    , -- The rook is behind its own pawn.
                      outcome [ "a1", "a5" ]
                    , -- Clicking the board again cancels it.
                      outcome [ "g1", "f3", "e5" ]
                    ]
            )
        , Test.test "the computer takes at least half a second"
            (\_ ->
                let
                    ( asked, job ) =
                        clicks [ "e2", "e4" ] (computerGame "")

                    found =
                        List.foldl
                            (\effect model ->
                                case effect of
                                    Effect.Async { id } ->
                                        Lichess.computerMoved (String.replace "async_" "" id)
                                            (Just { from = 52, to = 36, promotion = Nothing })
                                            model

                                    _ ->
                                        model
                            )
                            asked
                            job

                    movesAt times =
                        List.foldl (\now model -> Tuple.first (Lichess.tick True now model)) found times
                            |> gameOf
                            |> Maybe.map (\game -> List.length game.moves)
                in
                Expect.equal [ Just 1, Just 1, Just 2 ]
                    [ movesAt [], movesAt [ 1000, 1499 ], movesAt [ 1000, 1499, 1500 ] ]
            )
        , Test.test "a move against the computer is heard when it is made"
            (\_ ->
                clicks [ "e2", "e4" ] (computerGame "")
                    |> Tuple.first
                    |> gameOf
                    |> Maybe.map (\game -> List.map .sound game.sounds)
                    |> Expect.equal (Just [ Lichess.Sounds.Moved, Lichess.Sounds.Started ])
            )
        , Test.test "the arrows go back and forth through the moves, and a click on the board back to now"
            (\_ ->
                let
                    played =
                        answer (clicks [ "e2", "e4" ] (computerGame ""))

                    shown model =
                        Maybe.map .moves model.browsing

                    back =
                        key Keyboard.ArrowLeft played

                    start =
                        key Keyboard.ArrowLeft (key Keyboard.ArrowLeft back)
                in
                Expect.equal
                    [ Nothing, Just 1, Just 0, Just 1, Nothing, Nothing, Just 1 ]
                    [ shown played
                    , shown back
                    , shown start
                    , shown (key Keyboard.ArrowRight start)
                    , shown (key Keyboard.ArrowRight back)
                    , shown (Tuple.first (click (squareId "d2") start))
                    , shown (Tuple.first (click (Lichess.Types.ShowMove 1) played))
                    ]
            )
        , Test.test "a piece picked up while the computer thinks stays picked up"
            (\_ ->
                let
                    ( asked, job ) =
                        clicks [ "e2", "e4" ] (computerGame "")

                    ( picked, _ ) =
                        clicks [ "g1" ] asked
                in
                Expect.equal (Just (Lichess.Chess.squareFromName "g1"))
                    (Maybe.map .selected (gameOf (answer ( picked, job ))))
            )
        , Test.test "a piece is dragged, and put back where it can't go"
            (\_ ->
                let
                    start =
                        computerGame ""

                    -- Presses the middle of a square, moves by this many squares and lets go.
                    drag name across up model =
                        let
                            square =
                                Lichess.Chess.squareFromName name |> Maybe.withDefault -1
                        in
                        Tuple.first (click (squareId name) model)
                            |> Lichess.mouseDown { before = model, square = square, copy = 0, within = Coord.xy 24 24, windowSize = Coord.xy 1920 1080 }
                            |> Lichess.dragBy (Coord.xy (across * 125) (up * -125))
                            |> Lichess.mouseUp 0

                    summary ( model, effects ) =
                        ( Maybe.map (\game -> ( List.reverse game.moves, Maybe.map Lichess.Chess.squareName game.selected )) (gameOf model)
                        , List.length effects
                        , model.drag
                        )
                in
                Expect.equal
                    [ ( Just ( [ "e2e4" ], Nothing ), 1, Nothing )
                    , ( Just ( [], Nothing ), 0, Nothing )
                    , ( Just ( [], Nothing ), 0, Nothing )
                    , ( Just ( [], Just "e2" ), 0, Nothing )
                    , ( Just ( [], Nothing ), 0, Nothing )
                    , ( Just ( [], Nothing ), 0, Nothing )
                    ]
                    (List.map summary
                        [ drag "e2" 0 2 start
                        , drag "e2" 1 2 start
                        , -- Off the board.
                          drag "e2" 0 -3 start
                        , -- A click picks it up, and another puts it back.
                          drag "e2" 0 0 start
                        , drag "e2" 0 0 (Tuple.first (drag "e2" 0 0 start))
                        , -- An empty square.
                          drag "e4" 0 1 start
                        ]
                    )
            )
        , Test.test "the board's squares are found from either side"
            (\_ ->
                Expect.equal [ Just "a8", Just "h1", Just "h1", Just "a8", Nothing, Just "h8", Just "a8", Nothing ]
                    (List.map (Maybe.map Lichess.Chess.squareName)
                        [ Lichess.Board.squareUnder Lichess.Chess.White (dragAt 0 0)
                        , Lichess.Board.squareUnder Lichess.Chess.White (dragAt 383 383)
                        , Lichess.Board.squareUnder Lichess.Chess.Black (dragAt 0 0)
                        , Lichess.Board.squareUnder Lichess.Chess.Black (dragAt 383 383)
                        , Lichess.Board.squareUnder Lichess.Chess.White (dragAt 384 10)
                        , -- On the copies.
                          Lichess.Board.squareUnder Lichess.Chess.White (dragBeside -1 10)
                        , Lichess.Board.squareUnder Lichess.Chess.White (dragBeside 384 10)
                        , Lichess.Board.squareUnder Lichess.Chess.White (dragBeside -97 10)
                        ]
                    )
            )
        , Test.test "the clock runs only while the game is shown, and ends it"
            (\_ ->
                let
                    ticks shown from count_ model =
                        List.foldl
                            (\i soFar -> Tuple.first (Lichess.tick shown (from + i * 1000) soFar))
                            model
                            (List.range 1 count_)

                    hidden =
                        ticks False 0 100 (computerGame "0.5")

                    result model =
                        Maybe.andThen .result (gameOf model)
                in
                Expect.equal
                    [ Nothing, Nothing, Just { winner = Just Lichess.Chess.Black, why = "on time" } ]
                    [ result hidden, result (ticks True 100000 29 hidden), result (ticks True 100000 30 hidden) ]
            )
        , Test.test "no game starts with a clock that can't be read"
            (\_ -> Expect.equal Nothing (gameOf (computerGame "abc")))
        ]
