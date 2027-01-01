module GoGame.Rules exposing
    ( Chain
    , Move(..)
    , Point(..)
    , Position
    , Refusal(..)
    , Ruleset(..)
    , Score
    , Side(..)
    , area
    , boardPoints
    , chainAt
    , komi
    , neighbours
    , other
    , play
    , point
    , pointName
    , score
    , size
    , start
    , stoneAt
    , x
    , y
    )

{-| Go on a 13x13 board. Suicide isn't allowed, and a stone that was just taken alone can't be
retaken at once (simple ko). A game is scored one of two ways (`Ruleset`).
-}

import Array exposing (Array)
import Set exposing (Set)


size : Int
size =
    13


area : Int
area =
    size * size


{-| A point of the board, by row from the top left.
-}
type Point
    = Point Int


type Side
    = Black
    | White


{-| How a game is scored. Chinese rules count a side's stones and the empty points that only
its stones border. Japanese rules count those empty points and the other side's stones it
has taken, so a stone put inside its own ground costs a point.
-}
type Ruleset
    = Chinese
    | Japanese


type Move
    = Play Point
    | Pass


type alias Position =
    { stones : Array (Maybe Side)
    , turn : Side
    , -- The point that can't be played this move, as it would undo the last capture.
      ko : Maybe Point
    , -- How many of the other side's stones each side has taken.
      blackTook : Int
    , whiteTook : Int
    , -- How many of the last moves were passes. Two end the game.
      passes : Int
    }


type Refusal
    = Occupied
    | Suicide
    | Ko


point : Int -> Int -> Point
point column row =
    Point (row * size + column)


x : Point -> Int
x (Point index) =
    modBy size index


y : Point -> Int
y (Point index) =
    index // size


boardPoints : List Point
boardPoints =
    List.map Point (List.range 0 (area - 1))


other : Side -> Side
other side =
    case side of
        Black ->
            White

        White ->
            Black


{-| White's points for moving second, less with a head start for Black.
-}
komi : Ruleset -> Int -> Float
komi ruleset handicap =
    if handicap > 1 then
        0.5

    else
        case ruleset of
            Chinese ->
                7.5

            Japanese ->
                6.5


{-| Black's stones of a handicap are already down, and White moves first.
-}
start : Int -> Position
start handicap =
    { stones =
        List.foldl (\(Point index) stones -> Array.set index (Just Black) stones)
            (Array.repeat area Nothing)
            (handicapPoints handicap)
    , turn =
        if handicap > 1 then
            White

        else
            Black
    , ko = Nothing
    , blackTook = 0
    , whiteTook = 0
    , passes = 0
    }


{-| Where Black's handicap stones go: the marked points, corners first.
-}
handicapPoints : Int -> List Point
handicapPoints handicap =
    let
        near =
            3

        far =
            size - 4

        middle =
            size // 2

        corners =
            [ point far near, point near far, point far far, point near near ]

        sides =
            [ point near middle, point far middle, point middle near, point middle far ]

        centre =
            point middle middle
    in
    case handicap of
        2 ->
            List.take 2 corners

        3 ->
            List.take 3 corners

        4 ->
            corners

        5 ->
            corners ++ [ centre ]

        6 ->
            corners ++ List.take 2 sides

        7 ->
            corners ++ List.take 2 sides ++ [ centre ]

        8 ->
            corners ++ sides

        9 ->
            corners ++ sides ++ [ centre ]

        _ ->
            []


stoneAt : Point -> Position -> Maybe Side
stoneAt (Point index) position =
    Array.get index position.stones |> Maybe.andThen identity


neighbours : Point -> List Point
neighbours (Point index) =
    let
        column =
            modBy size index

        row =
            index // size

        add condition neighbour rest =
            if condition then
                Point neighbour :: rest

            else
                rest
    in
    add (column > 0) (index - 1) []
        |> add (column < size - 1) (index + 1)
        |> add (row > 0) (index - size)
        |> add (row < size - 1) (index + size)


{-| The stones connected to one, and the empty points beside them.
-}
type alias Chain =
    { stones : List Point
    , liberties : List Point
    }


