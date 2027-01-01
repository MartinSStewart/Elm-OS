module GoGame.Bot exposing
    ( Analysis
    , Job
    , Level(..)
    , choose
    , deadStones
    , judge
    , levelName
    , levels
    , openPoints
    )

{-| The computer opponent. `judge` runs in a worker (Workers.WorkOutGoMove): it asks the network
(GoGame.Net) about a position. The rest is quick and runs in the program: `choose` picks a
move from what the network said, weaker moves at the easier levels, and `deadStones` says
which stones are lost when a game ends.
-}

import Array exposing (Array)
import Bytes exposing (Bytes)
import Dict exposing (Dict)
import FlatArray
import GoGame.Net
import GoGame.Rules
import LargeData exposing (LargeData)
import Set exposing (Set)


{-| A game to look at: the network also wants to know the last moves and how things stood
before them.
-}
type alias Job =
    { rules : GoGame.Rules.Ruleset
    , handicap : Int
    , -- The first one first.
      moves : List GoGame.Rules.Move
    , komi : Float
    }


{-| What the network said about a position. Win chance, lead and ownership are Black's.
-}
type alias Analysis =
    { -- Each point that may be played, and passing, with how likely the network is to play
      -- it, the likeliest first.
      moves : List ( GoGame.Rules.Move, Float )
    , blackWins : Float
    , blackLead : Float
    , -- For each point, from -1 (White's at the end) to 1 (Black's).
      ownership : List Float
    }


{-| Nothing if the network's file couldn't be read.
-}
judge : LargeData Bytes -> Job -> Maybe Analysis
judge file job =
    Maybe.map
        (\network -> read job (GoGame.Net.evaluate network (features job)))
        (GoGame.Net.fromBytes (LargeData.get file))


{-| The network's answer as it is used here: probabilities of the legal moves, and Black's
view of who is ahead.
-}
read : Job -> GoGame.Net.Output -> Analysis
read job output =
    let
        position =
            replay job |> Tuple.first

        sign =
            case position.turn of
                GoGame.Rules.Black ->
                    1

                GoGame.Rules.White ->
                    -1

        scored : List ( GoGame.Rules.Move, Float )
        scored =
            ( GoGame.Rules.Pass, output.pass )
                :: List.map2
                    (\at logit -> ( GoGame.Rules.Play at, logit ))
                    GoGame.Rules.boardPoints
                    output.policy

        legal : List ( GoGame.Rules.Move, Float )
        legal =
            List.filter
                (\( move, _ ) -> Result.toMaybe (GoGame.Rules.play move position) /= Nothing)
                scored

        most : Float
        most =
            List.foldl (\( _, logit ) best -> max logit best) output.pass legal

        weights : List ( GoGame.Rules.Move, Float )
        weights =
            List.map (\( move, logit ) -> ( move, e ^ (logit - most) )) legal

        total : Float
        total =
            List.foldl (\( _, weight ) sum -> sum + weight) 0 weights
    in
    { moves =
        List.map (\( move, weight ) -> ( move, weight / total )) weights
            |> List.sortBy (\( _, weight ) -> -weight)
    , blackWins =
        case position.turn of
            GoGame.Rules.Black ->
                output.winChance

            GoGame.Rules.White ->
                1 - output.winChance
    , blackLead = sign * output.lead
    , ownership = List.map (\value -> sign * value) output.ownership
    }



-- WHAT THE NETWORK IS GIVEN


{-| The position now, and the two before it (the same one again if the game is younger).
-}
replay : Job -> ( GoGame.Rules.Position, ( GoGame.Rules.Position, GoGame.Rules.Position ) )
replay job =
    let
        first =
            GoGame.Rules.start job.handicap
    in
    List.foldl
        (\move ( now, ( before, older ) ) ->
            case GoGame.Rules.play move now of
                Ok next ->
                    ( next, ( now, before ) )

                Err _ ->
                    ( now, ( before, older ) )
        )
        ( first, ( first, first ) )
        job.moves


