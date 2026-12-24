module Git.Diff exposing (Op(..), changedLines, diff, lineOps)

{-| A line diff of two texts, written like the body of a unified diff: every line starts
with " " (in both), "-" (only in the first) or "+" (only in the second), and "@@" lines
stand for the stretches left out, so only the changes and three lines around them show.
-}

import Array exposing (Array)
import Dict exposing (Dict)


type Op
    = Same String
    | Removed String
    | Added String
      -- Lines left out.
    | Skipped


{-| How many times to compare what is between lines that are the same.
-}
maxDepth : Int
maxDepth =
    1000


{-| Past this many cells the comparison of the changed middle isn't worth the time: it
is shown all removed then all added.
-}
maxCells : Int
maxCells =
    250000


diff : String -> String -> List String
diff before after =
    let
        a : List String
        a =
            String.lines before

        b : List String
        b =
            String.lines after
    in
    between maxDepth a b |> withContext |> List.map toLine


{-| What was done to the lines `a` to make them `b`, line by line (no `Skipped`), for
Code.Merge.
-}
lineOps : List String -> List String -> List Op
lineOps =
    between maxDepth


{-| What was done to the lines `a` to make them `b`, with the lines they start and end with in
common left out of the comparison.
-}
between : Int -> List String -> List String -> List Op
between stepsLeft a b =
    let
        prefix : Int
        prefix =
            commonPrefix a b 0

        aRest : List String
        aRest =
            List.drop prefix a

        bRest : List String
        bRest =
            List.drop prefix b

        suffix : Int
        suffix =
            commonPrefix (List.reverse aRest) (List.reverse bRest) 0

        middleA : List String
        middleA =
            List.take (List.length aRest - suffix) aRest

        middleB : List String
        middleB =
            List.take (List.length bRest - suffix) bRest
    in
    List.map Same (List.take prefix a)
        ++ middle stepsLeft middleA middleB
        ++ List.map Same (List.drop (List.length aRest - suffix) aRest)


commonPrefix : List String -> List String -> Int -> Int
commonPrefix xs ys count =
    case ( xs, ys ) of
        ( x :: restX, y :: restY ) ->
            if x == y then
                commonPrefix restX restY (count + 1)

            else
                count

        _ ->
            count


middle : Int -> List String -> List String -> List Op
middle stepsLeft a b =
    let
        n : Int
        n =
            List.length a

        m : Int
        m =
            List.length b
    in
    if stepsLeft <= 0 || n == 0 || m == 0 then
        List.map Removed a ++ List.map Added b

    else if n * m > maxCells then
        let
            aArray : Array String
            aArray =
                Array.fromList a

            bArray : Array String
            bArray =
                Array.fromList b

            slice : Array String -> Int -> Int -> List String
            slice arr from to =
                Array.slice from to arr |> Array.toList
        in
        case anchors aArray bArray 0 n 0 m of
            [] ->
                List.map Removed a ++ List.map Added b

            found ->
                -- Between the lines that are the same and only once in each side. (The parts
                -- are put together from the last, as `++` copies what is on its left.)
                List.foldr
                    (\( i, j ) ( iEnd, jEnd, ops ) ->
                        ( i
                        , j
                        , Same (Array.get i aArray |> Maybe.withDefault "")
                            :: between (stepsLeft - 1) (slice aArray (i + 1) iEnd) (slice bArray (j + 1) jEnd)
                            ++ ops
                        )
                    )
                    ( n, m, [] )
                    found
                    |> (\( i, j, ops ) -> between (stepsLeft - 1) (slice aArray 0 i) (slice bArray 0 j) ++ ops)

    else
        walk (Array.fromList a) (Array.fromList b) (lengths (Array.fromList a) (Array.fromList b)) 0 0 []


{-| For each position in `a`, the row of how long a common run of the lines from there on
in `a` and from each position in `b` can be.
-}
lengths : Array String -> Array String -> Array (Array Int)
lengths a b =
    let
        n : Int
        n =
            Array.length a

        m : Int
        m =
            Array.length b

        lastRow : List Int
        lastRow =
            List.repeat (m + 1) 0

        nextRow : Int -> List Int -> List Int
        nextRow i below =
            -- `below` is the row i + 1, as a list.
            let
                belowArray : Array Int
                belowArray =
                    Array.fromList below
            in
            List.foldr
                (\j row ->
                    let
                        right : Int
                        right =
                            Maybe.withDefault 0 (List.head row)

                        down : Int
                        down =
                            Maybe.withDefault 0 (Array.get j belowArray)

                        diagonal : Int
                        diagonal =
                            Maybe.withDefault 0 (Array.get (j + 1) belowArray)
                    in
                    (if Array.get i a == Array.get j b then
                        1 + diagonal

                     else
                        max down right
                    )
                        :: row
                )
                [ 0 ]
                (List.range 0 (m - 1))

        ( _, rows ) =
            List.foldr
                (\i ( below, sofar ) ->
                    let
                        row : List Int
                        row =
                            nextRow i below
                    in
                    ( row, row :: sofar )
                )
                ( lastRow, [ lastRow ] )
                (List.range 0 (n - 1))
    in
    Array.fromList (List.map Array.fromList rows)


