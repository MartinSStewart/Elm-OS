module GoGame exposing
    ( Model
    , OutMsg(..)
    , Screen
    , audio
    , init
    , judged
    , onAppClose
    , onAppOpen
    , onClick
    , onKey
    , onSlide
    , onTextInput
    , view
    , windowSizes
    )

{-| Go on a 13x13 board against the computer. The computer is KataGo's small neural network
run in Elm (GoGame.Net), in a worker (Workers.WorkOutGoMove): GoGame.Bot asks it about the
position and picks a move, weaker moves at the easier levels.

A game ends when both sides pass. The network then says which stones are lost, and a click
on a group changes that. It is scored by Chinese or Japanese rules, the player's choice
(GoGame.Rules.Ruleset); the network is told which.

The network also answers who is ahead, and which moves it likes (a hint), for whatever
position the board shows, also an earlier one.

-}

import App
import Array
import Audio exposing (Audio)
import Chess.Sounds
import Color exposing (Color)
import Coord exposing (Coord)
import Drawing
import GoGame.Bot
import GoGame.Rules
import GoGame.Types
import Keyboard
import Layout
import Nonempty exposing (Nonempty(..))
import SeqDict exposing (SeqDict)
import Set exposing (Set)
import Sprite
import Time
import Ui
import UiId exposing (UiId)
import Units
import VectorEditor.Shape


{-| What the app remembers, also after a restart.
-}
type alias Model =
    { level : GoGame.Bot.Level
    , -- Which side the player asks for, Nothing for either.
      side : Maybe GoGame.Rules.Side
    , -- Stones Black has before the first move, 0 or 2 to 9.
      handicap : Int
    , rules : GoGame.Rules.Ruleset
    , game : Maybe Game
    , -- Whether the board and the panel say who is ahead, in the position shown.
      showEstimate : Bool
    , -- How many jobs a worker has been asked to do, for their ids.
      jobCount : Int
    }


type alias Game =
    { level : GoGame.Bot.Level
    , -- The player's.
      side : GoGame.Rules.Side
    , handicap : Int
    , rules : GoGame.Rules.Ruleset
    , seed : Int
    , -- The last one first.
      moves : List GoGame.Rules.Move
    , position : GoGame.Rules.Position
    , -- The computer's move, or the count, being worked out by a worker.
      thinking : Maybe Thinking
    , -- A position being looked at by a worker, for who is ahead or a hint. One at a time.
      looking : Maybe Looking
    , -- What the network said about positions of this game, by the moves made before them.
      looks : SeqDict MoveCount GoGame.Bot.Analysis
    , -- Whether the moves the network likes are shown, until the board shows another position.
      hint : Bool
    , -- Why the last click couldn't be played.
      refused : Maybe GoGame.Rules.Refusal
    , phase : Phase
    , confirmResign : Bool
    , -- How many moves back the board is shown, 0 for the position now.
      browsing : Int
    , sounds : Chess.Sounds.Model
    }


type alias Thinking =
    { id : GoGame.Types.JobId, purpose : Purpose }


type Purpose
    = ForMove
    | ForCount


type alias Looking =
    { id : GoGame.Types.JobId, at : MoveCount }


{-| Which position of a game: the one after this many moves.
-}
type MoveCount
    = MoveCount Int


type Phase
    = Playing
      -- Both passed: waiting for the network to say which stones are lost.
    | Counting
    | Counted Judgement
    | Resigned


{-| What the network said at the end, which a click can change: the lost stones, and the
points that are nobody's (GoGame.Rules.score).
-}
type alias Judgement =
    { dead : Set Int, open : Set Int }


{-| What the app asks of the OS. Main does what each one says (`goGameApp`).
-}
type OutMsg
    = NoOutMsg
      -- Ask a worker about a position; the answer comes to `judged` with the same id.
    | Judge GoGame.Types.JobId GoGame.Bot.Job


init : Model
init =
    { level = GoGame.Bot.Easy
    , side = Nothing
    , handicap = 0
    , rules = GoGame.Rules.Chinese
    , game = Nothing
    , showEstimate = False
    , jobCount = 0
    }



-- PLAYING