{-| KataGo's inputs (its NNInputs, version 7): 22 planes over the board and 19 numbers about
the game, for the side to move.
-}
features : Job -> GoGame.Net.Inputs
features job =
    let
        ( position, ( before, older ) ) =
            replay job

        side =
            position.turn

        -- The last five moves, the last one first.
        recent : List GoGame.Rules.Move
        recent =
            List.take 5 (List.reverse job.moves)

        current =
            ladders position.stones

        oneAgo =
            ladders before.stones

        twoAgo =
            ladders older.stones

        -- The moves that would start a ladder that takes a chain of the other side.
        startLadders : Set Int
        startLadders =
            List.foldl
                (\ladder found ->
                    if
                        GoGame.Rules.stoneAt ladder.at position
                            == Just (GoGame.Rules.other side)
                            && ladder.liberties
                            > 1
                    then
                        List.foldl (\(GoGame.Rules.Point index) set -> Set.insert index set) found ladder.takenBy

                    else
                        found
                )
                Set.empty
                current

        captured : List Ladder -> Set Int
        captured found =
            List.foldl
                (\ladder set ->
                    List.foldl (\(GoGame.Rules.Point index) stones -> Set.insert index stones) set ladder.stones
                )
                Set.empty
                found

        currentStones =
            captured current

        oneAgoStones =
            captured oneAgo

        twoAgoStones =
            captured twoAgo

        -- Settled ground is only given under Chinese rules.
        owners : Array (Maybe GoGame.Rules.Side)
        owners =
            case job.rules of
                GoGame.Rules.Chinese ->
                    areas position.stones

                GoGame.Rules.Japanese ->
                    Array.empty

        liberties : Array Int
        liberties =
            libertyCounts position.stones

        planesAt : GoGame.Rules.Point -> List Int
        planesAt ((GoGame.Rules.Point index) as at) =
            let
                add condition plane planes =
                    if condition then
                        plane :: planes

                    else
                        planes

                stone =
                    GoGame.Rules.stoneAt at position

                libertyCount =
                    Array.get index liberties |> Maybe.withDefault 0

                owner =
                    Array.get index owners |> Maybe.andThen identity

                history =
                    List.indexedMap
                        (\ago move ->
                            case move of
                                GoGame.Rules.Play played ->
                                    if played == at then
                                        Just (9 + ago)

                                    else
                                        Nothing

                                GoGame.Rules.Pass ->
                                    Nothing
                        )
                        recent
                        |> List.filterMap identity
            in
            [ 0 ]
                |> add (stone == Just side) 1
                |> add (stone == Just (GoGame.Rules.other side)) 2
                |> add (stone /= Nothing && libertyCount == 1) 3
                |> add (stone /= Nothing && libertyCount == 2) 4
                |> add (stone /= Nothing && libertyCount == 3) 5
                |> add (position.ko == Just at) 6
                |> add (Set.member index currentStones) 14
                |> add (Set.member index oneAgoStones) 15
                |> add (Set.member index twoAgoStones) 16
                |> add (Set.member index startLadders) 17
                |> add (owner == Just side) 18
                |> add (owner == Just (GoGame.Rules.other side)) 19
                |> (\planes -> history ++ planes)

        passedAgo ago =
            if (List.drop ago recent |> List.head) == Just GoGame.Rules.Pass then
                1

            else
                0

        -- What White gets on top of the stones and ground it has. Under Japanese rules KataGo
        -- counts that too, and takes a point for every stone a side has played, which leaves the
        -- ground and the stones taken.
        whiteExtra =
            case job.rules of
                GoGame.Rules.Chinese ->
                    job.komi

                GoGame.Rules.Japanese ->
                    job.komi
                        + toFloat (stonesPlayed GoGame.Rules.Black position - stonesPlayed GoGame.Rules.White position)

        selfKomi =
            case side of
                GoGame.Rules.Black ->
                    -whiteExtra

                GoGame.Rules.White ->
                    whiteExtra

        -- Scored by ground, with no points in a seki.
        japanese =
            case job.rules of
                GoGame.Rules.Chinese ->
                    0

                GoGame.Rules.Japanese ->
                    1
    in
    { planes = FlatArray.fromList (List.map planesAt GoGame.Rules.boardPoints)
    , global =
        [ passedAgo 0
        , passedAgo 1
        , passedAgo 2
        , passedAgo 3
        , passedAgo 4
        , selfKomi / 20
        , 0
        , 0
        , 0
        , japanese
        , japanese
        , 0
        , 0
        , 0
        , if position.passes > 0 then
            1

          else
            0
        , 0
        , 0
        , 0
        , case job.rules of
            GoGame.Rules.Chinese ->
                komiWave selfKomi

            GoGame.Rules.Japanese ->
                0
        ]
    }