{-| The chain of the stone at the point: no stones if the point is empty.
-}
chainAt : Array (Maybe Side) -> Point -> Chain
chainAt stones ((Point index) as from) =
    case Array.get index stones |> Maybe.andThen identity of
        Just side ->
            grow (4 * area) stones side [ from ] (Set.singleton index) { stones = [], liberties = [] }

        Nothing ->
            { stones = [], liberties = [] }


grow : Int -> Array (Maybe Side) -> Side -> List Point -> Set Int -> Chain -> Chain
grow stepsLeft stones side waiting seen chain =
    if stepsLeft <= 0 then
        chain

    else
        case waiting of
            [] ->
                chain

            next :: rest ->
                let
                    visit ((Point index) as neighbour) ( toVisit, visited, found ) =
                        if Set.member index visited then
                            ( toVisit, visited, found )

                        else
                            case Array.get index stones |> Maybe.andThen identity of
                                Just there ->
                                    if there == side then
                                        ( neighbour :: toVisit, Set.insert index visited, found )

                                    else
                                        ( toVisit, visited, found )

                                Nothing ->
                                    ( toVisit
                                    , Set.insert index visited
                                    , { found | liberties = neighbour :: found.liberties }
                                    )

                    ( nextWaiting, nextSeen, nextChain ) =
                        List.foldl visit ( rest, seen, { chain | stones = next :: chain.stones } ) (neighbours next)
                in
                grow (stepsLeft - 1) stones side nextWaiting nextSeen nextChain


play : Move -> Position -> Result Refusal Position
play move position =
    case move of
        Pass ->
            Ok { position | turn = other position.turn, ko = Nothing, passes = position.passes + 1 }

        Play ((Point index) as at) ->
            if stoneAt at position /= Nothing then
                Err Occupied

            else if position.ko == Just at then
                Err Ko

            else
                place at index position


place : Point -> Int -> Position -> Result Refusal Position
place at index position =
    let
        side =
            position.turn

        down =
            Array.set index (Just side) position.stones

        -- Takes the other side's chains beside the stone that have no liberty left.
        ( after, taken ) =
            List.foldl
                (\((Point beside) as neighbour) ( stones, gone ) ->
                    if (Array.get beside stones |> Maybe.andThen identity) == Just (other side) then
                        let
                            chain =
                                chainAt stones neighbour
                        in
                        if List.isEmpty chain.liberties then
                            ( List.foldl (\(Point stone) board -> Array.set stone Nothing board) stones chain.stones
                            , chain.stones ++ gone
                            )

                        else
                            ( stones, gone )

                    else
                        ( stones, gone )
                )
                ( down, [] )
                (neighbours at)

        own =
            chainAt after at

        ko =
            case ( taken, own.stones, own.liberties ) of
                ( [ single ], [ _ ], [ liberty ] ) ->
                    if single == liberty then
                        Just single

                    else
                        Nothing

                _ ->
                    Nothing

        count =
            List.length taken
    in
    if List.isEmpty own.liberties then
        Err Suicide

    else
        Ok
            { stones = after
            , turn = other side
            , ko = ko
            , blackTook =
                if side == Black then
                    position.blackTook + count

                else
                    position.blackTook
            , whiteTook =
                if side == White then
                    position.whiteTook + count

                else
                    position.whiteTook
            , passes = 0
            }


{-| For each point, the side whose area it is: its stones, and empty points that only its
stones border. Nothing for points between the two.
-}
territory : Array (Maybe Side) -> Array (Maybe Side)
territory stones =
    List.foldl
        (\((Point index) as at) ( owners, seen ) ->
            case Array.get index stones |> Maybe.andThen identity of
                Just side ->
                    ( Array.set index (Just side) owners, seen )

                Nothing ->
                    if Set.member index seen then
                        ( owners, seen )

                    else
                        let
                            region =
                                emptyRegion (5 * area) stones [ at ] (Set.singleton index) [] ( False, False )

                            owner =
                                case region.borders of
                                    ( True, False ) ->
                                        Just Black

                                    ( False, True ) ->
                                        Just White

                                    _ ->
                                        Nothing
                        in
                        ( List.foldl (\(Point empty) done -> Array.set empty owner done) owners region.points
                        , Set.union seen region.seen
                        )
        )
        ( Array.repeat area Nothing, Set.empty )
        boardPoints
        |> Tuple.first


