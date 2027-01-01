module Chess exposing
    ( Connection
    , Game
    , Model
    , OutMsg(..)
    , Waiting
    , audio
    , challengeStyle
    , computerMoved
    , dragBy
    , httpResponse
    , init
    , mouseDown
    , mouseUp
    , onAppClose
    , onAppOpen
    , onClick
    , onFrame
    , onKey
    , onSlide
    , onTextInput
    , shownMove
    , shownMoveSpan
    , tick
    , tlsClosed
    , tlsData
    , tlsOpened
    , tokenStyle
    , view
    , windowSizes
    )

{-| Play chess: against the computer (Chess.Computer), which needs no account or network, or
on lichess.org against other people, with Lichess's Board API
(https://lichess.org/api#tag/Board).

**Logging in.** There is no web browser to sign in with, so the user makes a personal
access token on another device and types it here. It is kept in the Model, as it is.

**Connections.** Single requests (a move, resigning) go through Effect.Http. What Lichess
streams (what happens to the account, what happens in the game, and a seek or challenge,
which lasts as long as its connection) is read from TLS connections of our own
(Chess.Stream). They are only open while the app's window is, and `tick` opens them
again when one is lost: Lichess sends something every few seconds, so a silent one is
lost, such as after the computer was restarted.

Lichess only lets the Board API seek a random opponent for rapid and classical games.
Blitz is for challenging someone by name.

-}

import App
import Audio exposing (Audio)
import Bytes exposing (Bytes)
import Bytes.Encode
import Chess.Api
import Chess.Board
import Chess.Computer
import Chess.GameId
import Chess.History
import Chess.Rules
import Chess.Sounds
import Chess.Stream
import Chess.Types
import Color
import Coord exposing (Coord)
import Duration
import Effect exposing (Effect)
import Email.Imap
import Keyboard
import Layout
import Nonempty exposing (Nonempty(..))
import TextInput
import Time
import Ui
import UiId exposing (UiId)
import Units


{-| A streamed request.
-}
type alias Connection =
    { id : Effect.TlsId
    , -- Sent once the connection is open.
      request : String
    , response : Chess.Stream.Stream
    , -- When something last came (ms). Nothing until the first tick after opening.
      heardAt : Maybe Int
    }


{-| A seek or a challenge that is waiting for the other player.
-}
type alias Waiting =
    { description : String, connection : Connection }


type alias Game =
    { id : Chess.GameId.GameId
    , connection : Maybe Connection
    , full : Maybe Chess.Api.GameFull
    , state : Maybe Chess.Api.GameState
    , -- When `state` came (ms), for counting the clocks down.
      stateAt : Int
    , position : Chess.Rules.Position
    , -- The moves in `state`.
      plays : List Chess.History.Play
    , -- The square of the piece picked up.
      selected : Maybe Int
    , -- A pawn move waiting for the choice of the new piece.
      promoting : Maybe { from : Int, to : Int }
    , sounds : Chess.Sounds.Model
    , -- A move sent that Lichess hasn't told back yet.
      pending : Maybe String
    , -- Our next move, chosen before it is our turn.
      premove : Maybe Chess.Rules.Move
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
      account : Maybe Chess.Api.Account
    , loggingIn : Bool
    , challengeName : String
    , timeControl : Int
    , rated : Bool
    , games : List Chess.Api.GameSummary
    , challenges : List Chess.Api.Challenge
    , events : Maybe Connection
    , waiting : Maybe Waiting
    , -- A game we asked for is to be shown when it starts.
      expecting : Bool
    , game : Maybe Game
    , -- The game against the computer, or what the next one will be like. A game on Lichess is
      -- shown over it, and its clock stops while it isn't shown.
      computer : Chess.Computer.Model
    , -- The piece the mouse holds, in the game shown.
      drag : Maybe Chess.Board.Drag
    , -- Going back through the moves of the game shown.
      browsing : Maybe Chess.History.Browsing
    , error : Maybe String
    , connectionCount : Int
    , -- No connection is opened before this (ms).
      retryAt : Int
    }


{-| What the app asks of the OS. Main does what each one says (`chessApp`).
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
    , computer = Chess.Computer.init
    , drag = Nothing
    , browsing = Nothing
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
            Effect.TlsId ("chess-" ++ String.fromInt now ++ "-" ++ String.fromInt model.connectionCount)
    in
    ( { id = id
      , request = Chess.Stream.request { method = method, path = path, token = model.token, body = body }
      , response = Chess.Stream.init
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
                    connect
                        now
                        { method = "GET"
                        , path = "/api/board/game/stream/" ++ Chess.GameId.toString game.id
                        , body = Nothing
                        }
                        model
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
        , game = Maybe.map (\game -> { game | connection = Nothing, premove = Nothing }) model.game
      }
    , close model.events
        ++ close (Maybe.map .connection model.waiting)
        ++ close (Maybe.andThen .connection model.game)
    )


waitingId : Model -> Maybe Effect.TlsId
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


{-| Once a second, also while the window is closed: what `onFrame` does, forgets the sounds
that have ended, drops the connections that have gone silent, and opens those that should be
open.
-}
tick : Bool -> Int -> Model -> ( Model, List Effect )
tick appOpen now model =
    let
        ( played, playedEffects ) =
            playComputer appOpen now model

        computer =
            played.computer
    in
    { played
        | game = Maybe.map (forgetSounds now) played.game
        , computer = { computer | game = Maybe.map (forgetSounds now) computer.game }
    }
        |> tickConnections appOpen now
        |> Tuple.mapSecond (\effects -> playedEffects ++ effects)


forgetSounds : Int -> { game | sounds : Chess.Sounds.Model } -> { game | sounds : Chess.Sounds.Model }
forgetSounds now game =
    { game | sounds = Chess.Sounds.forgetEnded now game.sounds }


{-| Every frame while the window is open, for what depends on the time: the clocks of the game
against the computer, and its moves, which wait until it has thought long enough.
-}
onFrame : Int -> Model -> ( Model, List Effect )
onFrame now model =
    playComputer True now model


playComputer : Bool -> Int -> Model -> ( Model, List Effect )
playComputer appOpen now model =
    let
        ( computer, effects ) =
            Chess.Computer.tick (appOpen && model.game == Nothing) now model.computer
    in
    ( { model
        | computer = computer
        , browsing =
            -- Forgotten once its move was taken back or another game is shown.
            if browsed model == Nothing then
                Nothing

            else
                model.browsing
      }
    , effects
    )


{-| What should be playing while the window is open.
-}
audio : App.AppAudio Model
audio =
    App.AppAudio soundNow


soundNow : Model -> Audio
soundNow model =
    case ( model.game, model.computer.game ) of
        ( Just game, _ ) ->
            Chess.Sounds.audio game.sounds

        ( Nothing, Just game ) ->
            Chess.Sounds.audio game.sounds

        ( Nothing, Nothing ) ->
            Audio.silence


tickConnections : Bool -> Int -> Model -> ( Model, List Effect )
tickConnections appOpen now model =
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
                        ( Nothing
                        , [ Effect.TlsClose current.connection.id ]
                        , Just "Lost the connection while waiting."
                        )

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


tlsOpened : Effect.TlsId -> Model -> ( Model, List Effect )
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


tlsData : Int -> Effect.TlsId -> Bytes -> Model -> ( Model, List Effect )
tlsData now id bytes model =
    let
        receive : Connection -> ( Connection, List String )
        receive connection =
            let
                ( response, lines ) =
                    Chess.Stream.feed (Email.Imap.bytesToString bytes) connection.response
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
                                playPremove now (List.foldl (gotGameLine now) game2 lines) model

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


tlsClosed : Int -> Effect.TlsId -> String -> Model -> ( Model, List Effect )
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
                                (Chess.Stream.finish response
                                    |> Maybe.andThen Chess.Api.errorText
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


newGame : Chess.GameId.GameId -> Game
newGame id =
    { id = id
    , connection = Nothing
    , full = Nothing
    , state = Nothing
    , stateAt = 0
    , position = Chess.Rules.start
    , plays = []
    , selected = Nothing
    , promoting = Nothing
    , sounds = Chess.Sounds.init
    , pending = Nothing
    , premove = Nothing
    , gone = Nothing
    , confirmResign = False
    }


openGame : Int -> Chess.GameId.GameId -> Model -> ( Model, List Effect )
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
    case Chess.Api.event line of
        Just (Chess.Api.GameStart summary) ->
            gotGameStart now
                summary
                { model
                    | games = List.filter (\game -> game.id /= summary.id) model.games ++ [ summary ]
                    , challenges = List.filter (\challenge -> challenge.id /= summary.id) model.challenges
                }

        Just (Chess.Api.GameFinish id) ->
            ( { model | games = List.filter (\game -> game.id /= id) model.games }, [] )

        Just (Chess.Api.ChallengeCame challenge) ->
            if Just challenge.challengerId == Maybe.map .id model.account then
                ( model, [] )

            else
                ( { model | challenges = List.filter (\c -> c.id /= challenge.id) model.challenges ++ [ challenge ] }
                , []
                )

        Just (Chess.Api.ChallengeCanceled id) ->
            ( { model | challenges = List.filter (\c -> c.id /= id) model.challenges }, [] )

        Just (Chess.Api.ChallengeDeclined { id }) ->
            ( { model | challenges = List.filter (\c -> c.id /= id) model.challenges }, [] )

        Just Chess.Api.OtherEvent ->
            ( model, [] )

        Nothing ->
            ( model, [] )


{-| Shows a game that started, if it is the one asked for or nothing else is shown.
-}
gotGameStart : Int -> Chess.Api.GameSummary -> Model -> ( Model, List Effect )
gotGameStart now summary model =
    let
        current =
            Maybe.map .id model.game == Just summary.id

        wanted =
            model.expecting
                || (model.game
                        == Nothing
                        && not (Chess.Computer.isShown model.computer)
                        && summary.speed
                        /= "correspondence"
                   )
    in
    if not current && wanted then
        openGame now summary.id model

    else
        ( model, [] )


gotWaitingLine : String -> Model -> ( Model, List Effect )
gotWaitingLine line model =
    case Chess.Api.waitingEvent line of
        Chess.Api.WaitingDone done ->
            if done == "accepted" then
                ( model, [] )

            else
                ( { model | expecting = False, error = Just ("The challenge was " ++ done ++ ".") }, [] )

        Chess.Api.WaitingError error ->
            ( { model | error = Just error }, [] )

        Chess.Api.OtherWaitingEvent ->
            ( model, [] )


gotGameLine : Int -> String -> Game -> Game
gotGameLine now line game =
    case Chess.Api.gameEvent line of
        Just (Chess.Api.Full full) ->
            gotState now full.state { game | full = Just full }

        Just (Chess.Api.State state) ->
            gotState now state game

        Just (Chess.Api.OpponentGone { gone, claimWinInSeconds }) ->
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

        Just Chess.Api.OtherGameEvent ->
            game

        Nothing ->
            game


moveList : String -> List String
moveList moves =
    String.words moves


{-| The position a game started from.
-}
startOf : Game -> Chess.Rules.Position
startOf game =
    case game.full of
        Just full ->
            if full.initialFen == "startpos" then
                Chess.Rules.start

            else
                Chess.Rules.fromFen full.initialFen |> Maybe.withDefault Chess.Rules.start

        Nothing ->
            Chess.Rules.start


gotState : Int -> Chess.Api.GameState -> Game -> Game
gotState now state game =
    let
        plays =
            Chess.History.plays (startOf game) (moveList state.moves)

        position =
            List.head (List.reverse plays) |> Maybe.map .after |> Maybe.withDefault (startOf game)

        movesBefore =
            Maybe.withDefault "" (Maybe.map .moves game.state)

        -- Not so after a move was taken back: what was chosen before no longer fits.
        goesOn =
            String.startsWith movesBefore state.moves

        stillThere square =
            goesOn && Chess.Board.stillThere (shownPosition game) position square

        moves =
            List.length plays

        -- Ours was heard when it was made.
        movesHeard =
            List.length (moveList movesBefore)
                + (if game.pending == Nothing then
                    0

                   else
                    1
                  )

        after =
            { game | state = Just state }

        sound =
            if game.state == Nothing then
                -- A game that was under way already is shown silently.
                if moves <= 1 && running after then
                    Just Chess.Sounds.Started

                else
                    Nothing

            else if running game && not (running after) then
                Just Chess.Sounds.Ended

            else if running after && moves > movesHeard then
                Just (Chess.Sounds.ofMove { before = shownPosition game, after = position, isOver = False })

            else
                Nothing
    in
    { game
        | state = Just state
        , stateAt = now
        , position = position
        , plays = plays
        , pending =
            if movesBefore == state.moves then
                game.pending

            else
                Nothing
        , -- We may be choosing a premove when they move.
          selected = Chess.Board.keepIf stillThere game.selected
        , promoting = Chess.Board.keepIf (\{ from } -> stillThere from) game.promoting
        , premove = Chess.Board.keepIf (\_ -> goesOn && state.status == "started") game.premove
        , confirmResign = game.confirmResign && state.status == "started"
        , sounds =
            case sound of
                Just new ->
                    Chess.Sounds.play now new game.sounds

                Nothing ->
                    game.sounds
    }


{-| Which side we play.
-}
mySide : Model -> Game -> Chess.Rules.Side
mySide model game =
    case ( game.full, model.account ) of
        ( Just full, Just account ) ->
            if full.black.id == account.id then
                Chess.Rules.Black

            else
                Chess.Rules.White

        _ ->
            Chess.Rules.White


{-| Whether the pieces can be moved, now or as a premove: a running game, with the usual rules.
-}
isPlayable : Game -> Bool
isPlayable game =
    case ( game.full, game.state ) of
        ( Just full, Just state ) ->
            state.status == "started" && (full.variant == "standard" || full.variant == "fromPosition")

        _ ->
            False


{-| The position with the move that is on its way to Lichess, so it is the other side's turn
in it.
-}
shownPosition : Game -> Chess.Rules.Position
shownPosition game =
    case game.pending of
        Just uci ->
            Chess.Rules.applyUci uci game.position

        Nothing ->
            game.position



-- REQUESTS


httpRequest : String -> String -> String -> Maybe String -> String -> Effect
httpRequest tag method path form token =
    Effect.Http
        { id = "chess_" ++ tag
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
        , maxBytes = Nothing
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
                    case ( ok, Chess.Api.account text ) of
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
                    (Chess.Api.errorText text
                        |> Maybe.withDefault ("Lichess refused (HTTP " ++ String.fromInt response.status ++ ").")
                    )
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
                Maybe.map
                    (\game -> { game | pending = Nothing, selected = Nothing, promoting = Nothing, premove = Nothing })
                    model.game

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
            post ("/api/board/game/" ++ Chess.GameId.toString game.id ++ "/" ++ action) model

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
        , computer = model.computer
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
        ( { model | error = Just "Lichess only finds random opponents for 10+0 or slower. Use these for challenges." }
        , []
        )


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


playMove : Int -> Chess.Rules.Move -> Game -> Model -> ( Model, List Effect )
playMove now move game model =
    let
        uci =
            Chess.Rules.toUci move

        before =
            shownPosition game

        sound =
            Chess.Sounds.ofMove
                { before = before, after = Chess.Rules.applyUci uci before, isOver = False }
    in
    ( { model
        | game = Just { game | pending = Just uci, sounds = Chess.Sounds.play now sound game.sounds }
        , error = Nothing
      }
    , [ httpRequest
            "move"
            "POST"
            ("/api/board/game/" ++ Chess.GameId.toString game.id ++ "/move/" ++ uci)
            Nothing
            model.token
      ]
    )


{-| Our move: sent if it is our turn (and it is legal, which a premove may not be), or else
kept as a premove.
-}
chooseMove : Int -> Chess.Rules.Move -> Game -> Model -> ( Model, List Effect )
chooseMove now move game model =
    let
        putBack =
            { game | selected = Nothing, promoting = Nothing, premove = Nothing }

        position =
            shownPosition game
    in
    if not (isPlayable game) then
        ( { model | game = Just putBack }, [] )

    else if position.turn /= mySide model game then
        ( { model | game = Just { putBack | premove = Just move } }, [] )

    else if Chess.Rules.isLegal move position then
        playMove now move putBack model

    else
        ( { model | game = Just putBack }, [] )


{-| Sends the premove once it is our turn.
-}
playPremove : Int -> Game -> Model -> ( Model, List Effect )
playPremove now game model =
    case game.premove of
        Just premove ->
            chooseMove now premove game model

        Nothing ->
            ( { model | game = Just game }, [] )


{-| What a press on a square, or letting go of a piece, does in the game on Lichess.
-}
onBoard :
    Int
    -> ({ selected : Maybe Int, position : Chess.Rules.Position, side : Chess.Rules.Side } -> Chess.Board.Press)
    -> Model
    -> ( Model, List Effect )
onBoard now toPress model =
    case model.game of
        Just game ->
            if not (isPlayable game) then
                ( model, [] )

            else
                case toPress { selected = game.selected, position = shownPosition game, side = mySide model game } of
                    Chess.Board.Hold selected ->
                        ( { model | game = Just { game | selected = selected, promoting = Nothing, premove = Nothing } }
                        , []
                        )

                    Chess.Board.AskPromotion promoting ->
                        ( { model | game = Just { game | promoting = Just promoting } }, [] )

                    Chess.Board.Play move ->
                        chooseMove now move game model

        Nothing ->
            ( model, [] )


pressSquare : Int -> Int -> Model -> ( Model, List Effect )
pressSquare now square model =
    case model.game of
        Just _ ->
            onBoard now (\held -> Chess.Board.press held square) model

        Nothing ->
            inComputer model (Chess.Computer.pressSquare now square model.computer)


{-| Lets go of the piece picked up: Nothing is beside the board.
-}
dropPiece : Int -> Maybe Int -> Model -> ( Model, List Effect )
dropPiece now target model =
    case model.game of
        Just _ ->
            onBoard now (\held -> Chess.Board.drop held target) model

        Nothing ->
            inComputer model (Chess.Computer.dropPiece now target model.computer)


inComputer : Model -> ( Chess.Computer.Model, List Effect ) -> ( Model, List Effect )
inComputer model ( computer, effects ) =
    ( { model | computer = computer }, effects )


{-| The square of the piece picked up, in the game shown.
-}
selectedSquare : Model -> Maybe Int
selectedSquare model =
    case model.game of
        Just game ->
            game.selected

        Nothing ->
            Maybe.andThen .selected model.computer.game


{-| The side at the bottom of the board shown.
-}
sideShown : Model -> Chess.Rules.Side
sideShown model =
    case model.game of
        Just game ->
            mySide model game

        Nothing ->
            Chess.Computer.sideShown model.computer



-- GOING BACK THROUGH THE MOVES


{-| The moves of the game shown.
-}
history : Model -> Maybe Chess.History.History
history model =
    case model.game of
        Just game ->
            Just { id = game.id, start = startOf game, plays = game.plays }

        Nothing ->
            Chess.Computer.history model.computer


{-| The board as it was, if that is what is shown.
-}
browsed : Model -> Maybe { position : Chess.Rules.Position, lastMove : Maybe String }
browsed model =
    Maybe.andThen
        (\played ->
            Maybe.map (\moves -> Chess.History.at moves played) (Chess.History.shownMoves model.browsing played)
        )
        (history model)


{-| This many moves further, or back if it is negative.
-}
browse : Int -> Model -> Model
browse by model =
    { model | browsing = Maybe.andThen (Chess.History.step by model.browsing) (history model) }


{-| How the board is laid out in a window of this size.
-}
boardLayout : Coord Units.UiPixels -> Model -> Chess.Board.Layout
boardLayout windowSize model =
    Chess.Board.layoutIn
        { wraps = model.game == Nothing && Chess.Computer.wrapsShown model.computer }
        windowSize



-- DRAGGING A PIECE


{-| The mouse pressed a square, `within` it: its click has been handled already, and
`before` is the model from before that. If it picked up a piece, the mouse holds it.
`windowSize` is the app window's.
-}
mouseDown :
    { before : Model, square : Int, copy : Int, within : Coord Units.UiPixels, windowSize : Coord Units.UiPixels }
    -> Model
    -> Model
mouseDown { before, square, copy, within, windowSize } model =
    { model
        | drag =
            if selectedSquare model == Just square && browsed before == Nothing then
                Just
                    (Chess.Board.grab
                        { side = sideShown model
                        , square = square
                        , copy = copy
                        , again = selectedSquare before == Just square
                        , within = within
                        , layout = boardLayout windowSize model
                        }
                    )

            else
                Nothing
    }


dragBy : Coord Units.UiPixels -> Model -> Model
dragBy by model =
    { model | drag = Maybe.map (Chess.Board.moveBy by) model.drag }


{-| The mouse button went up. A piece that was dragged is dropped; one that was only clicked
stays picked up, or is put back if it already was.
-}
mouseUp : Int -> Model -> ( Model, List Effect )
mouseUp now model =
    case model.drag of
        Just drag ->
            let
                released =
                    { model | drag = Nothing }

                target =
                    if drag.moved then
                        Chess.Board.squareUnder (sideShown model) drag

                    else
                        Just drag.from
            in
            if target == Just drag.from && not drag.again then
                ( released, [] )

            else if selectedSquare model == Just drag.from then
                dropPiece now target released

            else
                -- It was taken meanwhile.
                ( released, [] )

        Nothing ->
            ( model, [] )



-- EVENTS (see App.Handlers)


{-| The computer's move, from the worker that looked for it (Workers.WorkOutChessMove).
-}
computerMoved : Chess.Computer.JobId -> Maybe Chess.Rules.Move -> Model -> Model
computerMoved job move model =
    { model | computer = Chess.Computer.answered job move model.computer }


withComputer : Model -> ( Chess.Computer.Model, List Effect ) -> ( Model, OutMsg )
withComputer model result =
    host (inComputer model result)


{-| The window opened. `tick` opens the connections.
-}
onAppOpen : App.Event Chess.Types.UiId -> Model -> ( Model, OutMsg )
onAppOpen _ model =
    ( { model | retryAt = 0 }, TakeFocus )


{-| The window closed: a seek or a challenge ends, and nothing is listened to. A game
goes on at Lichess, and is shown again on opening.
-}
onAppClose : App.Event Chess.Types.UiId -> Model -> ( Model, OutMsg )
onAppClose _ model =
    closeAll model |> host


host : ( Model, List Effect ) -> ( Model, OutMsg )
host ( model, effects ) =
    case effects of
        [] ->
            ( model, NoOutMsg )

        _ ->
            ( model, Host effects )


millisOf : App.Event Chess.Types.UiId -> Int
millisOf event =
    Maybe.map Time.posixToMillis event.time |> Maybe.withDefault 0


{-| One of the app's elements was clicked.
-}
onClick : App.Event Chess.Types.UiId -> Chess.Types.UiId -> Model -> ( Model, OutMsg )
onClick event id model =
    let
        now =
            millisOf event
    in
    case id of
        Chess.Types.MovesViewport ->
            ( model, NoOutMsg )

        Chess.Types.TokenBox ->
            ( model, NoOutMsg )

        Chess.Types.ChallengeBox ->
            ( model, NoOutMsg )

        Chess.Types.LogIn ->
            host (logIn model)

        Chess.Types.LogOut ->
            let
                ( model2, effects ) =
                    loggedOut Nothing model
            in
            ( model2, ClearTokenBox effects )

        Chess.Types.ChooseTime index ->
            ( { model | timeControl = index, error = Nothing }, NoOutMsg )

        Chess.Types.ToggleRated ->
            ( { model | rated = not model.rated }, NoOutMsg )

        Chess.Types.FindOpponent ->
            host (findOpponent now model)

        Chess.Types.SendChallenge ->
            host (sendChallenge now model)

        Chess.Types.CancelWaiting ->
            host
                ( { model | waiting = Nothing, expecting = False }
                , close (Maybe.map .connection model.waiting)
                )

        Chess.Types.AcceptChallenge challengeId ->
            host
                (post ("/api/challenge/" ++ Chess.GameId.toString challengeId ++ "/accept")
                    { model
                        | expecting = True
                        , challenges = List.filter (\c -> c.id /= challengeId) model.challenges
                    }
                )

        Chess.Types.DeclineChallenge challengeId ->
            host
                (post ("/api/challenge/" ++ Chess.GameId.toString challengeId ++ "/decline")
                    { model | challenges = List.filter (\c -> c.id /= challengeId) model.challenges }
                )

        Chess.Types.OpenGame gameId ->
            host (openGame now gameId model)

        Chess.Types.Square square ->
            clickSquare now square model

        Chess.Types.SquareCopy square _ ->
            clickSquare now square model

        Chess.Types.ShowMove moves ->
            ( { model | browsing = Maybe.andThen (Chess.History.show moves) (history model) }, NoOutMsg )

        Chess.Types.Computer computerId ->
            withComputer model (Chess.Computer.onClick now computerId model.computer)

        Chess.Types.Promote kind ->
            case model.game of
                Just game ->
                    case game.promoting of
                        Just { from, to } ->
                            host (chooseMove now { from = from, to = to, promotion = Just kind } game model)

                        Nothing ->
                            ( model, NoOutMsg )

                Nothing ->
                    withComputer model (Chess.Computer.promote now kind model.computer)

        Chess.Types.CancelPromotion ->
            ( { model
                | game = Maybe.map (\game -> { game | promoting = Nothing, selected = Nothing }) model.game
                , computer = Chess.Computer.cancelPromotion model.computer
              }
            , NoOutMsg
            )

        Chess.Types.Resign ->
            case model.game of
                Just game ->
                    if game.confirmResign then
                        host (gameAction "resign" { model | game = Just { game | confirmResign = False } })

                    else
                        ( { model | game = Just { game | confirmResign = True } }, NoOutMsg )

                Nothing ->
                    ( model, NoOutMsg )

        Chess.Types.CancelResign ->
            ( { model | game = Maybe.map (\game -> { game | confirmResign = False }) model.game }, NoOutMsg )

        Chess.Types.Abort ->
            host (gameAction "abort" model)

        Chess.Types.OfferDraw ->
            host (gameAction "draw/yes" model)

        Chess.Types.DeclineDraw ->
            host (gameAction "draw/no" model)

        Chess.Types.AcceptTakeback ->
            host (gameAction "takeback/yes" model)

        Chess.Types.DeclineTakeback ->
            host (gameAction "takeback/no" model)

        Chess.Types.ClaimWin ->
            host (gameAction "claim-victory" model)

        Chess.Types.BackToLobby ->
            host
                ( { model | game = Nothing, error = Nothing }
                , close (Maybe.andThen .connection model.game)
                )


clickSquare : Int -> Int -> Model -> ( Model, OutMsg )
clickSquare now square model =
    if browsed model == Nothing then
        host (pressSquare now square model)

    else
        -- Back to the game as it stands.
        ( { model | browsing = Nothing }, NoOutMsg )


{-| Enter in a text box does what its button does, and the left and right arrows go through the
moves of the game.
-}
onKey : App.Event Chess.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
onKey event { key, repeat } model =
    case key of
        Keyboard.Enter ->
            if repeat then
                ( model, NoOutMsg )

            else if event.focus == Just Chess.Types.TokenBox then
                host (logIn model)

            else if event.focus == Just Chess.Types.ChallengeBox then
                host (sendChallenge (millisOf event) model)

            else
                ( model, NoOutMsg )

        Keyboard.ArrowLeft ->
            ( browse -1 model, NoOutMsg )

        Keyboard.ArrowRight ->
            ( browse 1 model, NoOutMsg )

        Keyboard.Escape ->
            onClick event Chess.Types.CancelPromotion model

        _ ->
            ( model, NoOutMsg )


{-| There are no sliders to move.
-}
onSlide : App.Event Chess.Types.UiId -> Chess.Types.UiId -> Float -> Model -> ( Model, OutMsg )
onSlide _ _ _ model =
    ( model, NoOutMsg )


{-| The text in a text box changed.
-}
onTextInput : App.Event Chess.Types.UiId -> Chess.Types.UiId -> String -> Model -> ( Model, OutMsg )
onTextInput _ id text model =
    case id of
        Chess.Types.TokenBox ->
            ( { model | tokenTyped = text }, NoOutMsg )

        Chess.Types.ChallengeBox ->
            ( { model | challengeName = text }, NoOutMsg )

        Chess.Types.Computer computerId ->
            ( { model | computer = Chess.Computer.onTextInput computerId text model.computer }, NoOutMsg )

        _ ->
            ( model, NoOutMsg )



-- VIEW


windowSizes : Nonempty Layout.Size
windowSizes =
    Nonempty Layout.FullScreen [ Layout.HalfScreen, Layout.QuarterScreen ]


{-| How the text boxes look (Main reads them to select text with the mouse).
-}
tokenStyle : TextInput.Style
tokenStyle =
    { font = App.sans, fontSize = App.bodySize, width = Units.ui (Chess.Board.panelWidth - 8), masked = False }


challengeStyle : TextInput.Style
challengeStyle =
    { font = App.sans, fontSize = App.bodySize, width = Units.ui 100, masked = False }


view : Chess.Board.Screen -> Coord Units.UiPixels -> Maybe Time.Posix -> Model -> Ui.Element UiId
view screen windowSize time model =
    App.smallWindow
        { title = "Chess", size = windowSize }
        (\_ ->
            Ui.rowTop Chess.Board.panelGap
                [ boardView screen (boardLayout windowSize model) model
                , panelView screen windowSize (millis time) model
                ]
        )


{-| What is beside the board: about the game, with its moves in the rest of the height.
-}
panelView : Chess.Board.Screen -> Coord Units.UiPixels -> Int -> Model -> Ui.Element UiId
panelView screen windowSize now model =
    let
        about =
            aboutView screen now model
    in
    Ui.column 12
        [ about
        , case history model of
            Just played ->
                Chess.History.view { height = movesHeight windowSize about, browsing = model.browsing } played

            Nothing ->
                Ui.empty
        ]


{-| Below `about` and the gap after it, in the window without its title.
-}
movesHeight : Coord Units.UiPixels -> Ui.Element UiId -> Int
movesHeight windowSize about =
    Coord.yRaw windowSize - 50 - Coord.yRaw (Ui.size about) - 12


{-| The panel without the moves.
-}
aboutView : Chess.Board.Screen -> Int -> Model -> Ui.Element UiId
aboutView screen now model =
    let
        earlier =
            Maybe.map .position (browsed model)
    in
    case model.game of
        Just game ->
            gameView screen now (Maybe.withDefault (shownPosition game) earlier) model game

        Nothing ->
            case Chess.Computer.view screen earlier model.computer of
                Just computer ->
                    computer

                Nothing ->
                    case model.account of
                        Just account ->
                            lobbyView account model

                        Nothing ->
                            loginView model


{-| Which move of which game is shown: when it changes, Main scrolls the list to it
(`shownMoveSpan`).
-}
shownMove : Model -> Maybe { id : Chess.GameId.GameId, moves : Int }
shownMove model =
    Maybe.map
        (\played ->
            { id = played.id
            , moves = Maybe.withDefault (List.length played.plays) (Chess.History.shownMoves model.browsing played)
            }
        )
        (history model)


{-| Where that move is in the list of moves, for Ui.scrollToShow.
-}
shownMoveSpan :
    Chess.Board.Screen
    -> Coord Units.UiPixels
    -> Maybe Time.Posix
    -> Model
    -> Maybe { top : Int, bottom : Int, height : Int }
shownMoveSpan screen windowSize time model =
    Maybe.map
        (Chess.History.currentSpan
            { height = movesHeight windowSize (aboutView screen (millis time) model), browsing = model.browsing }
        )
        (history model)


millis : Maybe Time.Posix -> Int
millis time =
    Maybe.map Time.posixToMillis time |> Maybe.withDefault 0


errorView : Model -> Ui.Element id
errorView model =
    case model.error of
        Just error ->
            Chess.Board.paragraph Color.errorColor error

        Nothing ->
            Ui.empty


loginView : Model -> Ui.Element UiId
loginView model =
    Ui.column 8
        [ Chess.Board.paragraph Color.textColor "Log in with a personal access token."
        , Chess.Board.paragraph Color.dimTextColor "On your phone or another computer, open"
        , Chess.Board.paragraph Color.textColor "lichess.org/account/oauth/token"
        , Chess.Board.paragraph
            Color.dimTextColor
            "Make a new token with \"Play games with the board API\" and \"Create, accept, decline challenges\" ticked, and type it here."
        , Ui.textInput { id = UiId.Chess Chess.Types.TokenBox, style = tokenStyle, isValid = True }
        , if model.loggingIn then
            Chess.Board.paragraph Color.dimTextColor "Logging in..."

          else
            Ui.column 6 [ Chess.Board.button Chess.Types.LogIn "Log in", playComputerButton ]
        , errorView model
        ]


playComputerButton : Ui.Element UiId
playComputerButton =
    Chess.Board.button (Chess.Types.Computer Chess.Types.SetUp) "Play the computer"


lobbyView : Chess.Api.Account -> Model -> Ui.Element UiId
lobbyView account model =
    let
        timeOption : Int -> TimeControl -> Ui.RadioOption UiId
        timeOption index time =
            { id = UiId.Chess (Chess.Types.ChooseTime index)
            , isSelected = index == model.timeControl
            , label = Ui.text (timeText time)
            }

        times : List (Ui.RadioOption UiId)
        times =
            List.indexedMap timeOption timeControls
    in
    Ui.column 6
        [ Ui.leftAndRight
            (Units.ui Chess.Board.panelWidth)
            (Ui.text account.username)
            (Chess.Board.button Chess.Types.LogOut "Log out")
        , Ui.radioRows (Ui.padXY 6 3) [ List.take 4 times, List.drop 4 times ]
        , Ui.checkbox
            { id = UiId.Chess Chess.Types.ToggleRated, pad = Ui.padXY 8 3, isChecked = model.rated }
            (Ui.text "Rated game")
        , case model.waiting of
            Just waiting ->
                Ui.column 4
                    [ Chess.Board.paragraph Color.textColor (waiting.description ++ "...")
                    , Chess.Board.button Chess.Types.CancelWaiting "Cancel"
                    ]

            Nothing ->
                Ui.column 6
                    [ Chess.Board.button Chess.Types.FindOpponent "Find an opponent"
                    , playComputerButton
                    , Chess.Board.paragraph Color.dimTextColor "Or challenge someone by username:"
                    , Ui.row 6
                        [ Ui.textInput
                            { id = UiId.Chess Chess.Types.ChallengeBox, style = challengeStyle, isValid = True }
                        , Chess.Board.button Chess.Types.SendChallenge "Challenge"
                        ]
                    ]
        , Ui.column 4 (List.map challengeView (List.take 2 model.challenges))
        , Ui.column 4 (List.map ongoingView (List.take 3 model.games))
        , if model.events == Nothing then
            Chess.Board.paragraph Color.dimTextColor "Not connected to Lichess yet."

          else
            Ui.empty
        , errorView model
        ]


challengeView : Chess.Api.Challenge -> Ui.Element UiId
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
        [ Chess.Board.paragraph
            Color.textColor
            (challenge.challenger ++ rating ++ " challenges you: " ++ challenge.time ++ kind)
        , Ui.row 6
            [ if playable then
                Chess.Board.button (Chess.Types.AcceptChallenge challenge.id) "Accept"

              else
                Ui.colorText Color.dimTextColor "Can't be played here"
            , Chess.Board.button (Chess.Types.DeclineChallenge challenge.id) "Decline"
            ]
        ]


ongoingView : Chess.Api.GameSummary -> Ui.Element UiId
ongoingView game =
    Ui.leftAndRight (Units.ui Chess.Board.panelWidth)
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
        (Chess.Board.button (Chess.Types.OpenGame game.id) "Open")


{-| Milliseconds left on a side's clock now. The clocks start once both have moved.
-}
clockLeft : Int -> Game -> Chess.Rules.Side -> Int
clockLeft now game side =
    case game.state of
        Just state ->
            let
                left =
                    case side of
                        Chess.Rules.White ->
                            state.wtime

                        Chess.Rules.Black ->
                            state.btime
            in
            if state.status == "started" && List.length (moveList state.moves) >= 2 && game.position.turn == side then
                left - max 0 (now - game.stateAt)

            else
                left

        Nothing ->
            0


playerView : Chess.Board.Screen -> Int -> Chess.Rules.Position -> Game -> Chess.Rules.Side -> Ui.Element UiId
playerView screen now shown game side =
    case game.full of
        Just full ->
            let
                player =
                    case side of
                        Chess.Rules.White ->
                            full.white

                        Chess.Rules.Black ->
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
                , Chess.Board.materialView screen side shown
                , Ui.bigText (Chess.Board.clockText (clockLeft now game side))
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
                            if mySide model game == Chess.Rules.White then
                                "You won"

                            else
                                "You lost"

                        Just "black" ->
                            if mySide model game == Chess.Rules.Black then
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
                        if game.premove /= Nothing then
                            Chess.Board.premoveText

                        else if game.position.turn == mySide model game then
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


gameView : Chess.Board.Screen -> Int -> Chess.Rules.Position -> Model -> Game -> Ui.Element UiId
gameView screen now shown model game =
    let
        side =
            mySide model game
    in
    Ui.column 8
        [ playerView screen now shown game (Chess.Rules.other side)
        , playerView screen now shown game side
        , Chess.Board.paragraph Color.textColor (statusText model game)
        , gameButtons now model game
        , errorView model
        , Chess.Board.button Chess.Types.BackToLobby "Lobby"
        ]


gameButtons : Int -> Model -> Game -> Ui.Element UiId
gameButtons now model game =
    case game.state of
        Just state ->
            if state.status /= "started" then
                Ui.empty

            else
                let
                    ( theyOfferDraw, theyWantTakeback ) =
                        case mySide model game of
                            Chess.Rules.White ->
                                ( state.bdraw, state.btakeback )

                            Chess.Rules.Black ->
                                ( state.wdraw, state.wtakeback )
                in
                Ui.column 6
                    [ if theyOfferDraw then
                        Ui.column 4
                            [ Chess.Board.paragraph Color.textColor "They offer a draw."
                            , Ui.row 4
                                [ Chess.Board.button Chess.Types.OfferDraw "Accept"
                                , Chess.Board.button Chess.Types.DeclineDraw "Decline"
                                ]
                            ]

                      else
                        Ui.empty
                    , if theyWantTakeback then
                        Ui.column 4
                            [ Chess.Board.paragraph Color.textColor "They ask to take a move back."
                            , Ui.row 4
                                [ Chess.Board.button Chess.Types.AcceptTakeback "Accept"
                                , Chess.Board.button Chess.Types.DeclineTakeback "Decline"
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
                                Chess.Board.paragraph
                                    Color.dimTextColor
                                    ("They left. You can claim the win in " ++ String.fromInt wait ++ " s.")

                            else
                                Chess.Board.button Chess.Types.ClaimWin "Claim the win"

                        Nothing ->
                            Ui.empty
                    , if game.confirmResign then
                        Ui.row 4
                            [ Chess.Board.button Chess.Types.Resign "Yes, resign"
                            , Chess.Board.button Chess.Types.CancelResign "No"
                            ]

                      else if List.length (moveList state.moves) < 2 then
                        Chess.Board.button Chess.Types.Abort "Abort"

                      else
                        Ui.row 4
                            [ Chess.Board.button Chess.Types.OfferDraw "Offer draw"
                            , Chess.Board.button Chess.Types.Resign "Resign"
                            ]
                    ]

        Nothing ->
            Ui.empty


boardView : Chess.Board.Screen -> Chess.Board.Layout -> Model -> Ui.Element UiId
boardView screen layout model =
    case browsed model of
        Just { position, lastMove } ->
            Chess.Board.view screen
                { position = position
                , side = sideShown model
                , selected = Nothing
                , lastMove = lastMove
                , premove = Nothing
                , promoting = Nothing
                , drag = Nothing
                , layout = layout
                }

        Nothing ->
            boardNow screen layout model


{-| The board as the game stands, or the start of one.
-}
boardNow : Chess.Board.Screen -> Chess.Board.Layout -> Model -> Ui.Element UiId
boardNow screen layout model =
    case model.game of
        Just game ->
            Chess.Board.view screen
                { position = shownPosition game
                , side = mySide model game
                , selected = game.selected
                , lastMove =
                    case game.pending of
                        Just uci ->
                            Just uci

                        Nothing ->
                            Maybe.andThen (\state -> List.head (List.reverse (moveList state.moves))) game.state
                , premove = game.premove
                , promoting = game.promoting
                , drag = model.drag
                , layout = layout
                }

        Nothing ->
            Chess.Computer.boardView screen layout model.drag model.computer