{-| How many stones a side has put down: those on the board and those taken from it.
-}
stonesPlayed : GoGame.Rules.Side -> GoGame.Rules.Position -> Int
stonesPlayed side position =
    Array.foldl
        (\stone count ->
            if stone == Just side then
                count + 1

            else
                count
        )
        (case side of
            GoGame.Rules.Black ->
                position.whiteTook

            GoGame.Rules.White ->
                position.blackTook
        )
        position.stones


{-| KataGo's triangle wave of the komi: how far it is from one that can draw, on a board of
an odd number of points.
-}
komiWave : Float -> Float
komiWave selfKomi =
    let
        below =
            toFloat (floor ((selfKomi - 1) / 2)) * 2 + 1

        delta =
            clamp 0 2 (selfKomi - below)
    in
    if delta < 0.5 then
        delta

    else if delta < 1.5 then
        1 - delta

    else
        delta - 2


{-| For each point with a stone, how many liberties its chain has.
-}
libertyCounts : Array (Maybe GoGame.Rules.Side) -> Array Int
libertyCounts stones =
    List.foldl
        (\((GoGame.Rules.Point index) as at) counts ->
            if (Array.get index counts |> Maybe.withDefault 0) > 0 then
                counts

            else
                let
                    chain =
                        GoGame.Rules.chainAt stones at
                in
                List.foldl
                    (\(GoGame.Rules.Point stone) done -> Array.set stone (List.length chain.liberties) done)
                    counts
                    chain.stones
        )
        (Array.repeat GoGame.Rules.area 0)
        GoGame.Rules.boardPoints



-- WHOSE GROUND


