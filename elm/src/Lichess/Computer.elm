module Lichess.Computer exposing
    ( Clock
    , Game
    , Model
    , Outcome
    , Thinking
    , answered
    , boardView
    , cancelPromotion
    , dropPiece
    , history
    , init
    , isShown
    , numberStyle
    , onClick
    , onTextInput
    , pressSquare
    , promote
    , sideShown
    , tick
    , view
    , wrapsShown
    )

{-| A chess game against the computer, played here: Lichess has no part in it, so it needs
no account or network, and any time control works.

The computer's moves come from Lichess.Bot, in a worker (Workers.WorkOutChessMove). Each is asked
for with an id of its own, so an answer to an older game or position is recognised.

-}

import App
import Async
import Color
import Effect exposing (Effect)
import Lichess.Board
import Lichess.Bot
import Lichess.Chess
import Lichess.History
import Lichess.Sounds
import Lichess.Types
import TextInput
import Ui
import UiId exposing (UiId)
import Units
import Workers


type alias Model =
    { level : Lichess.Bot.Level
    , -- Which side the player asks for, Nothing for either.
      side : Maybe Lichess.Chess.Side
    , minutesTyped : String
    , incrementTyped : String
    , -- Whether the sides of the board wrap round (Lichess.Chess.Position).
      wraps : Bool
    , -- Whether the choices for a new game are shown, when there is no game.
      settingUp : Bool
    , game : Maybe Game
    , -- How many moves the computer has been asked for, for their ids.
      jobCount : Int
    }


type alias Game =
    { level : Lichess.Bot.Level
    , -- The player's.
      side : Lichess.Chess.Side
    , seed : Int
    , -- In UCI, the last one first.
      moves : List String
    , -- The same moves as the list beside the board has them.
      moveNames : List String
    , position : Lichess.Chess.Position
    , -- The positions before it, the last one first.
      earlier : List Lichess.Chess.Position
    , -- Nothing when playing without a clock.
      clock : Maybe Clock
    , thinking : Maybe Thinking
    , selected : Maybe Int
    , promoting : Maybe { from : Int, to : Int }
    , -- The player's next move, chosen while the computer is thinking.
      premove : Maybe Lichess.Chess.Move
    , result : Maybe Outcome
    , confirmResign : Bool
    , sounds : Lichess.Sounds.Model
    }


{-| The computer's move being looked for, by a worker's job with this id.
-}
type alias Thinking =
    { id : String
    , -- The first tick since it was asked for (ms).
      since : Maybe Int
    , -- Found, and waiting for `thinkingMs` to pass.
      found : Maybe Lichess.Chess.Move
    }


{-| The computer takes at least this long for a move, so the player can follow what happens.
-}
thinkingMs : Int
thinkingMs =
    500


{-| In milliseconds.
-}
type alias Clock =
    { white : Int
    , black : Int
    , increment : Int
    , -- When it was last counted down.
      at : Int
    }


{-| `winner` is Nothing for a draw.
-}
type alias Outcome =
    { winner : Maybe Lichess.Chess.Side, why : String }


init : Model
init =
    { level = Lichess.Bot.Easy
    , side = Nothing
    , minutesTyped = ""
    , incrementTyped = ""
    , wraps = False
    , settingUp = False
    , game = Nothing
    , jobCount = 0
    }


gameId : Game -> String
gameId game =
    "computer " ++ String.fromInt game.seed


{-| The moves of the game, for going back through them.
-}
history : Model -> Maybe Lichess.History.History
history model =
    Maybe.map
        (\game ->
            { id = gameId game
            , start = List.head (List.reverse game.earlier) |> Maybe.withDefault game.position
            , plays =
                List.map3 (\name uci after -> { name = name, uci = uci, after = after })
                    game.moveNames
                    game.moves
                    (game.position :: game.earlier)
                    |> List.reverse
            }
        )
        model.game


{-| Whether there is a game, or one being set up.
-}
isShown : Model -> Bool
isShown model =
    model.settingUp || model.game /= Nothing



-- PLAYING


