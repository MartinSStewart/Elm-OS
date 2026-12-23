module AtChat.Go exposing
    ( Action(..)
    , ActionWithTime
    , BoardSize(..)
    , DeadContext
    , GroupInfo
    , KomiHalfPoints(..)
    , LocalChange(..)
    , Phase(..)
    , PublicGoMatchResponse
    , Shared
    , Snapshot
    , Stone(..)
    , TimeControl
    , ValidatedSetup
    , actualTimeLeft
    , applyIncrement
    , boardSizeToInt
    , computeScore
    , currentSnapshot
    , cycleOwner
    , cycleTerritory
    , findRegion
    , floodFill
    , foldActions
    , gameDeadContext
    , groupAt
    , handicapPositions
    , hasTimeToDoAction
    , initShared
    , isStoneDead
    , joinedUser
    , komiHalfPointsToFloat
    , neighbors
    , otherStone
    , performPass
    , regionFlood
    , tryPlace
    , updateAction
    )

import Array exposing (Array)
import AtChat.Effect.Time as Time
import AtChat.Id as Id exposing (Id, UserId)
import AtChat.List.Extra
import AtChat.User as User exposing (FrontendUser)
import Dict exposing (Dict)
import Duration exposing (Duration)
import Quantity
import Set exposing (Set)


type alias PublicGoMatchResponse =
    { setup : ValidatedSetup
    , actions : Array ActionWithTime
    , creatorUser : FrontendUser
    , joinedUser : Maybe FrontendUser
    }


type Stone
    = Black
    | White


{-| OpaqueVariants
-}
type Phase
    = Playing { previousPlayerPassed : Bool }
    | Marking
    | Confirming
    | Scored { blackScore : Float, whiteScore : Float }


type alias Snapshot =
    { board : Dict ( Int, Int ) Stone
    , currentPlayer : Stone
    , blackCaptures : Int
    , whiteCaptures : Int
    }


type alias TimeControl =
    { mainTime : Duration
    , increment : Duration
    }


type alias Shared =
    { board : Dict ( Int, Int ) Stone
    , lastMove : Maybe ( Int, Int )
    , blackCaptures : Int
    , whiteCaptures : Int
    , territoryMarks : Dict ( Int, Int ) Stone
    , currentPlayer : Stone
    , phase : Phase
    , lastAction : Maybe Time.Posix
    , timeLeft : Maybe { white : Duration, black : Duration }
    , history : List Snapshot
    , joinedUserId : Maybe (Id UserId)

    -- How many turn-consuming actions (stone placements and passes) have happened. The clocks
    -- only start counting down once both players have moved, i.e. turnCount reaches 2.
    , turnCount : Int
    }


{-| OpaqueVariants
-}
type BoardSize
    = BoardSize Int


boardSizeToInt : BoardSize -> Int
boardSizeToInt (BoardSize a) =
    a


type alias ValidatedSetup =
    { width : BoardSize
    , height : BoardSize
    , handicap : Int
    , komiHalfPoints : KomiHalfPoints
    , timeControl : Maybe TimeControl
    , createdBy : Id UserId
    , gameCreatorPlayingAs : Stone
    }


type KomiHalfPoints
    = KomiHalfPoints Int


komiHalfPointsToFloat : KomiHalfPoints -> Float
komiHalfPointsToFloat (KomiHalfPoints a) =
    toFloat a / 2