{-| What KataGo counts as each side's ground: its stones, empty points that only its stones
border, and everything, the other side's stones too, inside groups that can't be killed
(Benson's algorithm) where there is no room to live.
-}
areas : Array (Maybe GoGame.Rules.Side) -> Array (Maybe GoGame.Rules.Side)
areas stones =
    let
        owned =
            List.foldl
                (ownedBy stones)
                (Array.repeat GoGame.Rules.area Nothing)
                [ GoGame.Rules.Black, GoGame.Rules.White ]
    in
    List.foldl
        (\(GoGame.Rules.Point index) done ->
            if (Array.get index done |> Maybe.andThen identity) == Nothing then
                Array.set index (Array.get index stones |> Maybe.andThen identity) done

            else
                done
        )
        owned
        GoGame.Rules.boardPoints


{-| The points between a side's stones: those connected without crossing one.
-}
type alias Region =
    { points : List GoGame.Rules.Point
    , -- The side's chains beside it, by their first point's index.
      border : Set Int
    }


ownedBy :
    Array (Maybe GoGame.Rules.Side)
    -> GoGame.Rules.Side
    -> Array (Maybe GoGame.Rules.Side)
    -> Array (Maybe GoGame.Rules.Side)
ownedBy stones side owned =
    let
        stoneThere : GoGame.Rules.Point -> Maybe GoGame.Rules.Side
        stoneThere (GoGame.Rules.Point index) =
            Array.get index stones |> Maybe.andThen identity

        -- Each of the side's points to its chain's number, and each chain's liberties.
        ( chainOf, liberties ) =
            List.foldl
                (\((GoGame.Rules.Point index) as at) ( ids, free ) ->
                    if stoneThere at == Just side && not (Dict.member index ids) then
                        let
                            chain =
                                GoGame.Rules.chainAt stones at
                        in
                        ( List.foldl (\(GoGame.Rules.Point stone) done -> Dict.insert stone index done) ids chain.stones
                        , Dict.insert
                            index
                            (Set.fromList (List.map (\(GoGame.Rules.Point free_) -> free_) chain.liberties))
                            free
                        )

                    else
                        ( ids, free )
                )
                ( Dict.empty, Dict.empty )
                GoGame.Rules.boardPoints

        regions : List Region
        regions =
            List.foldl
                (\((GoGame.Rules.Point index) as at) ( found, seen ) ->
                    if stoneThere at == Just side || Set.member index seen then
                        ( found, seen )

                    else
                        let
                            points =
                                spread
                                    (5 * GoGame.Rules.area)
                                    (\there -> stoneThere there /= Just side)
                                    [ at ]
                                    (Set.singleton index)
                                    []

                            border =
                                List.concatMap GoGame.Rules.neighbours points
                                    |> List.filterMap (\(GoGame.Rules.Point beside) -> Dict.get beside chainOf)
                                    |> Set.fromList
                        in
                        ( { points = points, border = border } :: found
                        , List.foldl (\(GoGame.Rules.Point point) done -> Set.insert point done) seen points
                        )
                )
                ( [], Set.empty )
                GoGame.Rules.boardPoints
                |> Tuple.first

        alive : Set Int
        alive =
            passAlive (GoGame.Rules.area + 1) stoneThere liberties regions (Set.fromList (Dict.keys liberties))

        mark : Region -> Array (Maybe GoGame.Rules.Side) -> Array (Maybe GoGame.Rules.Side)
        mark region done =
            let
                hasOther =
                    List.any (\there -> stoneThere there == Just (GoGame.Rules.other side)) region.points

                -- Points not beside any of the side's stones: two are needed to live inside.
                inside =
                    List.filter
                        (\there -> List.all (\beside -> stoneThere beside /= Just side) (GoGame.Rules.neighbours there))
                        region.points
                        |> List.length

                safe =
                    Set.isEmpty (Set.diff region.border alive) && inside <= 1
            in
            if not (Set.isEmpty region.border) && (safe || not hasOther) then
                List.foldl (\(GoGame.Rules.Point index) set -> Array.set index (Just side) set) done region.points

            else
                done
    in
    List.foldl mark owned regions


{-| Takes away chains that don't have two regions of their own (every empty point of the
region a liberty of theirs), until all that are left do.
-}
passAlive :
    Int
    -> (GoGame.Rules.Point -> Maybe GoGame.Rules.Side)
    -> Dict Int (Set Int)
    -> List Region
    -> Set Int
    -> Set Int
passAlive stepsLeft stoneThere liberties regions alive =
    let
        eyes : Int -> Int
        eyes chain =
            let
                free =
                    Dict.get chain liberties |> Maybe.withDefault Set.empty
            in
            List.filter
                (\region ->
                    Set.member chain region.border
                        && Set.isEmpty (Set.diff region.border alive)
                        && List.all
                            (\((GoGame.Rules.Point index) as there) ->
                                stoneThere there /= Nothing || Set.member index free
                            )
                            region.points
                )
                regions
                |> List.length

        left =
            Set.filter (\chain -> eyes chain >= 2) alive
    in
    if stepsLeft <= 0 || Set.size left == Set.size alive then
        left

    else
        passAlive (stepsLeft - 1) stoneThere liberties regions left


{-| The points connected to those waiting that pass the test.
-}
spread :
    Int
    -> (GoGame.Rules.Point -> Bool)
    -> List GoGame.Rules.Point
    -> Set Int
    -> List GoGame.Rules.Point
    -> List GoGame.Rules.Point
spread stepsLeft test waiting seen found =
    if stepsLeft <= 0 then
        found

    else
        case waiting of
            [] ->
                found

            next :: rest ->
                let
                    visit ((GoGame.Rules.Point index) as neighbour) ( toVisit, visited ) =
                        if Set.member index visited || not (test neighbour) then
                            ( toVisit, visited )

                        else
                            ( neighbour :: toVisit, Set.insert index visited )

                    ( nextWaiting, nextSeen ) =
                        List.foldl visit ( rest, seen ) (GoGame.Rules.neighbours next)
                in
                spread (stepsLeft - 1) test nextWaiting nextSeen (next :: found)