start : Int -> Model -> ( Model, List Effect )
start now model =
    case ( minutes model, increment model ) of
        ( Ok minutes_, Ok increment_ ) ->
            let
                usual =
                    Lichess.Chess.start

                side =
                    case model.side of
                        Just chosen ->
                            chosen

                        Nothing ->
                            if modBy 2 (now // 7) == 0 then
                                Lichess.Chess.White

                            else
                                Lichess.Chess.Black
            in
            computerToMove
                { model
                    | game =
                        Just
                            { level = model.level
                            , side = side
                            , seed = modBy 1000003 now
                            , moves = []
                            , moveNames = []
                            , position = { usual | wraps = model.wraps }
                            , earlier = []
                            , clock =
                                Maybe.map
                                    (\each ->
                                        { white = round (each * 60000)
                                        , black = round (each * 60000)
                                        , increment = increment_ * 1000
                                        , at = now
                                        }
                                    )
                                    minutes_
                            , thinking = Nothing
                            , selected = Nothing
                            , promoting = Nothing
                            , premove = Nothing
                            , result = Nothing
                            , confirmResign = False
                            , sounds = Lichess.Sounds.play now Lichess.Sounds.Started Lichess.Sounds.init
                            }
                }

        _ ->
            ( model, [] )


{-| Asks a worker for the computer's move, if it is its turn.
-}
computerToMove : Model -> ( Model, List Effect )
computerToMove model =
    case model.game of
        Just game ->
            if game.position.turn == game.side || game.result /= Nothing then
                ( model, [] )

            else
                let
                    id =
                        "chess_" ++ String.fromInt model.jobCount
                in
                ( { model | jobCount = model.jobCount + 1, game = Just { game | thinking = Just { id = id, since = Nothing, found = Nothing } } }
                , [ Async.run ("async_" ++ id)
                        (Workers.WorkOutChessMove
                            { level = levelInTime game, seed = game.seed, moves = List.reverse game.moves, wraps = game.position.wraps }
                        )
                  ]
                )

        Nothing ->
            ( model, [] )


{-| The hardest level takes a few seconds for some moves, so with little time left the
computer plays quicker ones.
-}
levelInTime : Game -> Lichess.Bot.Level
levelInTime game =
    case game.clock of
        Just clock ->
            if game.level == Lichess.Bot.Hard && timeLeft game.position.turn clock < 30000 then
                Lichess.Bot.Medium

            else
                game.level

        Nothing ->
            game.level


timeLeft : Lichess.Chess.Side -> Clock -> Int
timeLeft side clock =
    case side of
        Lichess.Chess.White ->
            clock.white

        Lichess.Chess.Black ->
            clock.black


addTime : Lichess.Chess.Side -> Int -> Clock -> Clock
addTime side ms clock =
    case side of
        Lichess.Chess.White ->
            { clock | white = max 0 (clock.white + ms) }

        Lichess.Chess.Black ->
            { clock | black = max 0 (clock.black + ms) }


{-| The computer's move, if it is the one being waited for. `tick` plays it.
-}
answered : String -> Maybe Lichess.Chess.Move -> Model -> Model
answered id move model =
    case Maybe.andThen .thinking model.game of
        Just thinking ->
            if thinking.id == id then
                { model | game = Maybe.map (\game -> { game | thinking = Just { thinking | found = move } }) model.game }

            else
                model

        Nothing ->
            model


{-| Plays the move the computer found, once it has thought long enough. The player's premove
follows it at once, if it is legal.
-}
playFound : Int -> Model -> ( Model, List Effect )
playFound now model =
    case model.game of
        Just game ->
            case ( game.thinking, game.result ) of
                ( Just thinking, Nothing ) ->
                    case ( thinking.since, thinking.found ) of
                        ( Nothing, _ ) ->
                            ( { model | game = Just { game | thinking = Just { thinking | since = Just now } } }, [] )

                        ( Just since, Just found ) ->
                            -- `now` is before `since` if the clock was set back.
                            if now - since >= thinkingMs || now < since then
                                let
                                    after =
                                        moved now found game
                                in
                                case game.premove of
                                    Just premove ->
                                        choose now premove after model

                                    Nothing ->
                                        ( { model | game = Just after }, [] )

                            else
                                ( model, [] )

                        ( Just _, Nothing ) ->
                            ( model, [] )

                _ ->
                    ( model, [] )

        Nothing ->
            ( model, [] )


moved : Int -> Lichess.Chess.Move -> Game -> Game
moved now move game =
    let
        uci =
            Lichess.Chess.toUci move

        position =
            Lichess.Chess.applyUci uci game.position

        earlier =
            game.position :: game.earlier

        stillThere square =
            Lichess.Board.stillThere game.position position square

        result =
            Maybe.map (endingResult game.position.turn) (Lichess.Chess.ending (position :: earlier))
    in
    { game
        | moves = uci :: game.moves
        , moveNames = Lichess.Chess.moveName uci game.position :: game.moveNames
        , position = position
        , earlier = earlier
        , clock = Maybe.map (\clock -> addTime game.position.turn clock.increment clock) game.clock
        , thinking = Nothing
        , -- The player may be choosing a premove when the computer moves.
          selected = Lichess.Board.keepIf stillThere game.selected
        , promoting = Lichess.Board.keepIf (\{ from } -> stillThere from) game.promoting
        , premove = Nothing
        , confirmResign = False
        , result = result
        , sounds =
            Lichess.Sounds.play now
                (Lichess.Sounds.ofMove { before = game.position, after = position, isOver = result /= Nothing })
                game.sounds
    }


{-| Ends the game without a move.
-}
ended : Int -> Outcome -> Game -> Game
ended now outcome game =
    { game | result = Just outcome, sounds = Lichess.Sounds.play now Lichess.Sounds.Ended game.sounds }


{-| How a game ended, after a move by `mover`.
-}
endingResult : Lichess.Chess.Side -> Lichess.Chess.Ending -> Outcome
endingResult mover ending =
    case ending of
        Lichess.Chess.Checkmate ->
            { winner = Just mover, why = "by checkmate" }

        Lichess.Chess.Stalemate ->
            { winner = Nothing, why = "by stalemate" }

        Lichess.Chess.Repetition ->
            { winner = Nothing, why = "by repetition" }

        Lichess.Chess.FiftyMoves ->
            { winner = Nothing, why = "by the fifty-move rule" }

        Lichess.Chess.InsufficientMaterial ->
            { winner = Nothing, why = "as neither can checkmate" }


{-| Every frame: counts the clock down, and plays the computer's move when it is time.
-}
tick : Bool -> Int -> Model -> ( Model, List Effect )
tick shown now model =
    playFound now (countDown shown now model)


{-| Counts the clock down while the game is `shown`. It stops while it isn't, and doesn't
count a long time without ticks (the computer was off or asleep).
-}
countDown : Bool -> Int -> Model -> Model
countDown shown now model =
    case model.game of
        Just game ->
            case ( game.clock, game.result ) of
                ( Just clock, Nothing ) ->
                    let
                        passed =
                            if shown then
                                clamp 0 1000 (now - clock.at)

                            else
                                0

                        turn =
                            game.position.turn

                        counted =
                            addTime turn -passed { clock | at = now }

                        goesOn =
                            { game | clock = Just counted }
                    in
                    { model
                        | game =
                            Just
                                (if timeLeft turn counted > 0 then
                                    goesOn

                                 else if Lichess.Chess.canMate (Lichess.Chess.other turn) game.position then
                                    ended now { winner = Just (Lichess.Chess.other turn), why = "on time" } goesOn

                                 else
                                    ended now { winner = Nothing, why = "on time, as the other can't checkmate" } goesOn
                                )
                    }

                _ ->
                    model

        Nothing ->
            model


pressSquare : Int -> Int -> Model -> ( Model, List Effect )
pressSquare now square model =
    onBoard now (\held -> Lichess.Board.press held square) model


{-| Lets go of the piece picked up: Nothing is beside the board.
-}
dropPiece : Int -> Maybe Int -> Model -> ( Model, List Effect )
dropPiece now target model =
    onBoard now (\held -> Lichess.Board.drop held target) model


onBoard :
    Int
    -> ({ selected : Maybe Int, position : Lichess.Chess.Position, side : Lichess.Chess.Side } -> Lichess.Board.Press)
    -> Model
    -> ( Model, List Effect )
onBoard now toPress model =
    case model.game of
        Just game ->
            if game.result /= Nothing then
                ( model, [] )

            else
                case toPress { selected = game.selected, position = game.position, side = game.side } of
                    Lichess.Board.Hold selected ->
                        ( { model | game = Just { game | selected = selected, promoting = Nothing, premove = Nothing } }, [] )

                    Lichess.Board.AskPromotion promoting ->
                        ( { model | game = Just { game | promoting = Just promoting } }, [] )

                    Lichess.Board.Play move ->
                        choose now move game model

        Nothing ->
            ( model, [] )


{-| The player's move: played if it is their turn (and it is legal, which a premove may not
be), or else kept as a premove.
-}
choose : Int -> Lichess.Chess.Move -> Game -> Model -> ( Model, List Effect )
choose now move game model =
    let
        putBack =
            { game | selected = Nothing, promoting = Nothing, premove = Nothing }
    in
    if game.result /= Nothing then
        ( { model | game = Just putBack }, [] )

    else if game.position.turn /= game.side then
        ( { model | game = Just { putBack | premove = Just move } }, [] )

    else if Lichess.Chess.isLegal move game.position then
        computerToMove { model | game = Just (moved now move putBack) }

    else
        ( { model | game = Just putBack }, [] )