handicapPositions : ValidatedSetup -> List ( Int, Int )
handicapPositions setup =
    let
        width =
            boardSizeToInt setup.width

        height =
            boardSizeToInt setup.height

        margin : Int
        margin =
            if min width height >= 13 then
                3

            else if min width height >= 9 then
                2

            else
                1

        leftX : Int
        leftX =
            margin

        rightX : Int
        rightX =
            width - 1 - margin

        topY : Int
        topY =
            margin

        bottomY : Int
        bottomY =
            height - 1 - margin

        midX : Int
        midX =
            width // 2

        midY : Int
        midY =
            height // 2

        corners : List ( Int, Int )
        corners =
            [ ( leftX, bottomY ), ( rightX, topY ), ( leftX, topY ), ( rightX, bottomY ) ]

        center : ( Int, Int )
        center =
            ( midX, midY )

        positions : List ( Int, Int )
        positions =
            case setup.handicap of
                0 ->
                    []

                1 ->
                    [ ( leftX, bottomY ) ]

                2 ->
                    [ ( leftX, bottomY ), ( rightX, topY ) ]

                3 ->
                    [ ( leftX, bottomY ), ( rightX, topY ), ( leftX, topY ) ]

                4 ->
                    corners

                5 ->
                    corners ++ [ center ]

                6 ->
                    corners ++ [ ( leftX, midY ), ( rightX, midY ) ]

                7 ->
                    corners ++ [ ( leftX, midY ), ( rightX, midY ), center ]

                8 ->
                    corners ++ [ ( leftX, midY ), ( rightX, midY ), ( midX, topY ), ( midX, bottomY ) ]

                _ ->
                    corners ++ [ ( leftX, midY ), ( rightX, midY ), ( midX, topY ), ( midX, bottomY ), center ]
    in
    positions
        |> List.filter (\( x, y ) -> x >= 0 && x < width && y >= 0 && y < height)
        |> Set.fromList
        |> Set.toList


initShared : ValidatedSetup -> Shared
initShared setup =
    let
        positions : List ( Int, Int )
        positions =
            handicapPositions setup

        board : Dict ( Int, Int ) Stone
        board =
            positions
                |> List.map (\p -> ( p, Black ))
                |> Dict.fromList

        startingPlayer : Stone
        startingPlayer =
            if List.isEmpty positions then
                Black

            else
                White
    in
    { timeLeft =
        case setup.timeControl of
            Just tc ->
                Just { white = tc.mainTime, black = tc.mainTime }

            Nothing ->
                Nothing
    , lastAction = Nothing
    , board = board
    , lastMove = Nothing
    , history = []
    , currentPlayer = startingPlayer
    , blackCaptures = 0
    , whiteCaptures = 0
    , phase = Playing { previousPlayerPassed = False }
    , territoryMarks = Dict.empty
    , joinedUserId = Nothing
    , turnCount = 0
    }


type Action
    = PlaceStone Int Int
    | PassTurn
    | MarkTerritory Int Int
    | FinishedMarking
    | AcceptTerritory
    | RejectTerritory
    | Joined (Id UserId)


type alias ActionWithTime =
    { time : Time.Posix, change : Action }


type LocalChange
    = StartMatch Time.Posix ValidatedSetup
    | Action ActionWithTime


otherStone : Stone -> Stone
otherStone stone =
    case stone of
        Black ->
            White

        White ->
            Black


neighbors : ValidatedSetup -> ( Int, Int ) -> List ( Int, Int )
neighbors setup ( x, y ) =
    let
        width =
            boardSizeToInt setup.width

        height =
            boardSizeToInt setup.height
    in
    [ ( x - 1, y ), ( x + 1, y ), ( x, y - 1 ), ( x, y + 1 ) ]
        |> List.filter (\( a, b ) -> a >= 0 && a < width && b >= 0 && b < height)


type alias GroupInfo =
    { stones : Set ( Int, Int )
    , liberties : Set ( Int, Int )
    }


groupAt : ValidatedSetup -> Dict ( Int, Int ) Stone -> ( Int, Int ) -> GroupInfo
groupAt setup board start =
    case Dict.get start board of
        Nothing ->
            { stones = Set.empty, liberties = Set.empty }

        Just stone ->
            floodFill setup board stone [ start ] (Set.singleton start) Set.empty


floodFill :
    ValidatedSetup
    -> Dict ( Int, Int ) Stone
    -> Stone
    -> List ( Int, Int )
    -> Set ( Int, Int )
    -> Set ( Int, Int )
    -> GroupInfo