-- LADDERS


{-| A chain that can be caught by putting it in atari again and again.
-}
type alias Ladder =
    { at : GoGame.Rules.Point
    , stones : List GoGame.Rules.Point
    , liberties : Int
    , -- With two liberties, the moves that start the ladder.
      takenBy : List GoGame.Rules.Point
    }


{-| How many positions one ladder is followed through before it counts as getting away.
-}
ladderSteps : Int
ladderSteps =
    200


ladders : Array (Maybe GoGame.Rules.Side) -> List Ladder
ladders stones =
    List.foldl
        (\((GoGame.Rules.Point index) as at) ( found, seen ) ->
            case Array.get index stones |> Maybe.andThen identity of
                Just side ->
                    if Set.member index seen then
                        ( found, seen )

                    else
                        let
                            chain =
                                GoGame.Rules.chainAt stones at

                            nowSeen =
                                List.foldl (\(GoGame.Rules.Point stone) set -> Set.insert stone set) seen chain.stones

                            board =
                                boardFor stones side

                            ladder takenBy =
                                { at = at
                                , stones = chain.stones
                                , liberties = List.length chain.liberties
                                , takenBy = takenBy
                                }
                        in
                        case chain.liberties of
                            [ _ ] ->
                                if caughtWithOne ladderSteps board at then
                                    ( ladder [] :: found, nowSeen )

                                else
                                    ( found, nowSeen )

                            [ _, _ ] ->
                                let
                                    starts =
                                        List.filter
                                            (\liberty ->
                                                case
                                                    GoGame.Rules.play
                                                        (GoGame.Rules.Play liberty)
                                                        { board | turn = GoGame.Rules.other side }
                                                of
                                                    Ok after ->
                                                        -- A ko the first move makes is ignored.
                                                        caughtWithOne ladderSteps { after | ko = Nothing } at

                                                    Err _ ->
                                                        False
                                            )
                                            chain.liberties
                                in
                                if List.isEmpty starts then
                                    ( found, nowSeen )

                                else
                                    ( ladder starts :: found, nowSeen )

                            _ ->
                                ( found, nowSeen )

                Nothing ->
                    ( found, seen )
        )
        ( [], Set.empty )
        GoGame.Rules.boardPoints
        |> Tuple.first


{-| A position with these stones, with `side` to move and no ko.
-}
boardFor : Array (Maybe GoGame.Rules.Side) -> GoGame.Rules.Side -> GoGame.Rules.Position
boardFor stones side =
    { stones = stones, turn = side, ko = Nothing, blackTook = 0, whiteTook = 0, passes = 0 }


{-| Whether the chain at the point, which has one liberty and whose side is to move, is lost
whatever it does: it can run out at the liberty or take a stone beside it that is in atari.
-}
caughtWithOne : Int -> GoGame.Rules.Position -> GoGame.Rules.Point -> Bool
caughtWithOne stepsLeft position at =
    case GoGame.Rules.stoneAt at position of
        Just side ->
            if stepsLeft <= 0 then
                False

            else
                let
                    defending =
                        { position | turn = side }

                    chain =
                        GoGame.Rules.chainAt position.stones at

                    captures =
                        List.concatMap GoGame.Rules.neighbours chain.stones
                            |> List.filter
                                (\beside -> GoGame.Rules.stoneAt beside position == Just (GoGame.Rules.other side))
                            |> List.filterMap
                                (\beside ->
                                    case (GoGame.Rules.chainAt position.stones beside).liberties of
                                        [ liberty ] ->
                                            Just liberty

                                        _ ->
                                            Nothing
                                )

                    getsAway move =
                        case GoGame.Rules.play (GoGame.Rules.Play move) defending of
                            Ok after ->
                                case (GoGame.Rules.chainAt after.stones at).liberties of
                                    [] ->
                                        False

                                    [ _ ] ->
                                        False

                                    [ _, _ ] ->
                                        not (caughtWithTwo (stepsLeft - 1) after at)

                                    _ ->
                                        True

                            Err _ ->
                                False
                in
                not (List.any getsAway (chain.liberties ++ captures))

        Nothing ->
            False