{-| The empty points connected to those waiting, and whether Black and White border them.
-}
emptyRegion :
    Int
    -> Array (Maybe Side)
    -> List Point
    -> Set Int
    -> List Point
    -> ( Bool, Bool )
    -> { points : List Point, seen : Set Int, borders : ( Bool, Bool ) }
emptyRegion stepsLeft stones waiting seen found borders =
    if stepsLeft <= 0 then
        { points = found, seen = seen, borders = borders }

    else
        case waiting of
            [] ->
                { points = found, seen = seen, borders = borders }

            next :: rest ->
                let
                    visit ((Point index) as neighbour) ( toVisit, visited, ( black, white ) ) =
                        case Array.get index stones |> Maybe.andThen identity of
                            Just Black ->
                                ( toVisit, visited, ( True, white ) )

                            Just White ->
                                ( toVisit, visited, ( black, True ) )

                            Nothing ->
                                if Set.member index visited then
                                    ( toVisit, visited, ( black, white ) )

                                else
                                    ( neighbour :: toVisit, Set.insert index visited, ( black, white ) )

                    ( nextWaiting, nextSeen, nextBorders ) =
                        List.foldl visit ( rest, seen, borders ) (neighbours next)
                in
                emptyRegion (stepsLeft - 1) stones nextWaiting nextSeen (next :: found) nextBorders


type alias Score =
    { black : Int
    , white : Int
    , -- Of those, the stones of the other side taken, lost ones at the end too. Only Japanese
      -- rules count them.
      blackPrisoners : Int
    , whitePrisoners : Int
    , -- What each point counted for.
      owners : Array (Maybe Side)
    }


{-| The points each side has once the `dead` stones are taken off the board, komi not added.
`open` are the points that are nobody's ground although only one side's stones border them,
as in a seki: Japanese rules don't count those, Chinese rules do.
-}
score : Ruleset -> { dead : Set Int, open : Set Int } -> Position -> Score
score ruleset { dead, open } position =
    let
        alive =
            Set.foldl (\index stones -> Array.set index Nothing stones) position.stones dead

        owned =
            territory alive

        count side owners =
            Array.foldl
                (\owner total ->
                    if owner == Just side then
                        total + 1

                    else
                        total
                )
                0
                owners
    in
    case ruleset of
        Chinese ->
            { black = count Black owned
            , white = count White owned
            , blackPrisoners = 0
            , whitePrisoners = 0
            , owners = owned
            }

        Japanese ->
            let
                -- Only empty points are ground.
                ground =
                    Array.indexedMap
                        (\index owner ->
                            if
                                Set.member index open
                                    || (Array.get index alive |> Maybe.andThen identity)
                                    /= Nothing
                            then
                                Nothing

                            else
                                owner
                        )
                        owned

                lost side =
                    Set.filter (\index -> (Array.get index position.stones |> Maybe.andThen identity) == Just side) dead
                        |> Set.size

                blackPrisoners =
                    position.blackTook + lost White

                whitePrisoners =
                    position.whiteTook + lost Black
            in
            { black = count Black ground + blackPrisoners
            , white = count White ground + whitePrisoners
            , blackPrisoners = blackPrisoners
            , whitePrisoners = whitePrisoners
            , owners = ground
            }


{-| Such as "D10": columns are lettered without I, rows numbered from the bottom.
-}
pointName : Point -> String
pointName at =
    let
        column =
            x at

        letter =
            String.fromChar
                (Char.fromCode
                    (Char.toCode 'A'
                        + column
                        + (if column >= 8 then
                            1

                           else
                            0
                          )
                    )
                )
    in
    letter ++ String.fromInt (size - y at)