start : Int -> Model -> ( Model, OutMsg )
start now model =
    let
        side =
            if model.handicap > 1 then
                GoGame.Rules.Black

            else
                case model.side of
                    Just chosen ->
                        chosen

                    Nothing ->
                        if modBy 2 (now // 7) == 0 then
                            GoGame.Rules.Black

                        else
                            GoGame.Rules.White

        game =
            { level = model.level
            , side = side
            , handicap = model.handicap
            , rules = model.rules
            , seed = modBy 1000003 now
            , moves = []
            , position = GoGame.Rules.start model.handicap
            , thinking = Nothing
            , looking = Nothing
            , looks = SeqDict.empty
            , hint = False
            , refused = Nothing
            , phase = Playing
            , confirmResign = False
            , browsing = 0
            , sounds = Chess.Sounds.play now Chess.Sounds.Started Chess.Sounds.init
            }
    in
    computerToMove { model | game = Just game }


{-| Asks a worker about the position, for this.
-}
ask : Purpose -> Game -> Model -> ( Model, OutMsg )
ask purpose game model =
    let
        id =
            GoGame.Types.JobId model.jobCount
    in
    ( { model | jobCount = model.jobCount + 1, game = Just { game | thinking = Just { id = id, purpose = purpose } } }
    , Judge id (jobFor game.moves game)
    )


{-| What a worker is told about the position after these moves, the last one first.
-}
jobFor : List GoGame.Rules.Move -> Game -> GoGame.Bot.Job
jobFor moves game =
    { rules = game.rules
    , handicap = game.handicap
    , moves = List.reverse moves
    , komi = GoGame.Rules.komi game.rules game.handicap
    }


shownCount : Game -> MoveCount
shownCount game =
    MoveCount (List.length game.moves - game.browsing)


{-| Asks a worker about the position shown, if what the network says about it is wanted and not
on its way. One look at a time, so that going back through a game doesn't pile up jobs.
-}
lookIfWanted : ( Model, OutMsg ) -> ( Model, OutMsg )
lookIfWanted ( model, outMsg ) =
    case outMsg of
        Judge _ _ ->
            ( model, outMsg )

        NoOutMsg ->
            case model.game of
                Just game ->
                    if wantsLook model.showEstimate game then
                        let
                            id =
                                GoGame.Types.JobId model.jobCount
                        in
                        ( { model
                            | jobCount = model.jobCount + 1
                            , game = Just { game | looking = Just { id = id, at = shownCount game } }
                          }
                        , Judge id (jobFor (List.drop game.browsing game.moves) game)
                        )

                    else
                        ( model, NoOutMsg )

                Nothing ->
                    ( model, NoOutMsg )


wantsLook : Bool -> Game -> Bool
wantsLook showEstimate game =
    (showEstimate || game.hint)
        && (game.looking == Nothing)
        && not (SeqDict.member (shownCount game) game.looks)
        -- The position now is left to the computer's move or the count, which say the same.
        && ((game.browsing > 0) || (game.thinking == Nothing && not (isCounted game.phase)))


isCounted : Phase -> Bool
isCounted phase =
    case phase of
        Counted _ ->
            True

        Playing ->
            False

        Counting ->
            False

        Resigned ->
            False


isOver : Phase -> Bool
isOver phase =
    case phase of
        Counted _ ->
            True

        Resigned ->
            True

        Playing ->
            False

        Counting ->
            False


playersTurn : Game -> Bool
playersTurn game =
    game.phase == Playing && game.position.turn == game.side && game.thinking == Nothing


{-| Whether a hint may be asked for: about the player's move now, or about an earlier position.
-}
hintable : Game -> Bool
hintable game =
    game.browsing > 0 || playersTurn game


{-| The moves of a hint: those the network likes enough beside its favourite, five at most.
-}
candidates : List ( GoGame.Rules.Move, Float ) -> List ( GoGame.Rules.Move, Float )
candidates moves =
    case moves of
        ( _, best ) :: _ ->
            List.take 5 (List.filter (\( _, liked ) -> liked >= max 0.01 (best / 20)) moves)

        [] ->
            []


{-| Keeps what the network said about a position.
-}
remember : MoveCount -> GoGame.Bot.Analysis -> Game -> Game
remember at analysis game =
    { game | looks = SeqDict.insert at { analysis | moves = candidates analysis.moves } game.looks }


{-| What the network said about the position shown, and True. While that is being worked out,
about a position up to two moves before it, and False.
-}
estimateShown : Game -> Maybe ( GoGame.Bot.Analysis, Bool )
estimateShown game =
    let
        (MoveCount count) =
            shownCount game

        before moves =
            SeqDict.get (MoveCount (count - moves)) game.looks
    in
    case before 0 of
        Just analysis ->
            Just ( analysis, True )

        Nothing ->
            case before 1 of
                Just analysis ->
                    Just ( analysis, False )

                Nothing ->
                    Maybe.map (\analysis -> ( analysis, False )) (before 2)


computerToMove : Model -> ( Model, OutMsg )
computerToMove model =
    case model.game of
        Just game ->
            if game.phase == Playing && game.position.turn /= game.side then
                ask ForMove game model

            else
                ( model, NoOutMsg )

        Nothing ->
            ( model, NoOutMsg )


{-| Puts a move on the board, if it may be played.
-}
moved : Int -> GoGame.Rules.Move -> Game -> Result GoGame.Rules.Refusal Game
moved now move game =
    Result.map
        (\position ->
            let
                sound =
                    case move of
                        GoGame.Rules.Pass ->
                            identity

                        GoGame.Rules.Play _ ->
                            Chess.Sounds.play now
                                (if
                                    position.blackTook
                                        > game.position.blackTook
                                        || position.whiteTook
                                        > game.position.whiteTook
                                 then
                                    Chess.Sounds.Captured

                                 else
                                    Chess.Sounds.Moved
                                )
            in
            { game
                | moves = move :: game.moves
                , position = position
                , thinking = Nothing
                , hint = False
                , refused = Nothing
                , confirmResign = False
                , browsing = 0
                , sounds = sound game.sounds
            }
        )
        (GoGame.Rules.play move game.position)


{-| The player's move, if it is their turn.
-}
playerMoves : Int -> GoGame.Rules.Move -> Game -> Model -> ( Model, OutMsg )
playerMoves now move game model =
    if game.phase /= Playing || game.position.turn /= game.side then
        ( model, NoOutMsg )

    else
        case moved now move game of
            Ok after ->
                if after.position.passes >= 2 then
                    ask ForCount { after | phase = Counting } model

                else
                    computerToMove { model | game = Just after }

            Err refusal ->
                ( { model | game = Just { game | refused = Just refusal } }, NoOutMsg )


{-| A worker's answer.
-}
judged : Int -> GoGame.Types.JobId -> Maybe GoGame.Bot.Analysis -> Model -> ( Model, OutMsg )
judged now id answer model =
    case model.game of
        Just game ->
            case game.thinking of
                Just thinking ->
                    if thinking.id == id then
                        thought now thinking.purpose answer game model

                    else
                        looked id answer game model

                Nothing ->
                    looked id answer game model

        Nothing ->
            ( model, NoOutMsg )


{-| The computer's move, or the count, has been worked out.
-}
thought : Int -> Purpose -> Maybe GoGame.Bot.Analysis -> Game -> Model -> ( Model, OutMsg )
thought now purpose answer game model =
    case answer of
        Just analysis ->
            let
                remembered =
                    remember (MoveCount (List.length game.moves)) analysis { game | thinking = Nothing }
            in
            lookIfWanted ( answered now purpose analysis remembered model, NoOutMsg )

        Nothing ->
            -- The network's file couldn't be read, which is a bug.
            ( { model | game = Just { game | thinking = Nothing } }, NoOutMsg )


{-| A position that was looked at.
-}
looked : GoGame.Types.JobId -> Maybe GoGame.Bot.Analysis -> Game -> Model -> ( Model, OutMsg )
looked id answer game model =
    case game.looking of
        Just looking ->
            if looking.id /= id then
                ( model, NoOutMsg )

            else
                case answer of
                    Just analysis ->
                        lookIfWanted
                            ( { model | game = Just (remember looking.at analysis { game | looking = Nothing }) }
                            , NoOutMsg
                            )

                    Nothing ->
                        ( { model | game = Just { game | looking = Nothing } }, NoOutMsg )

        Nothing ->
            ( model, NoOutMsg )


answered : Int -> Purpose -> GoGame.Bot.Analysis -> Game -> Model -> Model
answered now purpose analysis game model =
    case purpose of
        ForMove ->
            let
                move =
                    GoGame.Bot.choose game.level (game.seed + List.length game.moves) game.position analysis
            in
            case moved now move game of
                Ok after ->
                    if after.position.passes >= 2 then
                        { model | game = Just (counted now analysis after) }

                    else
                        { model | game = Just after }

                Err _ ->
                    -- `choose` only takes legal moves.
                    { model | game = Just game }

        ForCount ->
            { model | game = Just (counted now analysis game) }


counted : Int -> GoGame.Bot.Analysis -> Game -> Game
counted now analysis game =
    { game
        | phase = Counted { dead = GoGame.Bot.deadStones analysis game.position, open = GoGame.Bot.openPoints analysis }
        , sounds = Chess.Sounds.play now Chess.Sounds.Ended game.sounds
    }


{-| The positions back to the start, from the moves.
-}
positionAfter : Int -> List GoGame.Rules.Move -> GoGame.Rules.Position
positionAfter handicap moves =
    List.foldr
        (\move position ->
            case GoGame.Rules.play move position of
                Ok next ->
                    next

                Err _ ->
                    position
        )
        (GoGame.Rules.start handicap)
        moves


{-| How many moves `takeBack` undoes: the player's last one, and the computer's answer to it.
Nothing if the player hasn't moved.
-}
takeBackCount : Game -> Maybe Int
takeBackCount game =
    let
        count =
            if game.position.turn == game.side then
                2

            else
                1
    in
    if List.length game.moves >= count then
        Just count

    else
        Nothing


{-| Puts the board back to before the player's last move. A move the computer is looking
for is ignored when it comes.
-}
takeBack : Game -> Game
takeBack game =
    case takeBackCount game of
        Just count ->
            rewound (List.drop count game.moves) game

        Nothing ->
            game


rewound : List GoGame.Rules.Move -> Game -> Game
rewound moves game =
    let
        count =
            List.length moves

        -- Positions after moves that are undone are gone.
        stays (MoveCount at) =
            at <= count
    in
    { game
        | moves = moves
        , position = positionAfter game.handicap moves
        , thinking = Nothing
        , looking =
            case game.looking of
                Just looking ->
                    if stays looking.at then
                        Just looking

                    else
                        Nothing

                Nothing ->
                    Nothing
        , looks = SeqDict.filter (\at _ -> stays at) game.looks
        , hint = False
        , refused = Nothing
        , phase = Playing
        , confirmResign = False
        , browsing = 0
    }


{-| After counting: takes back the passes, so that it is the player's turn to go on.
-}
playOn : Model -> ( Model, OutMsg )
playOn model =
    case model.game of
        Just game ->
            let
                -- The computer's pass is left if it came before the player's.
                toPlayer : List GoGame.Rules.Move -> List GoGame.Rules.Move
                toPlayer moves =
                    case moves of
                        GoGame.Rules.Pass :: rest ->
                            let
                                position =
                                    positionAfter game.handicap moves
                            in
                            if position.turn /= game.side || position.passes >= 2 then
                                toPlayer rest

                            else
                                moves

                        _ ->
                            moves
            in
            if isCounted game.phase then
                computerToMove { model | game = Just (rewound (toPlayer game.moves) game) }

            else
                ( model, NoOutMsg )

        Nothing ->
            ( model, NoOutMsg )


{-| Goes this many moves back (or forward, if negative) in what the board shows.
-}
browse : Int -> Game -> Game
browse by game =
    let
        to =
            clamp 0 (List.length game.moves) (game.browsing + by)
    in
    if to == game.browsing then
        game

    else
        { game | browsing = to, hint = False }


changeGame : (Game -> Game) -> Model -> Model
changeGame change model =
    { model | game = Maybe.map change model.game }



-- EVENTS (see App.Handlers)


millisOf : App.Event GoGame.Types.UiId -> Int
millisOf event =
    Maybe.map Time.posixToMillis event.time |> Maybe.withDefault 0


onAppOpen : App.Event GoGame.Types.UiId -> Model -> ( Model, OutMsg )
onAppOpen _ model =
    ( model, NoOutMsg )


onAppClose : App.Event GoGame.Types.UiId -> Model -> ( Model, OutMsg )
onAppClose _ model =
    ( model, NoOutMsg )


onClick : App.Event GoGame.Types.UiId -> GoGame.Types.UiId -> Model -> ( Model, OutMsg )
onClick event id model =
    lookIfWanted (clicked event id model)


clicked : App.Event GoGame.Types.UiId -> GoGame.Types.UiId -> Model -> ( Model, OutMsg )
clicked event id model =
    case id of
        GoGame.Types.ChooseLevel level ->
            ( { model | level = level }, NoOutMsg )

        GoGame.Types.ChooseSide side ->
            ( { model
                | side = side
                , handicap =
                    if side == Just GoGame.Rules.White then
                        0

                    else
                        model.handicap
              }
            , NoOutMsg
            )

        GoGame.Types.ChooseRules rules ->
            ( { model | rules = rules }, NoOutMsg )

        GoGame.Types.ChooseHandicap handicap ->
            ( { model
                | handicap = handicap
                , side =
                    if handicap > 1 then
                        Just GoGame.Rules.Black

                    else
                        model.side
              }
            , NoOutMsg
            )

        GoGame.Types.StartGame ->
            start (millisOf event) model

        GoGame.Types.Intersection point ->
            clickedPoint (millisOf event) point model

        GoGame.Types.PassTurn ->
            case model.game of
                Just game ->
                    playerMoves (millisOf event) GoGame.Rules.Pass (browse -game.browsing game) model

                Nothing ->
                    ( model, NoOutMsg )

        GoGame.Types.TakeBack ->
            case model.game of
                Just game ->
                    if game.phase == Playing && takeBackCount game /= Nothing then
                        computerToMove { model | game = Just (takeBack game) }

                    else
                        ( model, NoOutMsg )

                Nothing ->
                    ( model, NoOutMsg )

        GoGame.Types.Hint ->
            ( changeGame
                (\game ->
                    if hintable game then
                        { game | hint = not game.hint }

                    else
                        game
                )
                model
            , NoOutMsg
            )

        GoGame.Types.Estimate ->
            ( { model | showEstimate = not model.showEstimate }, NoOutMsg )

        GoGame.Types.Resign ->
            ( changeGame
                (\game ->
                    if game.phase /= Playing then
                        game

                    else if game.confirmResign then
                        { game
                            | phase = Resigned
                            , confirmResign = False
                            , thinking = Nothing
                            , hint = False
                            , browsing = 0
                        }

                    else
                        { game | confirmResign = True }
                )
                model
            , NoOutMsg
            )

        GoGame.Types.CancelResign ->
            ( changeGame (\game -> { game | confirmResign = False }) model, NoOutMsg )

        GoGame.Types.PlayOn ->
            playOn model

        GoGame.Types.NewGame ->
            ( { model | game = Nothing }, NoOutMsg )

        GoGame.Types.Earlier ->
            ( changeGame (browse 1) model, NoOutMsg )

        GoGame.Types.Later ->
            ( changeGame (browse -1) model, NoOutMsg )

        GoGame.Types.Present ->
            ( changeGame (\game -> browse -game.browsing game) model, NoOutMsg )


clickedPoint : Int -> GoGame.Rules.Point -> Model -> ( Model, OutMsg )
clickedPoint now ((GoGame.Rules.Point index) as point) model =
    case model.game of
        Just game ->
            if game.browsing > 0 then
                ( model, NoOutMsg )

            else
                case game.phase of
                    Counted judgement ->
                        let
                            chain =
                                GoGame.Rules.chainAt game.position.stones point

                            change =
                                if Set.member index judgement.dead then
                                    Set.remove

                                else
                                    Set.insert

                            after =
                                List.foldl
                                    (\(GoGame.Rules.Point stone) set -> change stone set)
                                    judgement.dead
                                    chain.stones
                        in
                        ( { model | game = Just { game | phase = Counted { judgement | dead = after } } }, NoOutMsg )

                    Playing ->
                        if game.position.turn /= game.side && game.thinking == Nothing then
                            -- The computer's move didn't come (a worker failed): ask again.
                            computerToMove model

                        else
                            playerMoves now (GoGame.Rules.Play point) game model

                    Counting ->
                        if game.thinking == Nothing then
                            ask ForCount game model

                        else
                            ( model, NoOutMsg )

                    Resigned ->
                        ( model, NoOutMsg )

        Nothing ->
            ( model, NoOutMsg )


{-| The buttons say their keys. Besides those there are the arrows, Home and End for going
through the moves, Escape, and Ctrl+Z or Backspace for taking back.
-}
onKey : App.Event GoGame.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
onKey event press model =
    lookIfWanted (keyPressed event press model)


keyPressed : App.Event GoGame.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
keyPressed event { key, repeat } model =
    case key of
        Keyboard.ArrowLeft ->
            clicked event GoGame.Types.Earlier model

        Keyboard.ArrowRight ->
            clicked event GoGame.Types.Later model

        Keyboard.Home ->
            ( changeGame (\game -> browse (List.length game.moves) game) model, NoOutMsg )

        Keyboard.End ->
            clicked event GoGame.Types.Present model

        Keyboard.Escape ->
            ( changeGame (\game -> browse -game.browsing { game | hint = False, confirmResign = False }) model
            , NoOutMsg
            )

        _ ->
            if repeat || event.alt then
                ( model, NoOutMsg )

            else
                case buttonOfKey event.ctrl key model of
                    Just id ->
                        clicked event id model

                    Nothing ->
                        ( model, NoOutMsg )


{-| The button a key presses.
-}
buttonOfKey : Bool -> Keyboard.Key -> Model -> Maybe GoGame.Types.UiId
buttonOfKey ctrl key model =
    case model.game of
        Just game ->
            case key of
                Keyboard.Backspace ->
                    Just GoGame.Types.TakeBack

                Keyboard.Character character ->
                    if ctrl then
                        if String.toLower character == "z" then
                            Just GoGame.Types.TakeBack

                        else
                            Nothing

                    else
                        buttonOfLetter (String.toLower character) game

                _ ->
                    Nothing

        Nothing ->
            if key == Keyboard.Enter then
                Just GoGame.Types.StartGame

            else
                Nothing


buttonOfLetter : String -> Game -> Maybe GoGame.Types.UiId
buttonOfLetter letter game =
    case letter of
        "p" ->
            Just GoGame.Types.PassTurn

        "z" ->
            Just GoGame.Types.TakeBack

        "h" ->
            Just GoGame.Types.Hint

        "w" ->
            Just GoGame.Types.Estimate

        "r" ->
            -- R only asks; Y says yes.
            if game.confirmResign then
                Nothing

            else
                Just GoGame.Types.Resign

        "y" ->
            if game.confirmResign then
                Just GoGame.Types.Resign

            else
                Nothing

        "n" ->
            if game.confirmResign then
                Just GoGame.Types.CancelResign

            else if isOver game.phase then
                Just GoGame.Types.NewGame

            else
                Nothing

        "o" ->
            Just GoGame.Types.PlayOn

        _ ->
            Nothing


onSlide : App.Event GoGame.Types.UiId -> GoGame.Types.UiId -> Float -> Model -> ( Model, OutMsg )
onSlide _ _ _ model =
    ( model, NoOutMsg )


onTextInput : App.Event GoGame.Types.UiId -> GoGame.Types.UiId -> String -> Model -> ( Model, OutMsg )
onTextInput _ _ _ model =
    ( model, NoOutMsg )



-- SOUND


{-| A knock for each stone, and notes at a game's start and end (the chess app's sounds).
-}
audio : App.AppAudio Model
audio =
    App.AppAudio soundNow