promote : Int -> Lichess.Chess.PieceKind -> Model -> ( Model, List Effect )
promote now kind model =
    case model.game of
        Just game ->
            case game.promoting of
                Just { from, to } ->
                    choose now { from = from, to = to, promotion = Just kind } game model

                Nothing ->
                    ( model, [] )

        Nothing ->
            ( model, [] )


cancelPromotion : Model -> Model
cancelPromotion model =
    { model | game = Maybe.map (\game -> { game | promoting = Nothing, selected = Nothing }) model.game }


onClick : Int -> Lichess.Types.ComputerId -> Model -> ( Model, List Effect )
onClick now id model =
    case id of
        Lichess.Types.SetUp ->
            ( { model | settingUp = True }, [] )

        Lichess.Types.ChooseLevel level ->
            ( { model | level = level }, [] )

        Lichess.Types.ChooseSide side ->
            ( { model | side = side }, [] )

        Lichess.Types.MinutesBox ->
            ( model, [] )

        Lichess.Types.IncrementBox ->
            ( model, [] )

        Lichess.Types.ToggleWraps ->
            ( { model | wraps = not model.wraps }, [] )

        Lichess.Types.StartGame ->
            start now model

        Lichess.Types.ResignGame ->
            case model.game of
                Just game ->
                    ( { model
                        | game =
                            Just
                                (if game.confirmResign then
                                    ended now
                                        { winner = Just (Lichess.Chess.other game.side), why = "by resignation" }
                                        { game | confirmResign = False, selected = Nothing, promoting = Nothing, premove = Nothing }

                                 else
                                    { game | confirmResign = True }
                                )
                      }
                    , []
                    )

                Nothing ->
                    ( model, [] )

        Lichess.Types.CancelResignGame ->
            ( { model | game = Maybe.map (\game -> { game | confirmResign = False }) model.game }, [] )

        Lichess.Types.TakeBack ->
            ( { model | game = Maybe.map takeBack model.game }, [] )

        Lichess.Types.NewGame ->
            ( { model | game = Nothing, settingUp = True }, [] )

        Lichess.Types.LeaveGame ->
            ( { model | game = Nothing, settingUp = False }, [] )