floodFill setup board stone queue stones liberties =
    case queue of
        [] ->
            { stones = stones, liberties = liberties }

        pos :: rest ->
            let
                ( newQueue, newStones, newLiberties ) =
                    List.foldl
                        (\n ( q, s, l ) ->
                            if Set.member n s then
                                ( q, s, l )

                            else
                                case Dict.get n board of
                                    Nothing ->
                                        ( q, s, Set.insert n l )

                                    Just neighborStone ->
                                        if neighborStone == stone then
                                            ( n :: q, Set.insert n s, l )

                                        else
                                            ( q, s, l )
                        )
                        ( rest, stones, liberties )
                        (neighbors setup pos)
            in
            floodFill setup board stone newQueue newStones newLiberties


findRegion : ValidatedSetup -> Dict ( Int, Int ) Stone -> ( Int, Int ) -> Set ( Int, Int )
findRegion setup board start =
    if Dict.member start board then
        Set.empty

    else
        regionFlood setup board [ start ] (Set.singleton start)


regionFlood :
    ValidatedSetup
    -> Dict ( Int, Int ) Stone
    -> List ( Int, Int )
    -> Set ( Int, Int )
    -> Set ( Int, Int )
regionFlood setup board queue visited =
    case queue of
        [] ->
            visited

        pos :: rest ->
            let
                ( newQueue, newVisited ) =
                    List.foldl
                        (\n ( q, v ) ->
                            if Set.member n v || Dict.member n board then
                                ( q, v )

                            else
                                ( n :: q, Set.insert n v )
                        )
                        ( rest, visited )
                        (neighbors setup pos)
            in
            regionFlood setup board newQueue newVisited


currentSnapshot : Shared -> Snapshot
currentSnapshot model =
    { board = model.board
    , currentPlayer = model.currentPlayer
    , blackCaptures = model.blackCaptures
    , whiteCaptures = model.whiteCaptures
    }


actualTimeLeft : Time.Posix -> Stone -> Stone -> Duration -> Shared -> Duration
actualTimeLeft currentTime player currentPlayer timeLeft model =
    case model.phase of
        Playing _ ->
            -- The clocks only start once both players have made a move, so that the creator's
            -- opening move doesn't start the countdown for an opponent who hasn't joined yet.
            if player == currentPlayer && model.turnCount >= 2 then
                let
                    elapsedTime =
                        Duration.from (Maybe.withDefault currentTime model.lastAction) currentTime
                in
                timeLeft |> Quantity.minus elapsedTime

            else
                timeLeft

        Marking ->
            timeLeft

        Confirming ->
            timeLeft

        Scored _ ->
            timeLeft


applyIncrement : Time.Posix -> ValidatedSetup -> Stone -> Shared -> Shared
applyIncrement currentTime setup mover model =
    case ( setup.timeControl, model.timeLeft ) of
        ( Just tc, Just { white, black } ) ->
            case mover of
                Black ->
                    { model
                        | timeLeft =
                            { white = white
                            , black = actualTimeLeft currentTime Black mover black model |> Quantity.plus tc.increment
                            }
                                |> Just
                        , lastAction = Just currentTime
                        , turnCount = model.turnCount + 1
                    }

                White ->
                    { model
                        | timeLeft =
                            { white = actualTimeLeft currentTime White mover white model |> Quantity.plus tc.increment
                            , black = black
                            }
                                |> Just
                        , lastAction = Just currentTime
                        , turnCount = model.turnCount + 1
                    }

        _ ->
            { model | lastAction = Just currentTime, turnCount = model.turnCount + 1 }


performPass : Time.Posix -> ValidatedSetup -> Shared -> Shared
performPass currentTime setup model =
    case model.phase of
        Playing { previousPlayerPassed } ->
            if previousPlayerPassed then
                applyIncrement
                    currentTime
                    setup
                    model.currentPlayer
                    { model | phase = Marking, currentPlayer = otherStone model.currentPlayer }

            else
                applyIncrement
                    currentTime
                    setup
                    model.currentPlayer
                    { model
                        | currentPlayer = otherStone model.currentPlayer
                        , phase = Playing { previousPlayerPassed = True }
                        , lastMove = Nothing
                    }

        _ ->
            model