{-| Whether the other side, to move, can catch the chain at the point, which has two
liberties. A ladder that would need a ko doesn't count.
-}
caughtWithTwo : Int -> GoGame.Rules.Position -> GoGame.Rules.Point -> Bool
caughtWithTwo stepsLeft position at =
    if stepsLeft <= 0 then
        False

    else
        let
            liberties =
                (GoGame.Rules.chainAt position.stones at).liberties

            open liberty =
                GoGame.Rules.neighbours liberty
                    |> List.filter (\beside -> GoGame.Rules.stoneAt beside position == Nothing)
                    |> List.length

            -- Two open points apart from each other: whichever is filled, running out at
            -- the other one gets away.
            roomy =
                case liberties of
                    [ first, second ] ->
                        open first >= 3 && open second >= 3 && not (List.member second (GoGame.Rules.neighbours first))

                    _ ->
                        False
        in
        not roomy
            && List.any
                (\liberty ->
                    case GoGame.Rules.play (GoGame.Rules.Play liberty) position of
                        Ok after ->
                            after.ko == Nothing && caughtWithOne (stepsLeft - 1) after at

                        Err _ ->
                            False
                )
                liberties



-- CHOOSING A MOVE


type Level
    = Beginner
    | Easy
    | Medium
    | Hard


levels : List Level
levels =
    [ Beginner, Easy, Medium, Hard ]


levelName : Level -> String
levelName level =
    case level of
        Beginner ->
            "Beginner"

        Easy ->
            "Easy"

        Medium ->
            "Medium"

        Hard ->
            "Hard"


{-| The easier levels choose as KaTrain's weakened bots do: they look at only some of the
moves, taken at random, and play the best of those. `obvious` is how likely the network's
favourite must be for them to see it anyway.
-}
settings : Level -> { looksAt : Int, obvious : Float }
settings level =
    case level of
        Beginner ->
            { looksAt = 6, obvious = 0.9 }

        Easy ->
            { looksAt = 15, obvious = 0.75 }

        Medium ->
            { looksAt = 40, obvious = 0.5 }

        Hard ->
            { looksAt = GoGame.Rules.area, obvious = 0 }


{-| The move to play in a position the network has looked at. `seed` makes the easier levels
play differently from game to game.
-}
choose : Level -> Int -> GoGame.Rules.Position -> Analysis -> GoGame.Rules.Move
choose level seed position analysis =
    case analysis.moves of
        [] ->
            GoGame.Rules.Pass

        ( best, bestWeight ) :: _ ->
            let
                { looksAt, obvious } =
                    settings level

                -- Passing is mostly for the network to judge. Once the other side has passed it
                -- also ends a game that is won, or one with nothing left to play for.
                ahead =
                    case position.turn of
                        GoGame.Rules.Black ->
                            analysis.blackLead > 0

                        GoGame.Rules.White ->
                            analysis.blackLead < 0

                -- A board that is nearly all settled has nothing left to play for.
                settledBoard =
                    toFloat (List.length (List.filter (\owner -> abs owner > 0.8) analysis.ownership))
                        > 0.9
                        * toFloat GoGame.Rules.area

                passWeight =
                    List.foldl
                        (\( move, weight ) found ->
                            if move == GoGame.Rules.Pass then
                                weight

                            else
                                found
                        )
                        0
                        analysis.moves
            in
            if best == GoGame.Rules.Pass || (position.passes > 0 && (settledBoard || (ahead && passWeight > 0.1))) then
                GoGame.Rules.Pass

            else if bestWeight >= obvious then
                best

            else
                analysis.moves
                    |> List.indexedMap (\rank ( move, _ ) -> ( shuffled seed (boardMoves position) rank, rank, move ))
                    |> List.filter (\( _, _, move ) -> sensible position analysis move)
                    |> List.sortBy (\( key, _, _ ) -> key)
                    |> List.take looksAt
                    |> List.sortBy (\( _, rank, _ ) -> rank)
                    |> List.head
                    |> Maybe.map (\( _, _, move ) -> move)
                    |> Maybe.withDefault best