{-| How many moves `takeBack` undoes: the player's last one, and the computer's answer to it
if there is one. Nothing if the player hasn't moved, or lost on time, as the clock would
still be out.
-}
takeBackCount : Game -> Maybe Int
takeBackCount game =
    let
        count : Int
        count =
            if game.position.turn == game.side then
                2

            else
                1

        outOfTime : Bool
        outOfTime =
            case game.clock of
                Just clock ->
                    clock.white == 0 || clock.black == 0

                Nothing ->
                    False
    in
    if List.length game.moves >= count && not outOfTime then
        Just count

    else
        Nothing


{-| Puts the board back to before the player's last move. The clock stays as it is, and a
move the computer is looking for is ignored when it comes.
-}
takeBack : Game -> Game
takeBack game =
    case takeBackCount game of
        Just count ->
            case List.drop (count - 1) game.earlier of
                position :: earlier ->
                    { game
                        | moves = List.drop count game.moves
                        , moveNames = List.drop count game.moveNames
                        , position = position
                        , earlier = earlier
                        , thinking = Nothing
                        , selected = Nothing
                        , promoting = Nothing
                        , premove = Nothing
                        , result = Nothing
                        , confirmResign = False
                    }

                [] ->
                    game

        Nothing ->
            game


onTextInput : Lichess.Types.ComputerId -> String -> Model -> Model
onTextInput id text model =
    case id of
        Lichess.Types.MinutesBox ->
            { model | minutesTyped = text }

        Lichess.Types.IncrementBox ->
            { model | incrementTyped = text }

        _ ->
            model