tryPlace : ValidatedSetup -> Int -> Int -> Shared -> Result String Shared
tryPlace setup x y model =
    if Dict.member ( x, y ) model.board then
        Err "There's already a stone there"

    else
        let
            stone : Stone
            stone =
                model.currentPlayer

            opponent : Stone
            opponent =
                otherStone stone

            boardWithStone : Dict ( Int, Int ) Stone
            boardWithStone =
                Dict.insert ( x, y ) stone model.board

            ( boardAfterCapture, captured ) =
                List.foldl
                    (\n ( b, captures ) ->
                        case Dict.get n b of
                            Just neighborStone ->
                                if neighborStone == opponent then
                                    let
                                        group : GroupInfo
                                        group =
                                            groupAt setup b n
                                    in
                                    if Set.isEmpty group.liberties then
                                        ( Set.foldl Dict.remove b group.stones
                                        , captures + Set.size group.stones
                                        )

                                    else
                                        ( b, captures )

                                else
                                    ( b, captures )

                            Nothing ->
                                ( b, captures )
                    )
                    ( boardWithStone, 0 )
                    (neighbors setup ( x, y ))

            myGroup : GroupInfo
            myGroup =
                groupAt setup boardAfterCapture ( x, y )

            recentBoards : List (Dict ( Int, Int ) Stone)
            recentBoards =
                List.take 10 model.history |> List.map .board
        in
        if Set.isEmpty myGroup.liberties then
            Err "Suicide move not allowed"

        else if List.member boardAfterCapture recentBoards then
            Err "Move repeats a board state"

        else
            { model
                | board = boardAfterCapture
                , lastMove = Just ( x, y )
                , history = currentSnapshot model :: model.history
                , currentPlayer = opponent
                , blackCaptures =
                    if stone == Black then
                        model.blackCaptures + captured

                    else
                        model.blackCaptures
                , whiteCaptures =
                    if stone == White then
                        model.whiteCaptures + captured

                    else
                        model.whiteCaptures
                , phase = Playing { previousPlayerPassed = False }
            }
                |> Ok


cycleOwner : Maybe Stone -> Maybe Stone
cycleOwner current =
    case current of
        Nothing ->
            Just Black

        Just Black ->
            Just White

        Just White ->
            Nothing


cycleTerritory : ValidatedSetup -> Int -> Int -> Shared -> Shared
cycleTerritory setup x y model =
    if Dict.member ( x, y ) model.board then
        model

    else
        let
            region : Set ( Int, Int )
            region =
                findRegion setup model.board ( x, y )

            currentOwner : Maybe Stone
            currentOwner =
                Set.toList region
                    |> List.head
                    |> Maybe.andThen (\p -> Dict.get p model.territoryMarks)

            newOwner : Maybe Stone
            newOwner =
                cycleOwner currentOwner

            cleared : Dict ( Int, Int ) Stone
            cleared =
                Set.foldl Dict.remove model.territoryMarks region

            newMarks : Dict ( Int, Int ) Stone
            newMarks =
                case newOwner of
                    Just s ->
                        Set.foldl (\p d -> Dict.insert p s d) cleared region

                    Nothing ->
                        cleared
        in
        { model | territoryMarks = newMarks }


