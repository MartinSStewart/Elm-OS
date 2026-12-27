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
    , -- The job of a worker that is being waited for.
      thinking : Maybe Thinking
    , hint : Maybe GoGame.Rules.Move
    , estimate : Maybe GoGame.Bot.Analysis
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
    | ForHint
    | ForEstimate
    | ForCount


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
            , hint = Nothing
            , estimate = Nothing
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
    , Judge id
        { rules = game.rules
        , handicap = game.handicap
        , moves = List.reverse game.moves
        , komi = GoGame.Rules.komi game.rules game.handicap
        }
    )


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
                                (if position.blackTook > game.position.blackTook || position.whiteTook > game.position.whiteTook then
                                    Chess.Sounds.Captured

                                 else
                                    Chess.Sounds.Moved
                                )
            in
            { game
                | moves = move :: game.moves
                , position = position
                , thinking = Nothing
                , hint = Nothing
                , estimate = Nothing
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
                    if thinking.id /= id then
                        ( model, NoOutMsg )

                    else
                        case answer of
                            Just analysis ->
                                ( answered now thinking.purpose analysis { game | thinking = Nothing } model, NoOutMsg )

                            Nothing ->
                                -- The network's file couldn't be read, which is a bug.
                                ( { model | game = Just { game | thinking = Nothing } }, NoOutMsg )

                Nothing ->
                    ( model, NoOutMsg )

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

        ForHint ->
            { model | game = Just { game | hint = Maybe.map Tuple.first (List.head analysis.moves) } }

        ForEstimate ->
            { model | game = Just { game | estimate = Just analysis } }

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
    { game
        | moves = moves
        , position = positionAfter game.handicap moves
        , thinking = Nothing
        , hint = Nothing
        , estimate = Nothing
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
            computerToMove { model | game = Just (rewound (toPlayer game.moves) game) }

        Nothing ->
            ( model, NoOutMsg )


browse : Int -> Game -> Game
browse by game =
    { game | browsing = clamp 0 (List.length game.moves) (game.browsing + by) }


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
    case id of
        GoGame.Types.AppFrame ->
            ( model, NoOutMsg )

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
                    playerMoves (millisOf event) GoGame.Rules.Pass { game | browsing = 0 } model

                Nothing ->
                    ( model, NoOutMsg )

        GoGame.Types.TakeBack ->
            case model.game of
                Just game ->
                    computerToMove { model | game = Just (takeBack game) }

                Nothing ->
                    ( model, NoOutMsg )

        GoGame.Types.Hint ->
            case model.game of
                Just game ->
                    if canAsk game then
                        ask ForHint { game | browsing = 0, estimate = Nothing } model

                    else
                        ( model, NoOutMsg )

                Nothing ->
                    ( model, NoOutMsg )

        GoGame.Types.Estimate ->
            case model.game of
                Just game ->
                    if game.estimate /= Nothing then
                        ( changeGame (\shown -> { shown | estimate = Nothing }) model, NoOutMsg )

                    else if canAsk game then
                        ask ForEstimate { game | browsing = 0, hint = Nothing } model

                    else
                        ( model, NoOutMsg )

                Nothing ->
                    ( model, NoOutMsg )

        GoGame.Types.Resign ->
            ( changeGame
                (\game ->
                    if game.confirmResign then
                        { game | phase = Resigned, confirmResign = False, thinking = Nothing, browsing = 0 }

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
            ( changeGame (\game -> { game | browsing = 0 }) model, NoOutMsg )


{-| Whether the player can ask for a hint or an estimate now.
-}
canAsk : Game -> Bool
canAsk game =
    game.phase == Playing && game.position.turn == game.side && game.thinking == Nothing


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
                                List.foldl (\(GoGame.Rules.Point stone) set -> change stone set) judgement.dead chain.stones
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


onKey : App.Event GoGame.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
onKey event { key, repeat } model =
    case key of
        Keyboard.ArrowLeft ->
            onClick event GoGame.Types.Earlier model

        Keyboard.ArrowRight ->
            onClick event GoGame.Types.Later model

        Keyboard.Escape ->
            ( changeGame (\game -> { game | hint = Nothing, estimate = Nothing, confirmResign = False, browsing = 0 }) model, NoOutMsg )

        Keyboard.Character character ->
            if repeat then
                ( model, NoOutMsg )

            else if event.ctrl then
                if String.toLower character == "z" then
                    onClick event GoGame.Types.TakeBack model

                else
                    ( model, NoOutMsg )

            else
                case String.toLower character of
                    "p" ->
                        onClick event GoGame.Types.PassTurn model

                    "h" ->
                        onClick event GoGame.Types.Hint model

                    _ ->
                        ( model, NoOutMsg )

        _ ->
            ( model, NoOutMsg )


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
        { id = UiId.GoGame GoGame.Types.AppFrame, title = "Go", size = windowSize }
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
    , hint : Maybe GoGame.Rules.Point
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
            , hint = Nothing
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
            in
            { position = position
            , last =
                case moves of
                    (GoGame.Rules.Play point) :: _ ->
                        Just point

                    _ ->
                        Nothing
            , ground =
                if game.browsing > 0 then
                    []

                else
                    case ( game.phase, game.estimate ) of
                        ( Counted _, _ ) ->
                            groundOf (GoGame.Rules.score game.rules judgement position)

                        ( Playing, Just analysis ) ->
                            analysis.ownership

                        _ ->
                            []
            , dead = judgement.dead
            , hint =
                case game.hint of
                    Just (GoGame.Rules.Play point) ->
                        if game.browsing == 0 then
                            Just point

                        else
                            Nothing

                    _ ->
                        Nothing
            , toPlace =
                if game.browsing == 0 && canAsk game then
                    Just game.side

                else
                    Nothing
            }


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
                ( toFloat (first + column * cell) + toFloat width / 2, toFloat (first + row * cell) + toFloat width / 2 )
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
                , if shown.hint == Just point then
                    [ marker Color.goHintColor (max 8 (cell // 2)) ]

                  else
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
            { color = color, paths = [ circleNodes cx cy radius ] }
    in
    Drawing.smoothLayers { width = width, tint = tint, uiScale = uiScale }
        [ circle edge ( 128, 128 ) 127
        , circle fill ( 128, 128 ) 119
        , circle shine ( 98, 92 ) 30
        ]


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
            gamePanel game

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
        , paragraph Color.dimTextColor "It is a small neural network (KataGo's) running on this computer. Even Easy plays sensibly."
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
        , button GoGame.Types.StartGame "Start"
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


gamePanel : Game -> Ui.Element UiId
gamePanel game =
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
        [ Ui.text ("Computer: " ++ sideName (GoGame.Rules.other game.side) ++ " (" ++ GoGame.Bot.levelName game.level ++ ")")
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
                button GoGame.Types.NewGame "New game"

            Playing ->
                playingButtons game
        , if moveCount > 0 then
            Ui.column 4
                [ Ui.colorText Color.dimTextColor
                    (if game.browsing > 0 then
                        "Move " ++ String.fromInt (moveCount - game.browsing) ++ " of " ++ String.fromInt moveCount

                     else
                        "Move " ++ String.fromInt moveCount
                    )
                , Ui.row 6
                    [ button GoGame.Types.Earlier "Back"
                    , button GoGame.Types.Later "Forward"
                    , if game.browsing > 0 then
                        button GoGame.Types.Present "Now"

                      else
                        Ui.empty
                    ]
                ]

          else
            Ui.empty
        ]


playingButtons : Game -> Ui.Element UiId
playingButtons game =
    if game.confirmResign then
        Ui.row 6
            [ button GoGame.Types.Resign "Yes, resign"
            , button GoGame.Types.CancelResign "No"
            ]

    else
        Ui.column 6
            [ Ui.row 6
                [ button GoGame.Types.PassTurn "Pass"
                , case takeBackCount game of
                    Just _ ->
                        button GoGame.Types.TakeBack "Take back"

                    Nothing ->
                        Ui.empty
                ]
            , Ui.row 6
                [ button GoGame.Types.Hint "Hint"
                , button GoGame.Types.Estimate
                    (if game.estimate == Nothing then
                        "Who is ahead?"

                     else
                        "Hide estimate"
                    )
                ]
            , button GoGame.Types.Resign "Resign"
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
                    String.fromInt points ++ " (" ++ String.fromInt (points - prisoners) ++ " surrounded, " ++ String.fromInt prisoners ++ " taken)"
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
            [ button GoGame.Types.PlayOn "Play on"
            , button GoGame.Types.NewGame "New game"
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
            "The game is over."

        Resigned ->
            "You resigned."

        Playing ->
            if game.browsing > 0 then
                "Looking at an earlier move."

            else
                playingText game


{-| What to say while the game goes on, at the position now.
-}
playingText : Game -> String
playingText game =
    case game.thinking of
        Just thinking ->
            case thinking.purpose of
                ForMove ->
                    "The computer is thinking..."

                ForHint ->
                    "Looking for a good move..."

                ForEstimate ->
                    "Looking at the board..."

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
            case ( game.hint, game.estimate ) of
                ( Just GoGame.Rules.Pass, _ ) ->
                    "Hint: pass."

                ( Just (GoGame.Rules.Play at), _ ) ->
                    "Hint: " ++ GoGame.Rules.pointName at

                ( Nothing, Just analysis ) ->
                    estimateText game analysis

                ( Nothing, Nothing ) ->
                    case game.moves of
                        GoGame.Rules.Pass :: _ ->
                            "The computer passed. Pass too to end the game."

                        _ ->
                            "Your turn."


estimateText : Game -> GoGame.Bot.Analysis -> String
estimateText game analysis =
    let
        lead =
            case game.side of
                GoGame.Rules.Black ->
                    analysis.blackLead

                GoGame.Rules.White ->
                    -analysis.blackLead

        chance =
            case game.side of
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