-- THE CLOCK TYPED


{-| Each side's minutes, Nothing for no clock.
-}
minutes : Model -> Result () (Maybe Float)
minutes model =
    case String.trim model.minutesTyped of
        "" ->
            Ok Nothing

        typed ->
            case String.toFloat typed of
                Just number ->
                    if number >= 0.1 && number <= 600 then
                        Ok (Just number)

                    else
                        Err ()

                Nothing ->
                    Err ()


{-| The seconds a side gets for each move it makes.
-}
increment : Model -> Result () Int
increment model =
    case String.trim model.incrementTyped of
        "" ->
            Ok 0

        typed ->
            case String.toInt typed of
                Just number ->
                    if number >= 0 && number <= 600 then
                        Ok number

                    else
                        Err ()

                Nothing ->
                    Err ()



-- VIEW


numberStyle : TextInput.Style
numberStyle =
    { font = App.sans, fontSize = App.bodySize, width = Units.ui 60, masked = False }


button : Lichess.Types.ComputerId -> String -> Ui.Element UiId
button id label =
    Lichess.Board.button (Lichess.Types.Computer id) label


{-| The panel beside the board, while there is a game or one is being set up. `browsed` is an
earlier position that the board shows.
-}
view : Lichess.Board.Screen -> Maybe Lichess.Chess.Position -> Model -> Maybe (Ui.Element UiId)
view screen browsed model =
    case model.game of
        Just game ->
            Just (gameView screen (Maybe.withDefault game.position browsed) game)

        Nothing ->
            if model.settingUp then
                Just (setupView model)

            else
                Nothing


setupView : Model -> Ui.Element UiId
setupView model =
    let
        choice id isChosen label =
            Ui.selectableButton { id = UiId.Lichess (Lichess.Types.Computer id), pad = Ui.padXY 6 3 } isChosen (Ui.text label)

        level value =
            choice (Lichess.Types.ChooseLevel value) (model.level == value) (levelName value)

        side value label =
            choice (Lichess.Types.ChooseSide value) (model.side == value) label

        numberBox id isValid =
            Ui.textInput { id = UiId.Lichess (Lichess.Types.Computer id), style = numberStyle, isValid = isValid }
    in
    Ui.column 6
        [ Ui.text "Play the computer"
        , Ui.row 4 (List.map level [ Lichess.Bot.Beginner, Lichess.Bot.Easy ])
        , Ui.row 4 (List.map level [ Lichess.Bot.Medium, Lichess.Bot.Hard ])
        , Lichess.Board.paragraph Color.dimTextColor "You play"
        , Ui.row 4
            [ side Nothing "Either"
            , side (Just Lichess.Chess.White) "White"
            , side (Just Lichess.Chess.Black) "Black"
            ]
        , Lichess.Board.paragraph Color.dimTextColor "Minutes each (empty for no clock)"
        , numberBox Lichess.Types.MinutesBox (minutes model /= Err ())
        , Lichess.Board.paragraph Color.dimTextColor "Extra seconds for each move"
        , numberBox Lichess.Types.IncrementBox (increment model /= Err ())
        , Ui.checkbox { id = UiId.Lichess (Lichess.Types.Computer Lichess.Types.ToggleWraps), pad = Ui.padXY 6 3, isChecked = model.wraps } (Ui.text "Wrap around the sides")
        , Ui.row 6
            [ button Lichess.Types.StartGame "Start"
            , button Lichess.Types.LeaveGame "Back"
            ]
        ]