computeScore : ValidatedSetup -> Shared -> ( Float, Float )
computeScore setup model =
    let
        ( blackTerritory, whiteTerritory ) =
            Dict.foldl
                (\_ s ( b, w ) ->
                    case s of
                        Black ->
                            ( b + 1, w )

                        White ->
                            ( b, w + 1 )
                )
                ( 0, 0 )
                model.territoryMarks

        ctx : DeadContext
        ctx =
            gameDeadContext setup model

        ( deadBlack, deadWhite ) =
            Dict.foldl
                (\pos stone ( db, dw ) ->
                    if isStoneDead ctx pos stone then
                        case stone of
                            Black ->
                                ( db + 1, dw )

                            White ->
                                ( db, dw + 1 )

                    else
                        ( db, dw )
                )
                ( 0, 0 )
                model.board
    in
    ( toFloat (blackTerritory + model.blackCaptures + 2 * deadWhite)
    , toFloat (whiteTerritory + model.whiteCaptures + 2 * deadBlack) + komiHalfPointsToFloat setup.komiHalfPoints
    )


type alias DeadContext =
    { setup : ValidatedSetup
    , board : Dict ( Int, Int ) Stone
    , territoryMarks : Dict ( Int, Int ) Stone
    }


isStoneDead : DeadContext -> ( Int, Int ) -> Stone -> Bool
isStoneDead ctx pos stone =
    let
        group : GroupInfo
        group =
            groupAt ctx.setup ctx.board pos

        liberties : List ( Int, Int )
        liberties =
            Set.toList group.liberties
    in
    case liberties of
        [] ->
            False

        _ ->
            List.all
                (\lib ->
                    Dict.get lib ctx.territoryMarks == Just (otherStone stone)
                )
                liberties


gameDeadContext : ValidatedSetup -> Shared -> DeadContext
gameDeadContext setup model =
    { setup = setup
    , board = model.board
    , territoryMarks = model.territoryMarks
    }


joinedUser : Array ActionWithTime -> Maybe (Id UserId)
joinedUser array =
    AtChat.List.Extra.findMap
        (\action ->
            case action.change of
                Joined userId ->
                    Just userId

                _ ->
                    Nothing
        )
        (Array.toList array)


foldActions : ValidatedSetup -> Array ActionWithTime -> Shared
foldActions setup actions =
    Array.foldl (updateAction setup) (initShared setup) actions


updateAction : ValidatedSetup -> ActionWithTime -> Shared -> Shared
updateAction setup action model =
    let
        currentPlayer =
            model.currentPlayer
    in
    if hasTimeToDoAction action.time model then
        case action.change of
            PlaceStone x y ->
                case tryPlace setup x y model of
                    Ok model2 ->
                        applyIncrement action.time setup currentPlayer model2

                    Err _ ->
                        model

            PassTurn ->
                performPass action.time setup model

            MarkTerritory x y ->
                cycleTerritory setup x y model

            FinishedMarking ->
                case model.phase of
                    Marking ->
                        { model
                            | phase = Confirming
                            , currentPlayer = otherStone currentPlayer
                            , lastAction = Just action.time
                        }

                    _ ->
                        model

            AcceptTerritory ->
                case model.phase of
                    Confirming ->
                        let
                            ( b, w ) =
                                computeScore setup model
                        in
                        { model
                            | phase =
                                Scored
                                    { blackScore = b
                                    , whiteScore = w
                                    }
                            , lastAction = Just action.time
                        }

                    _ ->
                        model

            RejectTerritory ->
                case model.phase of
                    Confirming ->
                        { model
                            | phase = Playing { previousPlayerPassed = False }
                            , currentPlayer = otherStone currentPlayer
                            , territoryMarks = Dict.empty
                            , lastAction = Just action.time
                        }

                    _ ->
                        model

            Joined userId ->
                case model.joinedUserId of
                    Just _ ->
                        model

                    Nothing ->
                        { model | joinedUserId = Just userId }

    else
        model


hasTimeToDoAction : Time.Posix -> Shared -> Bool
hasTimeToDoAction time model =
    case model.timeLeft of
        Just { black, white } ->
            actualTimeLeft
                time
                model.currentPlayer
                model.currentPlayer
                (case model.currentPlayer of
                    White ->
                        white

                    Black ->
                        black
                )
                model
                |> Quantity.greaterThanZero

        Nothing ->
            True