soundNow : Model -> Audio
soundNow model =
    case model.game of
        Just game ->
            Chess.Sounds.audio game.sounds

        Nothing ->
            Audio.silence



-- VIEW


{-| How big the window can be.
-}
windowSizes : Nonempty Layout.Size
windowSizes =
    Nonempty Layout.FullScreen [ Layout.HalfScreen, Layout.QuarterScreen ]


{-| What drawing the stones takes: last frame's `Ui.lazy` elements, and the display's scale.
-}
type alias Screen =
    { lazyCache : Ui.LazyCache UiId, uiScale : Units.UiScale }


panelWidth : Int
panelWidth =
    220


panelGap : Int
panelGap =
    16


{-| Beside and under the board, for the rows' numbers and the columns' letters.
-}
labelRoom : Int
labelRoom =
    22


view : Screen -> Coord Units.UiPixels -> Model -> Ui.Element UiId
view screen windowSize model =
    App.smallWindow
        { title = "Go", size = windowSize }
        (\size ->
            let
                ( width, height ) =
                    Coord.toTuple size

                cell =
                    max 18
                        (min
                            ((width - panelWidth - panelGap - labelRoom) // GoGame.Rules.size)
                            ((height - labelRoom) // GoGame.Rules.size)
                        )
            in
            Ui.center { size = size }
                (Ui.rowTop panelGap
                    [ boardView screen cell (shownBoard model)
                    , panel model
                    ]
                )
        )


{-| What the board shows.
-}
type alias ShownBoard =
    { position : GoGame.Rules.Position
    , last : Maybe GoGame.Rules.Point
    , -- The points that count for a side, when counting or estimating: how sure, from -1
      -- (White's) to 1 (Black's), by point.
      ground : List Float
    , dead : Set Int
    , -- The points a hint shows, with how much the network likes each beside its favourite.
      hints : List ( GoGame.Rules.Point, Float )
    , -- The side whose stone shows under the mouse over an empty point.
      toPlace : Maybe GoGame.Rules.Side
    }


shownBoard : Model -> ShownBoard
shownBoard model =
    case model.game of
        Nothing ->
            { position = GoGame.Rules.start model.handicap
            , last = Nothing
            , ground = []
            , dead = Set.empty
            , hints = []
            , toPlace = Nothing
            }

        Just game ->
            let
                moves =
                    List.drop game.browsing game.moves

                position =
                    if game.browsing == 0 then
                        game.position

                    else
                        positionAfter game.handicap moves

                -- What was counted, when that is what is shown.
                judgement =
                    case game.phase of
                        Counted found ->
                            if game.browsing == 0 then
                                found

                            else
                                { dead = Set.empty, open = Set.empty }

                        _ ->
                            { dead = Set.empty, open = Set.empty }

                estimated : List Float
                estimated =
                    if model.showEstimate then
                        estimateShown game |> Maybe.map (\( analysis, _ ) -> analysis.ownership) |> Maybe.withDefault []

                    else
                        []
            in
            { position = position
            , last =
                case moves of
                    (GoGame.Rules.Play point) :: _ ->
                        Just point

                    _ ->
                        Nothing
            , ground =
                case game.phase of
                    Counted _ ->
                        if game.browsing == 0 then
                            groundOf (GoGame.Rules.score game.rules judgement position)

                        else
                            estimated

                    Playing ->
                        estimated

                    Counting ->
                        estimated

                    Resigned ->
                        estimated
            , dead = judgement.dead
            , hints =
                if game.hint && hintable game then
                    SeqDict.get (shownCount game) game.looks
                        |> Maybe.map (\analysis -> hintPoints analysis.moves)
                        |> Maybe.withDefault []

                else
                    []
            , toPlace =
                if game.browsing == 0 && playersTurn game then
                    Just game.side

                else
                    Nothing
            }


{-| The points among a hint's moves, each with how much it is liked beside the first move.
Passing has no point.
-}
hintPoints : List ( GoGame.Rules.Move, Float ) -> List ( GoGame.Rules.Point, Float )
hintPoints moves =
    case moves of
        ( _, best ) :: _ ->
            List.filterMap
                (\( move, liked ) ->
                    case move of
                        GoGame.Rules.Play point ->
                            Just ( point, liked / best )

                        GoGame.Rules.Pass ->
                            Nothing
                )
                moves

        [] ->
            []


groundOf : GoGame.Rules.Score -> List Float
groundOf counted_ =
    List.map
        (\owner ->
            case owner of
                Just GoGame.Rules.Black ->
                    1

                Just GoGame.Rules.White ->
                    -1

                Nothing ->
                    0
        )
        (List.filterMap
            (\(GoGame.Rules.Point index) -> ownerAt index counted_)
            GoGame.Rules.boardPoints
        )


ownerAt : Int -> GoGame.Rules.Score -> Maybe (Maybe GoGame.Rules.Side)
ownerAt index counted_ =
    Array.get index counted_.owners


boardView : Screen -> Int -> ShownBoard -> Ui.Element UiId
boardView screen cell shown =
    let
        side =
            cell * GoGame.Rules.size

        ground =
            Array.fromList shown.ground

        points =
            List.map
                (\((GoGame.Rules.Point index) as point) ->
                    ( Coord.xy (GoGame.Rules.x point * cell) (GoGame.Rules.y point * cell)
                    , pointView screen cell shown (Array.get index ground) point
                    )
                )
                GoGame.Rules.boardPoints

        rowLabel row =
            ( Coord.xy 0 (row * cell + (cell - 22) // 2)
            , Ui.colorText Color.dimTextColor (String.fromInt (GoGame.Rules.size - row))
            )

        columnLabel column =
            ( Coord.xy (labelRoom + column * cell + (cell - 8) // 2) side
            , Ui.colorText Color.dimTextColor (String.left 1 (GoGame.Rules.pointName (GoGame.Rules.point column 0)))
            )

        indices =
            List.range 0 (GoGame.Rules.size - 1)
    in
    Ui.inFront
        (( Coord.xy labelRoom 0
         , Ui.inFront (( Coord.origin, lines cell ) :: points)
         )
            :: List.map rowLabel indices
            ++ List.map columnLabel indices
        )


{-| The wood with its grid and the marked points.
-}
lines : Int -> Ui.Element UiId
lines cell =
    let
        side =
            cell * GoGame.Rules.size

        area =
            Coord.xy side side

        clip =
            { topLeft = Coord.origin, bottomRight = area }

        width =
            max 1 (cell // 30)

        first =
            cell // 2

        length =
            cell * (GoGame.Rules.size - 1) + width

        line index =
            let
                along =
                    first + index * cell
            in
            Sprite.rectangle Color.goLineColor clip (Coord.xy first along) (Coord.xy length width)
                ++ Sprite.rectangle Color.goLineColor clip (Coord.xy along first) (Coord.xy width length)

        dot ( column, row ) =
            Sprite.circle Color.goLineColor
                1
                ( toFloat (first + column * cell) + toFloat width / 2
                , toFloat (first + row * cell) + toFloat width / 2
                )
                (toFloat (max 2 (cell // 11)))
    in
    Ui.triangles
        { size = area
        , triangles =
            Sprite.rectangle Color.goBoardColor clip Coord.origin area
                ++ List.concatMap line (List.range 0 (GoGame.Rules.size - 1))
                ++ List.concatMap dot [ ( 3, 3 ), ( 9, 3 ), ( 6, 6 ), ( 3, 9 ), ( 9, 9 ) ]
        }


pointView : Screen -> Int -> ShownBoard -> Maybe Float -> GoGame.Rules.Point -> Ui.Element UiId
pointView screen cell shown ground ((GoGame.Rules.Point index) as point) =
    let
        id =
            UiId.GoGame (GoGame.Types.Intersection point)

        area =
            Coord.xy cell cell

        clip =
            { topLeft = Coord.origin, bottomRight = area }

        stone =
            GoGame.Rules.stoneAt point shown.position

        isDead =
            Set.member index shown.dead

        diameter =
            cell - 2

        stoneLayer : GoGame.Rules.Side -> Color -> ( Coord Units.UiPixels, Ui.Element UiId )
        stoneLayer side tint =
            ( Coord.xy 1 1, Ui.lazy4 screen.lazyCache stoneView screen.uiScale diameter tint side )

        marker : Color -> Int -> ( Coord Units.UiPixels, Ui.Element UiId )
        marker color across =
            ( Coord.xy ((cell - across) // 2) ((cell - across) // 2)
            , Ui.triangles
                { size = Coord.xy across across
                , triangles =
                    Sprite.circle color 1 ( toFloat across / 2, toFloat across / 2 ) (toFloat across / 2)
                }
            )

        groundSquare amount =
            let
                across =
                    max 4 (round (abs amount * toFloat cell / 3))

                color =
                    if amount > 0 then
                        Color.goBlackStoneColor

                    else
                        Color.goWhiteStoneColor

                offset =
                    (cell - across) // 2
            in
            ( Coord.origin
            , Ui.triangles
                { size = area
                , triangles = Sprite.rectangle color clip (Coord.xy offset offset) (Coord.xy across across)
                }
            )

        layers =
            List.concat
                [ [ ( Coord.origin, Ui.triangles { size = area, triangles = [] } ) ]
                , case stone of
                    Just side ->
                        [ stoneLayer side
                            (if isDead then
                                Color.whiteWithAlpha 0.45

                             else
                                Color.white
                            )
                        ]

                    Nothing ->
                        []
                , case ground of
                    Just amount ->
                        if abs amount > 0.35 && (stone == Nothing || isDead) then
                            [ groundSquare amount ]

                        else
                            []

                    Nothing ->
                        []
                , case List.filter (\( at, _ ) -> at == point) shown.hints of
                    ( _, liked ) :: _ ->
                        -- The area shows how much the move is liked.
                        let
                            across =
                                max (cell // 4) (round (0.78 * toFloat cell * sqrt liked))

                            offset =
                                (cell - across) // 2
                        in
                        [ ( Coord.xy offset offset
                          , Ui.lazy3 screen.lazyCache hintView screen.uiScale across Color.goHintColor
                          )
                        ]

                    [] ->
                        []
                , if shown.last == Just point then
                    [ marker Color.goMarkColor (max 6 (cell // 4)) ]

                  else
                    []
                ]

        element : Ui.Element UiId
        element =
            Ui.elWithId id { pad = Ui.noPadding, style = Ui.NoBorderOrFill } (Ui.inFront layers)
    in
    case ( stone, shown.toPlace ) of
        ( Nothing, Just side ) ->
            Ui.showOnHover id
                ( Coord.origin
                , Ui.inFront [ stoneLayer side (Color.whiteWithAlpha 0.5) ]
                )
                element

        _ ->
            element


{-| A stone this wide, filled and edged; `tint` makes it see-through.
-}
stoneView : Units.UiScale -> Int -> Color -> GoGame.Rules.Side -> Ui.Element UiId
stoneView uiScale width tint side =
    let
        ( edge, fill, shine ) =
            case side of
                GoGame.Rules.Black ->
                    ( Color.goBlackStoneEdgeColor, Color.goBlackStoneColor, Color.goBlackStoneShineColor )

                GoGame.Rules.White ->
                    ( Color.goWhiteStoneEdgeColor, Color.goWhiteStoneColor, Color.goWhiteStoneShineColor )

        circle color ( cx, cy ) radius =
            { color = color, paths = [ circleNodes cx cy radius ], modifiers = [] }
    in
    Drawing.smoothLayers { width = width, tint = tint, uiScale = uiScale }
        [ circle edge ( 128, 128 ) 127
        , circle fill ( 128, 128 ) 119
        , circle shine ( 98, 92 ) 30
        ]


{-| A circle of a hint.
-}
hintView : Units.UiScale -> Int -> Color -> Ui.Element UiId
hintView uiScale width color =
    Drawing.smoothLayers { width = width, tint = Color.white, uiScale = uiScale }
        [ { color = color, paths = [ circleNodes 128 128 127 ], modifiers = [] } ]


{-| A circle as the four curves that come closest to it, in a drawing's 256 units.
-}
circleNodes : Float -> Float -> Float -> List VectorEditor.Shape.Node
circleNodes cx cy radius =
    let
        handle =
            0.5523 * radius

        node x y px py nx ny =
            { position = { x = x, y = y }, handlePrevious = { x = px, y = py }, handleNext = { x = nx, y = ny } }
    in
    [ node (cx + radius) cy 0 -handle 0 handle
    , node cx (cy + radius) handle 0 -handle 0
    , node (cx - radius) cy 0 handle 0 -handle
    , node cx (cy - radius) -handle 0 handle 0
    ]



-- THE PANEL


panel : Model -> Ui.Element UiId
panel model =
    case model.game of
        Just game ->
            gamePanel model.showEstimate game

        Nothing ->
            setupPanel model


paragraph : Color -> String -> Ui.Element id
paragraph color string =
    Ui.customTextWrapped App.bodySize
        (Units.ui panelWidth)
        [ { text = string, color = color, font = App.sans, decorations = [], link = Nothing } ]


button : GoGame.Types.UiId -> String -> Ui.Element UiId
button id label =
    Ui.button { id = UiId.GoGame id, pad = Ui.padXY 8 3 } (Ui.text label)


setupPanel : Model -> Ui.Element UiId
setupPanel model =
    let
        choice : GoGame.Types.UiId -> Bool -> String -> Ui.RadioOption UiId
        choice id isChosen label =
            { id = UiId.GoGame id, isSelected = isChosen, label = Ui.text label }

        level value =
            choice (GoGame.Types.ChooseLevel value) (model.level == value) (GoGame.Bot.levelName value)

        side value label =
            choice (GoGame.Types.ChooseSide value) (model.side == value) label

        head value label =
            choice (GoGame.Types.ChooseHandicap value) (model.handicap == value) label

        ruleset value label =
            choice (GoGame.Types.ChooseRules value) (model.rules == value) label
    in
    Ui.column 6
        [ Ui.text "Play the computer"
        , paragraph
            Color.dimTextColor
            "It is a small neural network (KataGo's) running on this computer. Even Easy plays sensibly."
        , Ui.radioRows (Ui.padXY 6 3)
            [ List.map level (List.take 2 GoGame.Bot.levels)
            , List.map level (List.drop 2 GoGame.Bot.levels)
            ]
        , paragraph Color.dimTextColor "Rules"
        , Ui.radioRow (Ui.padXY 6 3)
            [ ruleset GoGame.Rules.Chinese "Chinese"
            , ruleset GoGame.Rules.Japanese "Japanese"
            ]
        , paragraph Color.dimTextColor
            (case model.rules of
                GoGame.Rules.Chinese ->
                    "Your stones and the points they surround count."

                GoGame.Rules.Japanese ->
                    "Points you surround and stones you take count, so filling your own ground costs points."
            )
        , paragraph Color.dimTextColor "You play"
        , Ui.radioRow (Ui.padXY 6 3)
            [ side Nothing "Either"
            , side (Just GoGame.Rules.Black) "Black"
            , side (Just GoGame.Rules.White) "White"
            ]
        , paragraph Color.dimTextColor "Head start: stones you have down before the computer moves"
        , Ui.radioRows (Ui.padXY 6 3)
            [ [ head 0 "None", head 2 "2", head 3 "3" ]
            , [ head 4 "4", head 6 "6", head 9 "9" ]
            ]
        , button GoGame.Types.StartGame "Start (Enter)"
        ]


rulesName : GoGame.Rules.Ruleset -> String
rulesName rules =
    case rules of
        GoGame.Rules.Chinese ->
            "Chinese"

        GoGame.Rules.Japanese ->
            "Japanese"


sideName : GoGame.Rules.Side -> String
sideName side =
    case side of
        GoGame.Rules.Black ->
            "Black"

        GoGame.Rules.White ->
            "White"


{-| Such as "6.5", or "7" for a whole number.
-}
pointsText : Float -> String
pointsText amount =
    let
        halves =
            round (amount * 2)
    in
    String.fromInt (halves // 2)
        ++ (if modBy 2 halves == 1 then
                ".5"

            else
                ""
           )


gamePanel : Bool -> Game -> Ui.Element UiId
gamePanel showEstimate game =
    let
        ( yours, theirs ) =
            case game.side of
                GoGame.Rules.Black ->
                    ( game.position.blackTook, game.position.whiteTook )

                GoGame.Rules.White ->
                    ( game.position.whiteTook, game.position.blackTook )

        moveCount =
            List.length game.moves
    in
    Ui.column 8
        [ Ui.text
            ("Computer: " ++ sideName (GoGame.Rules.other game.side) ++ " (" ++ GoGame.Bot.levelName game.level ++ ")")
        , Ui.text ("You: " ++ sideName game.side)
        , paragraph Color.dimTextColor
            (rulesName game.rules
                ++ " rules. Stones taken: you "
                ++ String.fromInt yours
                ++ ", computer "
                ++ String.fromInt theirs
                ++ ". White gets "
                ++ pointsText (GoGame.Rules.komi game.rules game.handicap)
                ++ " points."
            )
        , paragraph Color.textColor (statusText game)
        , case game.phase of
            Counted judgement ->
                scoreView game judgement

            Counting ->
                Ui.empty

            Resigned ->
                button GoGame.Types.NewGame "New game (N)"

            Playing ->
                playingButtons game
        , analysisView showEstimate game
        , if moveCount > 0 then
            Ui.column 4
                [ Ui.colorText Color.dimTextColor
                    (if game.browsing > 0 then
                        "Move " ++ String.fromInt (moveCount - game.browsing) ++ " of " ++ String.fromInt moveCount

                     else
                        "Move " ++ String.fromInt moveCount
                    )
                , Ui.row 6
                    [ button GoGame.Types.Earlier "← Back"
                    , button GoGame.Types.Later "Forward →"
                    ]
                , if game.browsing > 0 then
                    button GoGame.Types.Present "Now (End)"

                  else
                    Ui.empty
                ]

          else
            Ui.empty
        ]


playingButtons : Game -> Ui.Element UiId
playingButtons game =
    if game.confirmResign then
        Ui.row 6
            [ button GoGame.Types.Resign "Yes, resign (Y)"
            , button GoGame.Types.CancelResign "No (N)"
            ]

    else
        Ui.column 6
            [ Ui.row 6
                [ button GoGame.Types.PassTurn "Pass (P)"
                , case takeBackCount game of
                    Just _ ->
                        button GoGame.Types.TakeBack "Take back (Z)"

                    Nothing ->
                        Ui.empty
                ]
            , button GoGame.Types.Resign "Resign (R)"
            ]


{-| The hint and who is ahead, both about the position the board shows.
-}
analysisView : Bool -> Game -> Ui.Element UiId
analysisView showEstimate game =
    Ui.column 6
        [ if game.phase == Playing || game.browsing > 0 then
            button GoGame.Types.Hint "Hint (H)"

          else
            Ui.empty
        , Ui.checkbox
            { id = UiId.GoGame GoGame.Types.Estimate, pad = Ui.padXY 8 3, isChecked = showEstimate }
            (Ui.text "Who is ahead (W)")
        , -- The score says it for a game that is over.
          if showEstimate && not (isCounted game.phase && game.browsing == 0) then
            case estimateShown game of
                Just ( analysis, isOfPositionShown ) ->
                    paragraph
                        (if isOfPositionShown then
                            Color.textColor

                         else
                            Color.dimTextColor
                        )
                        (estimateText game.side analysis)

                Nothing ->
                    paragraph Color.dimTextColor "Looking at the board..."

          else
            Ui.empty
        ]


scoreView : Game -> Judgement -> Ui.Element UiId
scoreView game judgement =
    let
        total =
            GoGame.Rules.score game.rules judgement game.position

        komi =
            GoGame.Rules.komi game.rules game.handicap

        white =
            toFloat total.white + komi

        ahead =
            toFloat total.black - white

        ( winner, margin ) =
            if ahead > 0 then
                ( GoGame.Rules.Black, ahead )

            else
                ( GoGame.Rules.White, -ahead )

        -- Such as "40 (35 surrounded, 5 taken)": Chinese rules don't count the stones taken.
        parts points prisoners =
            case game.rules of
                GoGame.Rules.Chinese ->
                    String.fromInt points

                GoGame.Rules.Japanese ->
                    String.fromInt points
                        ++ " ("
                        ++ String.fromInt (points - prisoners)
                        ++ " surrounded, "
                        ++ String.fromInt prisoners
                        ++ " taken)"
    in
    Ui.column 6
        [ paragraph Color.textColor ("Black " ++ parts total.black total.blackPrisoners)
        , paragraph Color.textColor ("White " ++ parts total.white total.whitePrisoners ++ " + " ++ pointsText komi)
        , Ui.bigText
            (if ahead == 0 then
                "A draw"

             else if winner == game.side then
                "You win by " ++ pointsText margin

             else
                "You lose by " ++ pointsText margin
            )
        , paragraph Color.dimTextColor "Faded stones count as lost. Click a group to change that."
        , Ui.row 6
            [ button GoGame.Types.PlayOn "Play on (O)"
            , button GoGame.Types.NewGame "New game (N)"
            ]
        ]


statusText : Game -> String
statusText game =
    case game.phase of
        Counting ->
            if game.thinking == Nothing then
                "Both passed. Click the board to count again."

            else
                "Both passed. Counting..."

        Counted _ ->
            if game.browsing > 0 then
                lookingBackText game

            else
                "The game is over."

        Resigned ->
            if game.browsing > 0 then
                lookingBackText game

            else
                "You resigned."

        Playing ->
            if game.browsing > 0 then
                lookingBackText game

            else
                playingText game


lookingBackText : Game -> String
lookingBackText game =
    if game.hint then
        hintText game

    else
        "Looking at an earlier move."


{-| What to say while the game goes on, at the position now.
-}
playingText : Game -> String
playingText game =
    case game.thinking of
        Just thinking ->
            case thinking.purpose of
                ForMove ->
                    "The computer is thinking..."

                ForCount ->
                    "Counting..."

        Nothing ->
            if game.position.turn /= game.side then
                "The computer's move didn't come. Click the board to ask again."

            else
                refusedOrHint game


{-| What to say on the player's turn.
-}
refusedOrHint : Game -> String
refusedOrHint game =
    case game.refused of
        Just GoGame.Rules.Ko ->
            "Ko: you can't take that stone back yet. Play somewhere else first."

        Just GoGame.Rules.Suicide ->
            "A stone there would have no free point beside it."

        Just GoGame.Rules.Occupied ->
            "There is a stone there already."

        Nothing ->
            if game.hint then
                hintText game

            else
                case game.moves of
                    GoGame.Rules.Pass :: _ ->
                        "The computer passed. Pass too to end the game."

                    _ ->
                        "Your turn."


{-| The moves of the hint for the position shown, the best first: the circles can't say
which of two alike is better, or show passing.
-}
hintText : Game -> String
hintText game =
    case SeqDict.get (shownCount game) game.looks of
        Just analysis ->
            let
                names =
                    List.map
                        (\( move, _ ) ->
                            case move of
                                GoGame.Rules.Play at ->
                                    GoGame.Rules.pointName at

                                GoGame.Rules.Pass ->
                                    "pass"
                        )
                        analysis.moves

                turn =
                    if game.browsing == 0 then
                        game.position.turn

                    else
                        (positionAfter game.handicap (List.drop game.browsing game.moves)).turn
            in
            if turn == game.side then
                case names of
                    [ only ] ->
                        "Hint: " ++ only ++ "."

                    _ ->
                        "Hint, best first: " ++ String.join ", " names ++ "."

            else
                "Best for " ++ sideName turn ++ ": " ++ String.join ", " names ++ "."

        Nothing ->
            "Looking for good moves..."


estimateText : GoGame.Rules.Side -> GoGame.Bot.Analysis -> String
estimateText side analysis =
    let
        lead =
            case side of
                GoGame.Rules.Black ->
                    analysis.blackLead

                GoGame.Rules.White ->
                    -analysis.blackLead

        chance =
            case side of
                GoGame.Rules.Black ->
                    analysis.blackWins

                GoGame.Rules.White ->
                    1 - analysis.blackWins
    in
    (if lead >= 0.5 then
        "You're ahead by about " ++ pointsText lead

     else if lead <= -0.5 then
        "You're behind by about " ++ pointsText -lead

     else
        "It's even"
    )
        ++ " (win chance "
        ++ String.fromInt (round (chance * 100))
        ++ "%)."
