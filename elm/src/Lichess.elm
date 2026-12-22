module Lichess exposing
    ( Connection
    , Game
    , Model
    , OutMsg(..)
    , Waiting
    , challengeStyle
    , httpResponse
    , init
    , limits
    , onAppClose
    , onAppOpen
    , onClick
    , onKey
    , onTextInput
    , tick
    , tlsClosed
    , tlsData
    , tlsOpened
    , tokenStyle
    , view
    )

{-| Play chess on lichess.org against other people, with Lichess's Board API
(https://lichess.org/api#tag/Board).

**Logging in.** There is no web browser to sign in with, so the user makes a personal
access token on another device and types it here. It is kept in the Model, as it is.

**Connections.** Single requests (a move, resigning) go through Effect.Http. What Lichess
streams (what happens to the account, what happens in the game, and a seek or challenge,
which lasts as long as its connection) is read from TLS connections of our own
(Lichess.Stream). They are only open while the app's window is, and `tick` opens them
again when one is lost: Lichess sends something every few seconds, so a silent one is
lost, such as after the computer was restarted.

Lichess only lets the Board API seek a random opponent for rapid and classical games.
Blitz is for challenging someone by name.

-}

import App
import Bytes exposing (Bytes)
import Bytes.Encode
import Color exposing (Color)
import Coord exposing (Coord)
import Duration
import Effect exposing (Effect)
import Email.Imap
import Keyboard
import Lichess.Api
import Lichess.Chess
import Lichess.Stream
import Lichess.Types
import Sprite
import Sprites
import TextInput
import Time
import Ui
import UiId exposing (UiId)
import Units


{-| A streamed request.
-}
type alias Connection =
    { id : String
    , -- Sent once the connection is open.
      request : String
    , response : Lichess.Stream.Stream
    , -- When something last came (ms). Nothing until the first tick after opening.
      heardAt : Maybe Int
    }


{-| A seek or a challenge that is waiting for the other player.
-}
type alias Waiting =
    { description : String, connection : Connection }


type alias Game =
    { id : String
    , connection : Maybe Connection
    , full : Maybe Lichess.Api.GameFull
    , state : Maybe Lichess.Api.GameState
    , -- When `state` came (ms), for counting the clocks down.
      stateAt : Int
    , position : Lichess.Chess.Position
    , -- The square of the piece picked up.
      selected : Maybe Int
    , -- A pawn move waiting for the choice of the new piece.
      promoting : Maybe { from : Int, to : Int }
    , -- A move sent that Lichess hasn't told back yet.
      pending : Maybe String
    , -- Since when the opponent has been gone (ms), and how long after that the win can
      -- be claimed (seconds).
      gone : Maybe { at : Int, claimAfter : Int }
    , confirmResign : Bool
    }


{-| What the app remembers, also after a restart.
-}
type alias Model =
    { -- "" when logged out.
      token : String
    , tokenTyped : String
    , -- Who the token is for, once Lichess has said.
      account : Maybe Lichess.Api.Account
    , loggingIn : Bool
    , challengeName : String
    , timeControl : Int
    , rated : Bool
    , games : List Lichess.Api.GameSummary
    , challenges : List Lichess.Api.Challenge
    , events : Maybe Connection
    , waiting : Maybe Waiting
    , -- A game we asked for is to be shown when it starts.
      expecting : Bool
    , game : Maybe Game
    , error : Maybe String
    , connectionCount : Int
    , -- No connection is opened before this (ms).
      retryAt : Int
    }


{-| What the app asks of the OS. Main does what each one says (`lichessApp`).
-}
type OutMsg
    = NoOutMsg
    | Host (List Effect)
    | TakeFocus
    | -- Logged out: empty the token's box.
      ClearTokenBox (List Effect)


init : Model
init =
    { token = ""
    , tokenTyped = ""
    , account = Nothing
    , loggingIn = False
    , challengeName = ""
    , timeControl = 2
    , rated = False
    , games = []
    , challenges = []
    , events = Nothing
    , waiting = Nothing
    , expecting = False
    , game = Nothing
    , error = Nothing
    , connectionCount = 0
    , retryAt = 0
    }


type alias TimeControl =
    { minutes : Int, increment : Int }


timeControls : List TimeControl
timeControls =
    [ { minutes = 3, increment = 2 }
    , { minutes = 5, increment = 3 }
    , { minutes = 10, increment = 0 }
    , { minutes = 10, increment = 5 }
    , { minutes = 15, increment = 10 }
    , { minutes = 30, increment = 0 }
    , { minutes = 30, increment = 20 }
    ]


chosenTime : Model -> TimeControl
chosenTime model =
    List.drop model.timeControl timeControls
        |> List.head
        |> Maybe.withDefault { minutes = 10, increment = 0 }


timeText : TimeControl -> String
timeText time =
    String.fromInt time.minutes ++ "+" ++ String.fromInt time.increment


{-| Whether Lichess lets the Board API look for a random opponent with this clock: rapid
or slower, which is 8 minutes or more for a game of 40 moves.
-}
canSeek : TimeControl -> Bool
canSeek time =
    time.minutes * 60 + 40 * time.increment >= 480



-- CONNECTIONS


{-| How long a stream may say nothing: Lichess sends an empty line every 7 seconds.
-}
silenceMs : Int
silenceMs =
    20000


{-| A new connection and the effect that opens it.
-}
connect : Int -> { method : String, path : String, body : Maybe String } -> Model -> ( Connection, Model, Effect )
connect now { method, path, body } model =
    let
        id =
            "lichess-" ++ String.fromInt now ++ "-" ++ String.fromInt model.connectionCount
    in
    ( { id = id
      , request = Lichess.Stream.request { method = method, path = path, token = model.token, body = body }
      , response = Lichess.Stream.init
      , heardAt = Just now
      }
    , { model | connectionCount = model.connectionCount + 1 }
    , Effect.TlsOpen { id = id, host = "lichess.org", portNumber = 443 }
    )


connectEvents : Int -> Model -> ( Model, List Effect )
connectEvents now model =
    let
        ( connection, model2, effect ) =
            connect now { method = "GET", path = "/api/stream/event", body = Nothing } model
    in
    -- Lichess sends the games and challenges there are on opening.
    ( { model2 | events = Just connection, games = [], challenges = [] }, [ effect ] )


connectGame : Int -> Model -> ( Model, List Effect )
connectGame now model =
    case model.game of
        Just game ->
            let
                ( connection, model2, effect ) =
                    connect now { method = "GET", path = "/api/board/game/stream/" ++ game.id, body = Nothing } model
            in
            ( { model2 | game = Just { game | connection = Just connection } }, [ effect ] )

        Nothing ->
            ( model, [] )


close : Maybe Connection -> List Effect
close maybe =
    case maybe of
        Just connection ->
            [ Effect.TlsClose connection.id ]

        Nothing ->
            []


closeAll : Model -> ( Model, List Effect )
closeAll model =
    ( { model
        | events = Nothing
        , waiting = Nothing
        , expecting = False
        , game = Maybe.map (\game -> { game | connection = Nothing }) model.game
      }
    , close model.events
        ++ close (Maybe.map .connection model.waiting)
        ++ close (Maybe.andThen .connection model.game)
    )


waitingId : Model -> Maybe String
waitingId model =
    Maybe.map (\waiting -> waiting.connection.id) model.waiting


silent : Int -> Connection -> Bool
silent now connection =
    case connection.heardAt of
        Just heardAt ->
            now - heardAt > silenceMs

        Nothing ->
            False


{-| Whether the game's stream still has something to say.
-}
running : Game -> Bool
running game =
    case game.state of
        Just state ->
            state.status == "started" || state.status == "created"

        Nothing ->
            True


{-| Every frame: drops the connections that have gone silent, and opens those that should
be open.
-}
tick : Bool -> Int -> Model -> ( Model, List Effect )
tick appOpen now model =
    if not appOpen || model.account == Nothing then
        ( model, [] )

    else
        let
            ( model2, dropped ) =
                dropSilent now model

            ( model3, events ) =
                if model2.events == Nothing && now >= model2.retryAt then
                    connectEvents now model2

                else
                    ( model2, [] )

            ( model4, game ) =
                case model3.game of
                    Just current ->
                        if current.connection == Nothing && running current && now >= model3.retryAt then
                            connectGame now model3

                        else
                            ( model3, [] )

                    Nothing ->
                        ( model3, [] )
        in
        ( model4, dropped ++ events ++ game )


dropSilent : Int -> Model -> ( Model, List Effect )
dropSilent now model =
    let
        check : Maybe Connection -> ( Maybe Connection, List Effect )
        check maybe =
            case maybe of
                Just connection ->
                    if silent now connection then
                        ( Nothing, close maybe )

                    else
                        ( maybe, [] )

                Nothing ->
                    ( Nothing, [] )

        ( events, eventsClose ) =
            check model.events

        ( game, gameClose ) =
            case model.game of
                Just current ->
                    let
                        ( connection, effects ) =
                            check current.connection
                    in
                    ( Just { current | connection = connection }, effects )

                Nothing ->
                    ( Nothing, [] )

        ( waiting, waitingClose, error ) =
            case model.waiting of
                Just current ->
                    if silent now current.connection then
                        ( Nothing, [ Effect.TlsClose current.connection.id ], Just "Lost the connection while waiting." )

                    else
                        ( model.waiting, [], model.error )

                Nothing ->
                    ( Nothing, [], model.error )
    in
    ( { model | events = events, game = game, waiting = waiting, error = error }
    , eventsClose ++ gameClose ++ waitingClose
    )


send : Connection -> Effect
send connection =
    Effect.TlsSend { id = connection.id, data = Bytes.Encode.encode (Bytes.Encode.string connection.request) }


tlsOpened : String -> Model -> ( Model, List Effect )
tlsOpened id model =
    let
        opened =
            List.filter (\connection -> connection.id == id)
                (List.filterMap identity
                    [ model.events
                    , Maybe.map .connection model.waiting
                    , Maybe.andThen .connection model.game
                    ]
                )
    in
    ( model, List.map send opened )


tlsData : Int -> String -> Bytes -> Model -> ( Model, List Effect )
tlsData now id bytes model =
    let
        receive : Connection -> ( Connection, List String )
        receive connection =
            let
                ( response, lines ) =
                    Lichess.Stream.feed (Email.Imap.bytesToString bytes) connection.response
            in
            ( { connection | response = response, heardAt = Just now }, lines )
    in
    if Maybe.map .id model.events == Just id then
        case model.events of
            Just connection ->
                let
                    ( connection2, lines ) =
                        receive connection
                in
                if connection2.response.status == Just 200 then
                    List.foldl (andThen (gotEventLine now)) ( { model | events = Just connection2 }, [] ) lines

                else
                    ( { model | events = Just connection2 }, [] )

            Nothing ->
                ( model, [] )

    else if waitingId model == Just id then
        case model.waiting of
            Just waiting ->
                let
                    ( connection2, lines ) =
                        receive waiting.connection
                in
                List.foldl (andThen gotWaitingLine)
                    ( { model | waiting = Just { waiting | connection = connection2 } }, [] )
                    lines

            Nothing ->
                ( model, [] )

    else
        case model.game of
            Just game ->
                case game.connection of
                    Just connection ->
                        if connection.id == id then
                            let
                                ( connection2, lines ) =
                                    receive connection

                                game2 =
                                    { game | connection = Just connection2 }
                            in
                            if connection2.response.status == Just 200 then
                                ( { model | game = Just (List.foldl (gotGameLine now) game2 lines) }, [] )

                            else
                                ( { model | game = Just game2 }, [] )

                        else
                            ( model, [] )

                    Nothing ->
                        ( model, [] )

            Nothing ->
                ( model, [] )


andThen : (String -> Model -> ( Model, List Effect )) -> String -> ( Model, List Effect ) -> ( Model, List Effect )
andThen f line ( model, effects ) =
    let
        ( model2, more ) =
            f line model
    in
    ( model2, effects ++ more )


tlsClosed : Int -> String -> String -> Model -> ( Model, List Effect )
tlsClosed now id reason model =
    if Maybe.map .id model.events == Just id then
        case Maybe.andThen (\connection -> connection.response.status) model.events of
            Just 401 ->
                loggedOut (Just "Lichess no longer accepts the token. Log in with a new one.") model

            Just 429 ->
                ( { model | events = Nothing, retryAt = now + 60000, error = Just "Lichess says to slow down." }, [] )

            _ ->
                ( { model | events = Nothing, retryAt = now + 5000 }, [] )

    else if waitingId model == Just id then
        case model.waiting of
            Just waiting ->
                let
                    response =
                        waiting.connection.response

                    failed =
                        response.status /= Just 200
                in
                ( { model
                    | waiting = Nothing
                    , expecting = model.expecting && not failed
                    , error =
                        if failed then
                            Just
                                (Lichess.Stream.finish response
                                    |> Maybe.andThen Lichess.Api.errorText
                                    |> Maybe.withDefault ("Lichess didn't take it: " ++ reason)
                                )

                        else
                            model.error
                  }
                , []
                )

            Nothing ->
                ( model, [] )

    else
        case model.game of
            Just game ->
                if Maybe.map .id game.connection == Just id then
                    if Maybe.andThen (\connection -> connection.response.status) game.connection == Just 404 then
                        ( { model | game = Nothing, error = Just "That game wasn't found." }, [] )

                    else
                        ( { model | game = Just { game | connection = Nothing }, retryAt = now + 3000 }, [] )

                else
                    ( model, [] )

            Nothing ->
                ( model, [] )



-- WHAT LICHESS SAYS


newGame : String -> Game
newGame id =
    { id = id
    , connection = Nothing
    , full = Nothing
    , state = Nothing
    , stateAt = 0
    , position = Lichess.Chess.start
    , selected = Nothing
    , promoting = Nothing
    , pending = Nothing
    , gone = Nothing
    , confirmResign = False
    }


openGame : Int -> String -> Model -> ( Model, List Effect )
openGame now id model =
    let
        old =
            close (Maybe.andThen .connection model.game)

        ( model2, effects ) =
            connectGame now { model | game = Just (newGame id), expecting = False, error = Nothing }
    in
    ( model2, old ++ effects )


gotEventLine : Int -> String -> Model -> ( Model, List Effect )
gotEventLine now line model =
    case Lichess.Api.event line of
        Just (Lichess.Api.GameStart summary) ->
            gotGameStart now
                summary
                { model
                    | games = List.filter (\game -> game.id /= summary.id) model.games ++ [ summary ]
                    , challenges = List.filter (\challenge -> challenge.id /= summary.id) model.challenges
                }

        Just (Lichess.Api.GameFinish id) ->
            ( { model | games = List.filter (\game -> game.id /= id) model.games }, [] )

        Just (Lichess.Api.ChallengeCame challenge) ->
            if Just challenge.challengerId == Maybe.map .id model.account then
                ( model, [] )

            else
                ( { model | challenges = List.filter (\c -> c.id /= challenge.id) model.challenges ++ [ challenge ] }, [] )

        Just (Lichess.Api.ChallengeCanceled id) ->
            ( { model | challenges = List.filter (\c -> c.id /= id) model.challenges }, [] )

        Just (Lichess.Api.ChallengeDeclined { id }) ->
            ( { model | challenges = List.filter (\c -> c.id /= id) model.challenges }, [] )

        Just Lichess.Api.OtherEvent ->
            ( model, [] )

        Nothing ->
            ( model, [] )


{-| Shows a game that started, if it is the one asked for or nothing else is shown.
-}
gotGameStart : Int -> Lichess.Api.GameSummary -> Model -> ( Model, List Effect )
gotGameStart now summary model =
    let
        current =
            Maybe.map .id model.game == Just summary.id

        wanted =
            model.expecting || (model.game == Nothing && summary.speed /= "correspondence")
    in
    if not current && wanted then
        openGame now summary.id model

    else
        ( model, [] )


gotWaitingLine : String -> Model -> ( Model, List Effect )
gotWaitingLine line model =
    case Lichess.Api.waitingEvent line of
        Lichess.Api.WaitingDone done ->
            if done == "accepted" then
                ( model, [] )

            else
                ( { model | expecting = False, error = Just ("The challenge was " ++ done ++ ".") }, [] )

        Lichess.Api.WaitingError error ->
            ( { model | error = Just error }, [] )

        Lichess.Api.OtherWaitingEvent ->
            ( model, [] )


gotGameLine : Int -> String -> Game -> Game
gotGameLine now line game =
    case Lichess.Api.gameEvent line of
        Just (Lichess.Api.Full full) ->
            gotState now full.state { game | full = Just full }

        Just (Lichess.Api.State state) ->
            gotState now state game

        Just (Lichess.Api.OpponentGone { gone, claimWinInSeconds }) ->
            { game
                | gone =
                    case claimWinInSeconds of
                        Just seconds ->
                            if gone then
                                Just { at = now, claimAfter = seconds }

                            else
                                Nothing

                        Nothing ->
                            Nothing
            }

        Just Lichess.Api.OtherGameEvent ->
            game

        Nothing ->
            game


moveList : String -> List String
moveList moves =
    String.words moves


gotState : Int -> Lichess.Api.GameState -> Game -> Game
gotState now state game =
    let
        initial =
            case game.full of
                Just full ->
                    if full.initialFen == "startpos" then
                        Lichess.Chess.start

                    else
                        Lichess.Chess.fromFen full.initialFen |> Maybe.withDefault Lichess.Chess.start

                Nothing ->
                    Lichess.Chess.start

        moved =
            Maybe.map .moves game.state /= Just state.moves
    in
    { game
        | state = Just state
        , stateAt = now
        , position = List.foldl Lichess.Chess.applyUci initial (moveList state.moves)
        , pending =
            if moved then
                Nothing

            else
                game.pending
        , selected =
            if moved then
                Nothing

            else
                game.selected
        , promoting =
            if moved then
                Nothing

            else
                game.promoting
        , confirmResign = game.confirmResign && state.status == "started"
    }


{-| Which side we play.
-}
mySide : Model -> Game -> Lichess.Chess.Side
mySide model game =
    case ( game.full, model.account ) of
        ( Just full, Just account ) ->
            if full.black.id == account.id then
                Lichess.Chess.Black

            else
                Lichess.Chess.White

        _ ->
            Lichess.Chess.White


{-| Whether the pieces can be moved: a running game, our turn, nothing on its way.
-}
myTurn : Model -> Game -> Bool
myTurn model game =
    case ( game.full, game.state ) of
        ( Just full, Just state ) ->
            state.status
                == "started"
                && game.pending
                == Nothing
                && (full.variant == "standard" || full.variant == "fromPosition")
                && game.position.turn
                == mySide model game

        _ ->
            False



-- REQUESTS


httpRequest : String -> String -> String -> Maybe String -> String -> Effect
httpRequest tag method path form token =
    Effect.Http
        { id = "lichess_" ++ tag
        , method = method
        , url = "https://lichess.org" ++ path
        , headers =
            ( "Authorization", "Bearer " ++ token )
                :: (case form of
                        Just _ ->
                            [ ( "Content-Type", "application/x-www-form-urlencoded" ) ]

                        Nothing ->
                            []
                   )
        , body =
            case form of
                Just text ->
                    Bytes.Encode.encode (Bytes.Encode.string text)

                Nothing ->
                    Effect.noBody
        , timeoutMs = Just (Duration.seconds 20)
        }


{-| An answer to `httpRequest`: `tag` says to which.
-}
httpResponse : String -> Result Effect.HttpError Effect.HttpResponse -> Model -> ( Model, List Effect )
httpResponse tag result model =
    case result of
        Ok response ->
            let
                text =
                    Effect.bodyToString response.body |> Maybe.withDefault ""

                ok =
                    response.status >= 200 && response.status < 300
            in
            if tag == "account" then
                if not model.loggingIn then
                    ( model, [] )

                else
                    case ( ok, Lichess.Api.account text ) of
                        ( True, Just account ) ->
                            ( { model | loggingIn = False, account = Just account, error = Nothing, retryAt = 0 }, [] )

                        _ ->
                            ( { model
                                | loggingIn = False
                                , token = ""
                                , error =
                                    Just
                                        (if response.status == 401 then
                                            "Lichess didn't accept that token."

                                         else
                                            "Couldn't log in (HTTP " ++ String.fromInt response.status ++ ")."
                                        )
                              }
                            , []
                            )

            else if ok then
                ( model, [] )

            else
                ( requestFailed
                    tag
                    (Lichess.Api.errorText text |> Maybe.withDefault ("Lichess refused (HTTP " ++ String.fromInt response.status ++ ")."))
                    model
                , []
                )

        Err error ->
            ( requestFailed tag ("Couldn't reach Lichess: " ++ Effect.httpErrorToString error) model, [] )


requestFailed : String -> String -> Model -> Model
requestFailed tag error model =
    { model
        | error = Just error
        , loggingIn = model.loggingIn && tag /= "account"
        , token =
            if tag == "account" then
                ""

            else
                model.token
        , game =
            if tag == "move" then
                Maybe.map (\game -> { game | pending = Nothing }) model.game

            else
                model.game
    }


post : String -> Model -> ( Model, List Effect )
post path model =
    ( { model | error = Nothing }, [ httpRequest "action" "POST" path Nothing model.token ] )


gameAction : String -> Model -> ( Model, List Effect )
gameAction action model =
    case model.game of
        Just game ->
            post ("/api/board/game/" ++ game.id ++ "/" ++ action) model

        Nothing ->
            ( model, [] )


logIn : Model -> ( Model, List Effect )
logIn model =
    let
        token =
            String.trim model.tokenTyped
    in
    if token == "" || model.loggingIn then
        ( model, [] )

    else
        ( { model | token = token, loggingIn = True, error = Nothing }
        , [ httpRequest "account" "GET" "/api/account" Nothing token ]
        )


loggedOut : Maybe String -> Model -> ( Model, List Effect )
loggedOut error model =
    let
        ( _, effects ) =
            closeAll model
    in
    ( { init
        | error = error
        , rated = model.rated
        , timeControl = model.timeControl
        , connectionCount = model.connectionCount
      }
    , effects
    )


{-| Starts a seek or a challenge: the connection that keeps it up, and the event stream
that says when the game starts.
-}
startWaiting : Int -> String -> { path : String, form : String } -> Model -> ( Model, List Effect )
startWaiting now description request model =
    let
        ( listening, events ) =
            case model.events of
                Just _ ->
                    ( model, [] )

                Nothing ->
                    connectEvents now model

        ( waiting, effects ) =
            waitOn now description request listening
    in
    ( waiting, events ++ effects )


waitOn : Int -> String -> { path : String, form : String } -> Model -> ( Model, List Effect )
waitOn now description { path, form } model =
    let
        ( connection, counted, effect ) =
            connect now { method = "POST", path = path, body = Just form } model
    in
    ( { counted
        | waiting = Just { description = description, connection = connection }
        , expecting = True
        , error = Nothing
      }
    , close (Maybe.map .connection counted.waiting) ++ [ effect ]
    )


findOpponent : Int -> Model -> ( Model, List Effect )
findOpponent now model =
    let
        time =
            chosenTime model
    in
    if canSeek time then
        startWaiting now
            ("Looking for an opponent, " ++ timeText time)
            { path = "/api/board/seek"
            , form =
                "rated="
                    ++ boolText model.rated
                    ++ "&time="
                    ++ String.fromInt time.minutes
                    ++ "&increment="
                    ++ String.fromInt time.increment
            }
            model

    else
        ( { model | error = Just "Lichess only finds random opponents for 10+0 or slower. Use these for challenges." }, [] )


sendChallenge : Int -> Model -> ( Model, List Effect )
sendChallenge now model =
    let
        name =
            String.filter (\c -> Char.isAlphaNum c || c == '_' || c == '-') model.challengeName

        time =
            chosenTime model
    in
    if name == "" then
        ( { model | error = Just "Type the username to challenge." }, [] )

    else
        startWaiting now
            ("Waiting for " ++ name ++ ", " ++ timeText time)
            { path = "/api/challenge/" ++ name
            , form =
                "rated="
                    ++ boolText model.rated
                    ++ "&clock.limit="
                    ++ String.fromInt (time.minutes * 60)
                    ++ "&clock.increment="
                    ++ String.fromInt time.increment
                    ++ "&keepAliveStream=true"
            }
            model


boolText : Bool -> String
boolText bool =
    if bool then
        "true"

    else
        "false"


playMove : Lichess.Chess.Move -> Game -> Model -> ( Model, List Effect )
playMove move game model =
    let
        uci =
            Lichess.Chess.toUci move
    in
    ( { model
        | game = Just { game | pending = Just uci, selected = Nothing, promoting = Nothing }
        , error = Nothing
      }
    , [ httpRequest "move" "POST" ("/api/board/game/" ++ game.id ++ "/move/" ++ uci) Nothing model.token ]
    )


pressSquare : Int -> Model -> ( Model, List Effect )
pressSquare square model =
    case model.game of
        Just game ->
            if not (myTurn model game) then
                ( model, [] )

            else
                let
                    target =
                        case game.selected of
                            Just from ->
                                if List.member square (Lichess.Chess.legalFrom from game.position) then
                                    Just from

                                else
                                    Nothing

                            Nothing ->
                                Nothing
                in
                case target of
                    Just from ->
                        if Lichess.Chess.isPromotion from square game.position then
                            ( { model | game = Just { game | promoting = Just { from = from, to = square } } }, [] )

                        else
                            playMove { from = from, to = square, promotion = Nothing } game model

                    Nothing ->
                        let
                            own =
                                Maybe.map .side (Lichess.Chess.pieceAt square game.position)
                                    == Just game.position.turn
                        in
                        ( { model
                            | game =
                                Just
                                    { game
                                        | selected =
                                            if own && game.selected /= Just square then
                                                Just square

                                            else
                                                Nothing
                                        , promoting = Nothing
                                    }
                          }
                        , []
                        )

        Nothing ->
            ( model, [] )



-- EVENTS (see App.Handlers)


{-| The window opened. `tick` opens the connections.
-}
onAppOpen : App.Event -> Model -> ( Model, OutMsg )
onAppOpen _ model =
    ( { model | retryAt = 0 }, TakeFocus )


{-| The window closed: a seek or a challenge ends, and nothing is listened to. A game
goes on at Lichess, and is shown again on opening.
-}
onAppClose : App.Event -> Model -> ( Model, OutMsg )
onAppClose _ model =
    closeAll model |> host


host : ( Model, List Effect ) -> ( Model, OutMsg )
host ( model, effects ) =
    case effects of
        [] ->
            ( model, NoOutMsg )

        _ ->
            ( model, Host effects )


millisOf : App.Event -> Int
millisOf event =
    Maybe.map Time.posixToMillis event.time |> Maybe.withDefault 0


{-| One of the app's elements was clicked.
-}
onClick : App.Event -> Lichess.Types.UiId -> Model -> ( Model, OutMsg )
onClick event id model =
    let
        now =
            millisOf event
    in
    case id of
        Lichess.Types.Panel ->
            ( model, NoOutMsg )

        Lichess.Types.TokenBox ->
            ( model, NoOutMsg )

        Lichess.Types.ChallengeBox ->
            ( model, NoOutMsg )

        Lichess.Types.LogIn ->
            host (logIn model)

        Lichess.Types.LogOut ->
            let
                ( model2, effects ) =
                    loggedOut Nothing model
            in
            ( model2, ClearTokenBox effects )

        Lichess.Types.ChooseTime index ->
            ( { model | timeControl = index, error = Nothing }, NoOutMsg )

        Lichess.Types.ToggleRated ->
            ( { model | rated = not model.rated }, NoOutMsg )

        Lichess.Types.FindOpponent ->
            host (findOpponent now model)

        Lichess.Types.SendChallenge ->
            host (sendChallenge now model)

        Lichess.Types.CancelWaiting ->
            host
                ( { model | waiting = Nothing, expecting = False }
                , close (Maybe.map .connection model.waiting)
                )

        Lichess.Types.AcceptChallenge challengeId ->
            host
                (post ("/api/challenge/" ++ challengeId ++ "/accept")
                    { model
                        | expecting = True
                        , challenges = List.filter (\c -> c.id /= challengeId) model.challenges
                    }
                )

        Lichess.Types.DeclineChallenge challengeId ->
            host
                (post ("/api/challenge/" ++ challengeId ++ "/decline")
                    { model | challenges = List.filter (\c -> c.id /= challengeId) model.challenges }
                )

        Lichess.Types.OpenGame gameId ->
            host (openGame now gameId model)

        Lichess.Types.Square square ->
            host (pressSquare square model)

        Lichess.Types.Promote kind ->
            case model.game of
                Just game ->
                    case game.promoting of
                        Just { from, to } ->
                            host (playMove { from = from, to = to, promotion = Just kind } game model)

                        Nothing ->
                            ( model, NoOutMsg )

                Nothing ->
                    ( model, NoOutMsg )

        Lichess.Types.CancelPromotion ->
            ( { model | game = Maybe.map (\game -> { game | promoting = Nothing, selected = Nothing }) model.game }
            , NoOutMsg
            )

        Lichess.Types.Resign ->
            case model.game of
                Just game ->
                    if game.confirmResign then
                        host (gameAction "resign" { model | game = Just { game | confirmResign = False } })

                    else
                        ( { model | game = Just { game | confirmResign = True } }, NoOutMsg )

                Nothing ->
                    ( model, NoOutMsg )

        Lichess.Types.CancelResign ->
            ( { model | game = Maybe.map (\game -> { game | confirmResign = False }) model.game }, NoOutMsg )

        Lichess.Types.Abort ->
            host (gameAction "abort" model)

        Lichess.Types.OfferDraw ->
            host (gameAction "draw/yes" model)

        Lichess.Types.DeclineDraw ->
            host (gameAction "draw/no" model)

        Lichess.Types.AcceptTakeback ->
            host (gameAction "takeback/yes" model)

        Lichess.Types.DeclineTakeback ->
            host (gameAction "takeback/no" model)

        Lichess.Types.ClaimWin ->
            host (gameAction "claim-victory" model)

        Lichess.Types.BackToLobby ->
            host
                ( { model | game = Nothing, error = Nothing }
                , close (Maybe.andThen .connection model.game)
                )


{-| Enter in a text box does what its button does.
-}
onKey : App.Event -> App.KeyPress -> Model -> ( Model, OutMsg )
onKey event { key, repeat } model =
    case key of
        Keyboard.Enter ->
            if repeat then
                ( model, NoOutMsg )

            else if event.uiState.focus == Just (UiId.Lichess Lichess.Types.TokenBox) then
                host (logIn model)

            else if event.uiState.focus == Just (UiId.Lichess Lichess.Types.ChallengeBox) then
                host (sendChallenge (millisOf event) model)

            else
                ( model, NoOutMsg )

        _ ->
            ( model, NoOutMsg )


{-| The text in a text box changed.
-}
onTextInput : App.Event -> Lichess.Types.UiId -> String -> Model -> ( Model, OutMsg )
onTextInput _ id text model =
    case id of
        Lichess.Types.TokenBox ->
            ( { model | tokenTyped = text }, NoOutMsg )

        Lichess.Types.ChallengeBox ->
            ( { model | challengeName = text }, NoOutMsg )

        _ ->
            ( model, NoOutMsg )



-- VIEW


squareSize : Int
squareSize =
    48


boardSize : Int
boardSize =
    8 * squareSize


panelWidth : Int
panelWidth =
    260


{-| How big the window can be: it is always the same.
-}
limits : App.Limits
limits =
    App.fixed (Coord.xy (boardSize + panelWidth + 22) (boardSize + 50))


{-| How the text boxes look (Main reads them to select text with the mouse).
-}
tokenStyle : TextInput.Style
tokenStyle =
    { font = App.sans, fontSize = App.bodySize, width = Units.ui (panelWidth - 8), masked = False }


challengeStyle : TextInput.Style
challengeStyle =
    { font = App.sans, fontSize = App.bodySize, width = Units.ui 140, masked = False }


view : UiId -> Coord Units.UiPixels -> Maybe Time.Posix -> Model -> Ui.Element UiId
view closeApp windowSize time model =
    let
        now =
            Maybe.map Time.posixToMillis time |> Maybe.withDefault 0
    in
    Ui.elWithId (UiId.Lichess Lichess.Types.Panel)
        { pad = Ui.noPadding, style = Ui.NoBorderOrFill }
        (App.smallWindow
            { title = "Lichess", close = closeApp, size = windowSize }
            (\_ ->
                Ui.row 10
                    [ boardView model
                    , case model.account of
                        Nothing ->
                            loginView model

                        Just account ->
                            case model.game of
                                Just game ->
                                    gameView now model game

                                Nothing ->
                                    lobbyView account model
                    ]
            )
        )


paragraph : Color -> String -> Ui.Element id
paragraph color string =
    Ui.customTextWrapped App.bodySize
        (Units.ui panelWidth)
        [ { text = string, color = color, font = App.sans, decorations = [], link = Nothing } ]


button : Lichess.Types.UiId -> String -> Ui.Element UiId
button id label =
    Ui.button { id = UiId.Lichess id, pad = Ui.padXY 8 3 } (Ui.text label)


errorView : Model -> Ui.Element id
errorView model =
    case model.error of
        Just error ->
            paragraph Color.errorColor error

        Nothing ->
            Ui.empty


loginView : Model -> Ui.Element UiId
loginView model =
    Ui.column 8
        [ paragraph Color.textColor "Log in with a personal access token."
        , paragraph Color.dimTextColor "On your phone or another computer, open"
        , paragraph Color.textColor "lichess.org/account/oauth/token"
        , paragraph Color.dimTextColor "Make a new token with \"Play games with the board API\" and \"Create, accept, decline challenges\" ticked, and type it here."
        , Ui.textInput { id = UiId.Lichess Lichess.Types.TokenBox, style = tokenStyle, isValid = True }
        , if model.loggingIn then
            paragraph Color.dimTextColor "Logging in..."

          else
            button Lichess.Types.LogIn "Log in"
        , errorView model
        ]


lobbyView : Lichess.Api.Account -> Model -> Ui.Element UiId
lobbyView account model =
    let
        timeButton index time =
            Ui.selectableButton { id = UiId.Lichess (Lichess.Types.ChooseTime index), pad = Ui.padXY 6 3 }
                (index == model.timeControl)
                (Ui.text (timeText time))

        times =
            List.indexedMap timeButton timeControls
    in
    Ui.column 6
        [ Ui.leftAndRight (Units.ui panelWidth) (Ui.text account.username) (button Lichess.Types.LogOut "Log out")
        , Ui.row 4 (List.take 4 times)
        , Ui.row 4 (List.drop 4 times)
        , button Lichess.Types.ToggleRated
            (if model.rated then
                "Rated game"

             else
                "Casual game"
            )
        , case model.waiting of
            Just waiting ->
                Ui.column 4
                    [ paragraph Color.textColor (waiting.description ++ "...")
                    , button Lichess.Types.CancelWaiting "Cancel"
                    ]

            Nothing ->
                Ui.column 6
                    [ button Lichess.Types.FindOpponent "Find an opponent"
                    , paragraph Color.dimTextColor "Or challenge someone by username:"
                    , Ui.row 6
                        [ Ui.textInput
                            { id = UiId.Lichess Lichess.Types.ChallengeBox, style = challengeStyle, isValid = True }
                        , button Lichess.Types.SendChallenge "Challenge"
                        ]
                    ]
        , Ui.column 4 (List.map challengeView (List.take 2 model.challenges))
        , Ui.column 4 (List.map ongoingView (List.take 3 model.games))
        , if model.events == Nothing then
            paragraph Color.dimTextColor "Not connected to Lichess yet."

          else
            Ui.empty
        , errorView model
        ]


challengeView : Lichess.Api.Challenge -> Ui.Element UiId
challengeView challenge =
    let
        playable =
            challenge.board && (challenge.variant == "standard" || challenge.variant == "fromPosition")

        rating =
            case challenge.rating of
                Just value ->
                    " (" ++ String.fromInt value ++ ")"

                Nothing ->
                    ""

        kind =
            if challenge.rated then
                " rated"

            else
                " casual"
    in
    Ui.column 2
        [ paragraph Color.textColor (challenge.challenger ++ rating ++ " challenges you: " ++ challenge.time ++ kind)
        , Ui.row 6
            [ if playable then
                button (Lichess.Types.AcceptChallenge challenge.id) "Accept"

              else
                Ui.colorText Color.dimTextColor "Can't be played here"
            , button (Lichess.Types.DeclineChallenge challenge.id) "Decline"
            ]
        ]


ongoingView : Lichess.Api.GameSummary -> Ui.Element UiId
ongoingView game =
    Ui.leftAndRight (Units.ui panelWidth)
        (Ui.text
            ("vs "
                ++ game.opponent
                ++ (if game.isMyTurn then
                        ", your turn"

                    else
                        ""
                   )
            )
        )
        (button (Lichess.Types.OpenGame game.id) "Open")


clockText : Int -> String
clockText ms =
    let
        seconds =
            max 0 ms // 1000

        two n =
            String.padLeft 2 '0' (String.fromInt n)
    in
    if seconds >= 24 * 60 * 60 then
        "-:--"

    else if seconds >= 3600 then
        String.fromInt (seconds // 3600) ++ ":" ++ two (modBy 60 (seconds // 60)) ++ ":" ++ two (modBy 60 seconds)

    else
        String.fromInt (seconds // 60) ++ ":" ++ two (modBy 60 seconds)


{-| Milliseconds left on a side's clock now. The clocks start once both have moved.
-}
clockLeft : Int -> Game -> Lichess.Chess.Side -> Int
clockLeft now game side =
    case game.state of
        Just state ->
            let
                left =
                    case side of
                        Lichess.Chess.White ->
                            state.wtime

                        Lichess.Chess.Black ->
                            state.btime
            in
            if state.status == "started" && List.length (moveList state.moves) >= 2 && game.position.turn == side then
                left - max 0 (now - game.stateAt)

            else
                left

        Nothing ->
            0


playerView : Int -> Game -> Lichess.Chess.Side -> Ui.Element id
playerView now game side =
    case game.full of
        Just full ->
            let
                player =
                    case side of
                        Lichess.Chess.White ->
                            full.white

                        Lichess.Chess.Black ->
                            full.black

                rating =
                    case player.rating of
                        Just value ->
                            " (" ++ String.fromInt value ++ ")"

                        Nothing ->
                            ""
            in
            Ui.column 0
                [ Ui.text (player.name ++ rating)
                , Ui.bigText (clockText (clockLeft now game side))
                ]

        Nothing ->
            Ui.empty


statusText : Model -> Game -> String
statusText model game =
    case ( game.full, game.state ) of
        ( Just full, Just state ) ->
            let
                winner =
                    case state.winner of
                        Just "white" ->
                            if mySide model game == Lichess.Chess.White then
                                "You won"

                            else
                                "You lost"

                        Just "black" ->
                            if mySide model game == Lichess.Chess.Black then
                                "You won"

                            else
                                "You lost"

                        _ ->
                            "Game over"
            in
            if full.variant /= "standard" && full.variant /= "fromPosition" then
                "Only standard chess can be played here."

            else
                case state.status of
                    "created" ->
                        "Waiting to start"

                    "started" ->
                        if game.position.turn == mySide model game then
                            "Your turn"

                        else
                            "Their turn"

                    "mate" ->
                        winner ++ " by checkmate"

                    "resign" ->
                        winner ++ " by resignation"

                    "outoftime" ->
                        winner ++ " on time"

                    "timeout" ->
                        winner ++ ": a player left"

                    "draw" ->
                        "A draw"

                    "stalemate" ->
                        "A draw by stalemate"

                    "aborted" ->
                        "The game was aborted"

                    _ ->
                        winner

        _ ->
            "Loading the game..."


gameView : Int -> Model -> Game -> Ui.Element UiId
gameView now model game =
    let
        side =
            mySide model game
    in
    Ui.column 8
        [ playerView now game (Lichess.Chess.other side)
        , paragraph Color.textColor (statusText model game)
        , playerView now game side
        , gameButtons now model game
        , errorView model
        , button Lichess.Types.BackToLobby "Lobby"
        ]


gameButtons : Int -> Model -> Game -> Ui.Element UiId
gameButtons now model game =
    case game.state of
        Just state ->
            if state.status /= "started" then
                Ui.empty

            else if game.promoting /= Nothing then
                Ui.column 4
                    [ Ui.text "Promote to:"
                    , Ui.row 4
                        [ button (Lichess.Types.Promote Lichess.Chess.Queen) "Queen"
                        , button (Lichess.Types.Promote Lichess.Chess.Knight) "Knight"
                        ]
                    , Ui.row 4
                        [ button (Lichess.Types.Promote Lichess.Chess.Rook) "Rook"
                        , button (Lichess.Types.Promote Lichess.Chess.Bishop) "Bishop"
                        ]
                    , button Lichess.Types.CancelPromotion "Cancel"
                    ]

            else
                let
                    ( theyOfferDraw, theyWantTakeback ) =
                        case mySide model game of
                            Lichess.Chess.White ->
                                ( state.bdraw, state.btakeback )

                            Lichess.Chess.Black ->
                                ( state.wdraw, state.wtakeback )
                in
                Ui.column 6
                    [ if theyOfferDraw then
                        Ui.column 4
                            [ paragraph Color.textColor "They offer a draw."
                            , Ui.row 4
                                [ button Lichess.Types.OfferDraw "Accept"
                                , button Lichess.Types.DeclineDraw "Decline"
                                ]
                            ]

                      else
                        Ui.empty
                    , if theyWantTakeback then
                        Ui.column 4
                            [ paragraph Color.textColor "They ask to take a move back."
                            , Ui.row 4
                                [ button Lichess.Types.AcceptTakeback "Accept"
                                , button Lichess.Types.DeclineTakeback "Decline"
                                ]
                            ]

                      else
                        Ui.empty
                    , case game.gone of
                        Just { at, claimAfter } ->
                            let
                                wait =
                                    claimAfter - (now - at) // 1000
                            in
                            if wait > 0 then
                                paragraph Color.dimTextColor ("They left. You can claim the win in " ++ String.fromInt wait ++ " s.")

                            else
                                button Lichess.Types.ClaimWin "Claim the win"

                        Nothing ->
                            Ui.empty
                    , if game.confirmResign then
                        Ui.row 4
                            [ button Lichess.Types.Resign "Yes, resign"
                            , button Lichess.Types.CancelResign "No"
                            ]

                      else if List.length (moveList state.moves) < 2 then
                        button Lichess.Types.Abort "Abort"

                      else
                        Ui.row 4
                            [ button Lichess.Types.OfferDraw "Offer draw"
                            , button Lichess.Types.Resign "Resign"
                            ]
                    ]

        Nothing ->
            Ui.empty


boardView : Model -> Ui.Element UiId
boardView model =
    let
        ( position, side ) =
            case model.game of
                Just game ->
                    ( case game.pending of
                        Just uci ->
                            Lichess.Chess.applyUci uci game.position

                        Nothing ->
                            game.position
                    , mySide model game
                    )

                Nothing ->
                    ( Lichess.Chess.start, Lichess.Chess.White )

        selected =
            Maybe.andThen .selected model.game

        targets =
            case ( model.game, selected ) of
                ( Just game, Just from ) ->
                    Lichess.Chess.legalFrom from game.position

                _ ->
                    []

        lastMove =
            case model.game of
                Just game ->
                    case game.pending of
                        Just uci ->
                            uciSquares uci

                        Nothing ->
                            case game.state of
                                Just state ->
                                    List.reverse (moveList state.moves)
                                        |> List.head
                                        |> Maybe.map uciSquares
                                        |> Maybe.withDefault []

                                Nothing ->
                                    []

                Nothing ->
                    []

        -- The squares of each row from the top, the player's own side at the bottom.
        rows =
            case side of
                Lichess.Chess.White ->
                    List.map (\rank -> List.map (\file -> rank * 8 + file) (List.range 0 7)) (List.reverse (List.range 0 7))

                Lichess.Chess.Black ->
                    List.map (\rank -> List.map (\file -> rank * 8 + file) (List.reverse (List.range 0 7))) (List.range 0 7)
    in
    Ui.column 0
        (List.map
            (\squares ->
                Ui.row 0
                    (List.map
                        (\square ->
                            squareView
                                { square = square
                                , piece = Lichess.Chess.pieceAt square position
                                , marked = selected == Just square || List.member square lastMove
                                , target = List.member square targets
                                }
                        )
                        squares
                    )
            )
            rows
        )


uciSquares : String -> List Int
uciSquares uci =
    List.filterMap Lichess.Chess.squareFromName [ String.slice 0 2 uci, String.slice 2 4 uci ]


squareView : { square : Int, piece : Maybe Lichess.Chess.Piece, marked : Bool, target : Bool } -> Ui.Element UiId
squareView { square, piece, marked, target } =
    let
        dark =
            modBy 2 (square // 8 + modBy 8 square) == 0

        color =
            case ( marked, dark ) of
                ( True, True ) ->
                    Color.chessDarkMarkedColor

                ( True, False ) ->
                    Color.chessLightMarkedColor

                ( False, True ) ->
                    Color.chessDarkColor

                ( False, False ) ->
                    Color.chessLightColor

        size =
            Coord.xy squareSize squareSize

        background =
            Sprite.rectangle color { topLeft = Coord.origin, bottomRight = size } Coord.origin size

        pieceTriangles =
            case piece of
                Just { side, kind } ->
                    let
                        ( fill, line ) =
                            pieceSprites kind

                        fillColor =
                            case side of
                                Lichess.Chess.White ->
                                    Color.chessWhitePieceColor

                                Lichess.Chess.Black ->
                                    Color.chessBlackPieceColor
                    in
                    Sprite.wholeSprite fillColor fill Coord.origin
                        ++ Sprite.wholeSprite Color.black line Coord.origin

                Nothing ->
                    []

        dot =
            if target then
                Sprite.circle Color.chessTargetColor 1 ( toFloat squareSize / 2, toFloat squareSize / 2 ) 7

            else
                []
    in
    Ui.elWithId (UiId.Lichess (Lichess.Types.Square square))
        { pad = Ui.noPadding, style = Ui.NoBorderOrFill }
        (Ui.triangles { size = size, triangles = background ++ pieceTriangles ++ dot })


pieceSprites : Lichess.Chess.PieceKind -> ( Sprites.Name, Sprites.Name )
pieceSprites kind =
    case kind of
        Lichess.Chess.Pawn ->
            ( Sprites.ChessPawnFill, Sprites.ChessPawnLine )

        Lichess.Chess.Knight ->
            ( Sprites.ChessKnightFill, Sprites.ChessKnightLine )

        Lichess.Chess.Bishop ->
            ( Sprites.ChessBishopFill, Sprites.ChessBishopLine )

        Lichess.Chess.Rook ->
            ( Sprites.ChessRookFill, Sprites.ChessRookLine )

        Lichess.Chess.Queen ->
            ( Sprites.ChessQueenFill, Sprites.ChessQueenLine )

        Lichess.Chess.King ->
            ( Sprites.ChessKingFill, Sprites.ChessKingLine )