walk : Array String -> Array String -> Array (Array Int) -> Int -> Int -> List Op -> List Op
walk a b table i j done =
    let
        at : Int -> Int -> Int
        at row column =
            Array.get row table
                |> Maybe.andThen (Array.get column)
                |> Maybe.withDefault 0
    in
    case ( Array.get i a, Array.get j b ) of
        ( Just x, Just y ) ->
            if x == y then
                walk a b table (i + 1) (j + 1) (Same x :: done)

            else if at (i + 1) j >= at i (j + 1) then
                walk a b table (i + 1) j (Removed x :: done)

            else
                walk a b table i (j + 1) (Added y :: done)

        ( Just x, Nothing ) ->
            walk a b table (i + 1) j (Removed x :: done)

        ( Nothing, Just y ) ->
            walk a b table i (j + 1) (Added y :: done)

        ( Nothing, Nothing ) ->
            List.reverse done


{-| Only the changes and the three lines around them, with "@@" for what is left out.
-}
withContext : List Op -> List Op
withContext ops =
    let
        isChange : Op -> Bool
        isChange op =
            case op of
                Same _ ->
                    False

                Removed _ ->
                    True

                Added _ ->
                    True

                Skipped ->
                    False

        -- How far each op is from the change before it, and the one after it.
        distances : List Op -> List Int
        distances list =
            List.foldl
                (\op ( since, sofar ) ->
                    let
                        here : Int
                        here =
                            if isChange op then
                                0

                            else
                                since + 1
                    in
                    ( here, here :: sofar )
                )
                ( 1000000, [] )
                list
                |> Tuple.second
                |> List.reverse

        before : List Int
        before =
            distances ops

        after : List Int
        after =
            distances (List.reverse ops) |> List.reverse

        kept : List ( Bool, Op )
        kept =
            List.map3 (\x y op -> ( min x y <= 3, op )) before after ops
    in
    List.foldl
        (\( keep, op ) ( skipping, started, sofar ) ->
            if keep then
                ( False
                , True
                , op
                    :: (if skipping && started then
                            marker :: sofar

                        else
                            sofar
                       )
                )

            else
                ( True, started, sofar )
        )
        ( False, False, [] )
        kept
        |> (\( skipping, started, sofar ) ->
                List.reverse
                    (if skipping && started then
                        marker :: sofar

                     else
                        sofar
                    )
           )


marker : Op
marker =
    Skipped


toLine : Op -> String
toLine op =
    case op of
        Same text ->
            " " ++ text

        Skipped ->
            "@@"

        Removed text ->
            "-" ++ text

        Added text ->
            "+" ++ text


{-| The lines of `after` (counted from 0) that are not in `before`, in order: those that
were added or changed, and, where lines were only removed, the line that now follows.
Lines that moved far (past what the comparison below can match) count as changed.
-}
changedLines : List String -> List String -> List Int
changedLines before after =
    changedIn maxDepth (Array.fromList before) (Array.fromList after) 0 (List.length before) 0 (List.length after)
        |> List.sort
        |> dedupeSorted


dedupeSorted : List Int -> List Int
dedupeSorted list =
    case list of
        a :: b :: rest ->
            if a == b then
                dedupeSorted (b :: rest)

            else
                a :: dedupeSorted (b :: rest)

        _ ->
            list


{-| The changed lines of `after` between `bFrom` and `bTo` when `before` is only taken
between `aFrom` and `aTo`.
-}
changedIn : Int -> Array String -> Array String -> Int -> Int -> Int -> Int -> List Int
changedIn stepsLeft a b aFrom aTo bFrom bTo =
    if stepsLeft <= 0 then
        List.range bFrom (bTo - 1)

    else
        let
            same : Int -> Int -> Bool
            same i j =
                Array.get i a == Array.get j b

            prefix : Int
            prefix =
                countWhile (min (aTo - aFrom) (bTo - bFrom)) (\k -> same (aFrom + k) (bFrom + k)) 0

            aStart : Int
            aStart =
                aFrom + prefix

            bStart : Int
            bStart =
                bFrom + prefix

            suffix : Int
            suffix =
                countWhile (min (aTo - aStart) (bTo - bStart)) (\k -> same (aTo - 1 - k) (bTo - 1 - k)) 0

            aEnd : Int
            aEnd =
                aTo - suffix

            bEnd : Int
            bEnd =
                bTo - suffix

            n : Int
            n =
                aEnd - aStart

            m : Int
            m =
                bEnd - bStart
        in
        if m <= 0 && n <= 0 then
            []

        else if m <= 0 then
            -- Only removed: the line after them.
            [ bEnd ]

        else if n <= 0 then
            List.range bStart (bEnd - 1)

        else if n * m <= maxCells then
            let
                slice arr from to =
                    Array.toList (Array.slice from to arr)
            in
            opsChanged (middle maxDepth (slice a aStart aEnd) (slice b bStart bEnd)) bStart []

        else
            case anchors a b aStart aEnd bStart bEnd of
                [] ->
                    List.range bStart (bEnd - 1)

                found ->
                    -- Between the lines that are the same and only once in each side.
                    let
                        gaps : List ( Int, Int ) -> Int -> Int -> List Int
                        gaps remaining aAt bAt =
                            case remaining of
                                ( i, j ) :: rest ->
                                    changedIn (stepsLeft - 1) a b aAt i bAt j ++ gaps rest (i + 1) (j + 1)

                                [] ->
                                    changedIn (stepsLeft - 1) a b aAt aEnd bAt bEnd
                    in
                    gaps found aStart bStart