levelName : Lichess.Bot.Level -> String
levelName level =
    case level of
        Lichess.Bot.Beginner ->
            "Beginner"

        Lichess.Bot.Easy ->
            "Easy"

        Lichess.Bot.Medium ->
            "Medium"

        Lichess.Bot.Hard ->
            "Hard"


gameView : Lichess.Board.Screen -> Lichess.Chess.Position -> Game -> Ui.Element UiId
gameView screen shown game =
    let
        clockView side =
            case game.clock of
                Just clock ->
                    -- Rounded up, so it shows 0:00 only once the time is out.
                    Ui.bigText (Lichess.Board.clockText (timeLeft side clock + 999))

                Nothing ->
                    Ui.empty

        takeBackButton =
            case takeBackCount game of
                Just _ ->
                    button Lichess.Types.TakeBack "Take back"

                Nothing ->
                    Ui.empty
    in
    Ui.column 8
        [ Ui.text ("Computer (" ++ levelName game.level ++ ")")
        , if game.position.wraps then
            Ui.colorText Color.dimTextColor "The sides wrap around"

          else
            Ui.empty
        , Lichess.Board.materialView screen (Lichess.Chess.other game.side) shown
        , clockView (Lichess.Chess.other game.side)
        , Ui.text ("You (" ++ sideName game.side ++ ")")
        , Lichess.Board.materialView screen game.side shown
        , clockView game.side
        , Lichess.Board.paragraph Color.textColor (statusText game)
        , if game.result /= Nothing then
            Ui.column 6
                [ Ui.row 6
                    [ button Lichess.Types.NewGame "New game"
                    , button Lichess.Types.LeaveGame "Back"
                    ]
                , takeBackButton
                ]

          else if game.confirmResign then
            Ui.row 6
                [ button Lichess.Types.ResignGame "Yes, resign"
                , button Lichess.Types.CancelResignGame "No"
                ]

          else
            Ui.row 6
                [ button Lichess.Types.ResignGame "Resign"
                , takeBackButton
                ]
        ]


sideName : Lichess.Chess.Side -> String
sideName side =
    case side of
        Lichess.Chess.White ->
            "White"

        Lichess.Chess.Black ->
            "Black"


statusText : Game -> String
statusText game =
    case game.result of
        Just { winner, why } ->
            case winner of
                Just side ->
                    if side == game.side then
                        "You won " ++ why

                    else
                        "You lost " ++ why

                Nothing ->
                    "A draw " ++ why

        Nothing ->
            if game.premove /= Nothing then
                Lichess.Board.premoveText

            else if game.position.turn /= game.side then
                "Thinking..."

            else if Lichess.Chess.inCheck game.side game.position then
                "Your turn: you are in check"

            else
                "Your turn"


{-| The side at the bottom of the board.
-}
sideShown : Model -> Lichess.Chess.Side
sideShown model =
    case model.game of
        Just game ->
            game.side

        Nothing ->
            Maybe.withDefault Lichess.Chess.White model.side


{-| Whether the board has sides that wrap round.
-}
wrapsShown : Model -> Bool
wrapsShown model =
    case model.game of
        Just game ->
            game.position.wraps

        Nothing ->
            model.wraps


{-| The game's board, or the start of one.
-}
boardView : Lichess.Board.Screen -> Lichess.Board.Layout -> Maybe Lichess.Board.Drag -> Model -> Ui.Element UiId
boardView screen layout drag model =
    case model.game of
        Just game ->
            Lichess.Board.view screen
                { position = game.position
                , side = game.side
                , selected = game.selected
                , lastMove = List.head game.moves
                , premove = game.premove
                , promoting = game.promoting
                , drag = drag
                , layout = layout
                }

        Nothing ->
            let
                usual =
                    Lichess.Chess.start
            in
            Lichess.Board.view screen
                { position = { usual | wraps = model.wraps }
                , side = sideShown model
                , selected = Nothing
                , lastMove = Nothing
                , premove = Nothing
                , promoting = Nothing
                , drag = Nothing
                , layout = layout
                }