{-| How many stones are down or taken, which differs from one move to the next.
-}
boardMoves : GoGame.Rules.Position -> Int
boardMoves position =
    Array.foldl
        (\stone count ->
            if stone == Nothing then
                count

            else
                count + 1
        )
        (position.blackTook + position.whiteTook)
        position.stones


{-| A number that puts the moves in an order with no pattern.
-}
shuffled : Int -> Int -> Int -> Int
shuffled seed turn rank =
    let
        mixed =
            modBy 100003 (modBy 100003 seed * 31 + turn * 7919 + rank * 2657)
    in
    modBy 100003 (mixed * mixed + 4513)


{-| Whether a weakened bot may play the move: not pass (that is decided before), not in its
own eye or in ground that is already settled, and not on the edge far from any stone.
-}
sensible : GoGame.Rules.Position -> Analysis -> GoGame.Rules.Move -> Bool
sensible position analysis move =
    case move of
        GoGame.Rules.Pass ->
            False

        GoGame.Rules.Play ((GoGame.Rules.Point index) as at) ->
            let
                ownEye =
                    List.all
                        (\beside -> GoGame.Rules.stoneAt beside position == Just position.turn)
                        (GoGame.Rules.neighbours at)

                settled =
                    (List.drop index analysis.ownership |> List.head |> Maybe.map abs |> Maybe.withDefault 0) > 0.95

                onEdge =
                    GoGame.Rules.x at
                        == 0
                        || GoGame.Rules.x at
                        == GoGame.Rules.size
                        - 1
                        || GoGame.Rules.y at
                        == 0
                        || GoGame.Rules.y at
                        == GoGame.Rules.size
                        - 1

                alone =
                    List.all
                        (\there ->
                            abs (GoGame.Rules.x there - GoGame.Rules.x at)
                                + abs (GoGame.Rules.y there - GoGame.Rules.y at)
                                > 2
                                || GoGame.Rules.stoneAt there position
                                == Nothing
                        )
                        GoGame.Rules.boardPoints
            in
            not ownEye && not settled && not (onEdge && alone)



-- THE END


{-| The points the network says will be nobody's: what Japanese rules don't count in a seki.
-}
openPoints : Analysis -> Set Int
openPoints analysis =
    List.indexedMap Tuple.pair analysis.ownership
        |> List.filterMap
            (\( index, owner ) ->
                if abs owner < 0.3 then
                    Just index

                else
                    Nothing
            )
        |> Set.fromList


{-| The stones that can't live, going by who the network says will own their points.
-}
deadStones : Analysis -> GoGame.Rules.Position -> Set Int
deadStones analysis position =
    let
        ownership : Array Float
        ownership =
            Array.fromList analysis.ownership

        add ((GoGame.Rules.Point index) as at) ( dead, seen ) =
            case GoGame.Rules.stoneAt at position of
                Just side ->
                    if Set.member index seen then
                        ( dead, seen )

                    else
                        let
                            stones =
                                (GoGame.Rules.chainAt position.stones at).stones

                            total =
                                List.foldl
                                    (\(GoGame.Rules.Point stone) sum ->
                                        sum + (Array.get stone ownership |> Maybe.withDefault 0)
                                    )
                                    0
                                    stones

                            mean =
                                total / toFloat (List.length stones)

                            lost =
                                case side of
                                    GoGame.Rules.Black ->
                                        mean < -0.4

                                    GoGame.Rules.White ->
                                        mean > 0.4

                            nowSeen =
                                List.foldl (\(GoGame.Rules.Point stone) set -> Set.insert stone set) seen stones
                        in
                        if lost then
                            ( List.foldl (\(GoGame.Rules.Point stone) set -> Set.insert stone set) dead stones
                            , nowSeen
                            )

                        else
                            ( dead, nowSeen )

                Nothing ->
                    ( dead, seen )
    in
    List.foldl add ( Set.empty, Set.empty ) GoGame.Rules.boardPoints
        |> Tuple.first