{-| Counts from `k` while it passes the test, up to `limit`.
-}
countWhile : Int -> (Int -> Bool) -> Int -> Int
countWhile limit test k =
    if k < limit && test k then
        countWhile limit test (k + 1)

    else
        k


opsChanged : List Op -> Int -> List Int -> List Int
opsChanged ops j done =
    case ops of
        (Added _) :: rest ->
            opsChanged rest (j + 1) (j :: done)

        (Removed _) :: rest ->
            -- The line that follows, unless it is added itself.
            opsChanged rest j (j :: done)

        (Same _) :: rest ->
            opsChanged rest (j + 1) done

        Skipped :: rest ->
            opsChanged rest j done

        [] ->
            done


{-| Pairs of positions (in `a`, in `b`) of lines found exactly once in each part, the
longest run of them that keeps their order.
-}
anchors : Array String -> Array String -> Int -> Int -> Int -> Int -> List ( Int, Int )
anchors a b aStart aEnd bStart bEnd =
    let
        counts : Array String -> Int -> Int -> Dict String ( Int, Int )
        counts arr from to =
            List.foldl
                (\i acc ->
                    case Array.get i arr of
                        Just line ->
                            Dict.update line
                                (\existing ->
                                    case existing of
                                        Just ( count, first ) ->
                                            Just ( count + 1, first )

                                        Nothing ->
                                            Just ( 1, i )
                                )
                                acc

                        Nothing ->
                            acc
                )
                Dict.empty
                (List.range from (to - 1))

        inA : Dict String ( Int, Int )
        inA =
            counts a aStart aEnd

        inB : Dict String ( Int, Int )
        inB =
            counts b bStart bEnd

        pairs : List ( Int, Int )
        pairs =
            Dict.foldl
                (\line ( countA, i ) acc ->
                    case Dict.get line inB of
                        Just ( 1, j ) ->
                            if countA == 1 then
                                ( i, j ) :: acc

                            else
                                acc

                        _ ->
                            acc
                )
                []
                inA
                |> List.sortBy Tuple.first
    in
    longestIncreasing pairs


{-| The longest run of the pairs (sorted by the first number) whose second numbers rise.
-}
longestIncreasing : List ( Int, Int ) -> List ( Int, Int )
longestIncreasing pairs =
    let
        -- tails: for each length - 1, the smallest ending second number and its pair's index
        step ( pair, index ) ( tails, previous ) =
            let
                second : Int
                second =
                    Tuple.second pair

                position : Int
                position =
                    search second tails 0 (Array.length tails)

                entry : ( Int, Int )
                entry =
                    ( second, index )

                before : Maybe Int
                before =
                    if position == 0 then
                        Nothing

                    else
                        Array.get (position - 1) tails |> Maybe.map Tuple.second
            in
            ( if position == Array.length tails then
                Array.push entry tails

              else
                Array.set position entry tails
            , Dict.insert index before previous
            )

        search : Int -> Array ( Int, Int ) -> Int -> Int -> Int
        search value tails low high =
            if low >= high then
                low

            else
                let
                    mid : Int
                    mid =
                        low + (high - low) // 2
                in
                case Array.get mid tails of
                    Just ( tail, _ ) ->
                        if tail < value then
                            search value tails (mid + 1) high

                        else
                            search value tails low mid

                    Nothing ->
                        low

        indexed : List ( ( Int, Int ), Int )
        indexed =
            List.indexedMap (\i pair -> ( pair, i )) pairs

        ( finalTails, links ) =
            List.foldl step ( Array.empty, Dict.empty ) indexed

        pairsArray : Array ( Int, Int )
        pairsArray =
            Array.fromList pairs

        walkBack : Int -> Maybe Int -> List ( Int, Int ) -> List ( Int, Int )
        walkBack stepsLeft index acc =
            if stepsLeft <= 0 then
                acc

            else
                case index of
                    Just i ->
                        walkBack (stepsLeft - 1)
                            (Dict.get i links |> Maybe.andThen identity)
                            (case Array.get i pairsArray of
                                Just pair ->
                                    pair :: acc

                                Nothing ->
                                    acc
                            )

                    Nothing ->
                        acc
    in
    walkBack (List.length pairs) (Array.get (Array.length finalTails - 1) finalTails |> Maybe.map Tuple.second) []
