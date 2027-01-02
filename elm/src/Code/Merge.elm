module Code.Merge exposing (Merged, hasConflictMarkers, merge, ours, theirs)

{-| A three-way merge of texts by lines, as git does it (`git merge-file`, the merge in
`git stash apply`): what `ours` and `theirs` each changed from `base` are both kept. Where
the two changed the same lines, or lines next to each other, and not in the same way, both
are written, between conflict markers:

    <<<<<<< Updated upstream
    our lines
    =======
    their lines
    >>>>>>> Stashed changes

The labels are git's own for applying a stash ("Updated upstream" is the code as it is
now, "Stashed changes" the stash's).

`resolve` is asked first about each clash, with our lines and theirs: `Just lines` takes
those instead of the markers (the Code app joins clashing import lists, see Code.elm).

-}

import Git.Diff


type alias Merged =
    { text : String

    -- How many places clashed and got conflict markers.
    , conflicts : Int
    }


{-| A stretch of `base` that one side changed: base lines [start, end) became `lines`.
An insertion has start == end.
-}
type alias Hunk =
    { start : Int
    , end : Int
    , lines : List String
    }


ours : String
ours =
    "<<<<<<< Updated upstream"


theirs : String
theirs =
    ">>>>>>> Stashed changes"


separator : String
separator =
    "======="


merge :
    (List String -> List String -> Maybe (List String))
    -> { base : String, ours : String, theirs : String }
    -> Merged
merge resolve texts =
    if texts.ours == texts.theirs then
        { text = texts.ours, conflicts = 0 }

    else if texts.ours == texts.base then
        { text = texts.theirs, conflicts = 0 }

    else if texts.theirs == texts.base then
        { text = texts.ours, conflicts = 0 }

    else
        let
            baseLines : List String
            baseLines =
                String.lines texts.base

            ( lines, conflicts ) =
                mergeHunks resolve
                    baseLines
                    (hunks (Git.Diff.lineOps baseLines (String.lines texts.ours)))
                    (hunks (Git.Diff.lineOps baseLines (String.lines texts.theirs)))
        in
        { text = String.join "\n" lines, conflicts = conflicts }


{-| The stretches of the base the operations change, in order.
-}
hunks : List Git.Diff.Op -> List Hunk
hunks ops =
    let
        step :
            Git.Diff.Op
            -> { at : Int, open : Maybe Hunk, done : List Hunk }
            -> { at : Int, open : Maybe Hunk, done : List Hunk }
        step op state =
            case op of
                Git.Diff.Same _ ->
                    { at = state.at + 1, open = Nothing, done = close state }

                Git.Diff.Removed _ ->
                    let
                        hunk : Hunk
                        hunk =
                            Maybe.withDefault { start = state.at, end = state.at, lines = [] } state.open
                    in
                    { state | at = state.at + 1, open = Just { hunk | end = state.at + 1 } }

                Git.Diff.Added line ->
                    let
                        hunk : Hunk
                        hunk =
                            Maybe.withDefault { start = state.at, end = state.at, lines = [] } state.open
                    in
                    { state | open = Just { hunk | lines = line :: hunk.lines } }

                Git.Diff.Skipped ->
                    state

        close : { at : Int, open : Maybe Hunk, done : List Hunk } -> List Hunk
        close state =
            case state.open of
                Just hunk ->
                    { hunk | lines = List.reverse hunk.lines } :: state.done

                Nothing ->
                    state.done

        final : { at : Int, open : Maybe Hunk, done : List Hunk }
        final =
            List.foldl step { at = 0, open = Nothing, done = [] } ops
    in
    List.reverse (close final)


{-| The merged lines and how many clashes they have.
-}
mergeHunks :
    (List String -> List String -> Maybe (List String))
    -> List String
    -> List Hunk
    -> List Hunk
    -> ( List String, Int )
mergeHunks resolve base oursHunks theirsHunks =
    let
        go : Int -> Int -> List Hunk -> List Hunk -> List (List String) -> Int -> ( List String, Int )
        go stepsLeft at a b out conflicts =
            if stepsLeft <= 0 then
                ( List.concat (List.reverse (slice at (List.length base) base :: out)), conflicts )

            else
                case ( a, b ) of
                    ( [], [] ) ->
                        ( List.concat (List.reverse (slice at (List.length base) base :: out)), conflicts )

                    _ ->
                        let
                            first : Hunk
                            first =
                                case ( a, b ) of
                                    ( x :: _, y :: _ ) ->
                                        if x.start <= y.start then
                                            x

                                        else
                                            y

                                    ( x :: _, [] ) ->
                                        x

                                    ( [], y :: _ ) ->
                                        y

                                    ( [], [] ) ->
                                        { start = at, end = at, lines = [] }

                            group :
                                { start : Int
                                , end : Int
                                , a : List Hunk
                                , b : List Hunk
                                , restA : List Hunk
                                , restB : List Hunk
                                }
                            group =
                                grow { start = first.start, end = first.end, a = [], b = [], restA = a, restB = b }

                            before : List String
                            before =
                                slice at group.start base
                        in
                        case ( group.a, group.b ) of
                            ( [], _ ) ->
                                go
                                    (stepsLeft - 1)
                                    group.end
                                    group.restA
                                    group.restB
                                    (applied group.start group.end base group.b :: before :: out)
                                    conflicts

                            ( _, [] ) ->
                                go
                                    (stepsLeft - 1)
                                    group.end
                                    group.restA
                                    group.restB
                                    (applied group.start group.end base group.a :: before :: out)
                                    conflicts

                            _ ->
                                let
                                    oursLines : List String
                                    oursLines =
                                        applied group.start group.end base group.a

                                    theirsLines : List String
                                    theirsLines =
                                        applied group.start group.end base group.b
                                in
                                if oursLines == theirsLines then
                                    go
                                        (stepsLeft - 1)
                                        group.end
                                        group.restA
                                        group.restB
                                        (oursLines :: before :: out)
                                        conflicts

                                else
                                    case resolve oursLines theirsLines of
                                        Just lines ->
                                            go
                                                (stepsLeft - 1)
                                                group.end
                                                group.restA
                                                group.restB
                                                (lines :: before :: out)
                                                conflicts

                                        Nothing ->
                                            go (stepsLeft - 1)
                                                group.end
                                                group.restA
                                                group.restB
                                                ((ours :: oursLines ++ separator :: theirsLines ++ [ theirs ])
                                                    :: before
                                                    :: out
                                                )
                                                (conflicts + 1)
    in
    go (List.length oursHunks + List.length theirsHunks) 0 oursHunks theirsHunks [] 0


{-| Takes into the group every hunk of either side that overlaps it or touches it (git
counts changes to lines next to each other as clashing), until none does.
-}
grow :
    { start : Int, end : Int, a : List Hunk, b : List Hunk, restA : List Hunk, restB : List Hunk }
    -> { start : Int, end : Int, a : List Hunk, b : List Hunk, restA : List Hunk, restB : List Hunk }
grow group =
    let
        touches : Hunk -> Bool
        touches hunk =
            hunk.start <= group.end && hunk.end >= group.start
    in
    case ( group.restA, group.restB ) of
        ( x :: restA, _ ) ->
            if touches x then
                grow
                    { group
                        | start = min group.start x.start
                        , end = max group.end x.end
                        , a = group.a ++ [ x ]
                        , restA = restA
                    }

            else
                growB group

        ( [], _ ) ->
            growB group


growB :
    { start : Int, end : Int, a : List Hunk, b : List Hunk, restA : List Hunk, restB : List Hunk }
    -> { start : Int, end : Int, a : List Hunk, b : List Hunk, restA : List Hunk, restB : List Hunk }
growB group =
    case group.restB of
        y :: restB ->
            if y.start <= group.end && y.end >= group.start then
                grow
                    { group
                        | start = min group.start y.start
                        , end = max group.end y.end
                        , b = group.b ++ [ y ]
                        , restB = restB
                    }

            else
                group

        [] ->
            group


{-| Base lines [start, end) with one side's hunks in that stretch applied.
-}
applied : Int -> Int -> List String -> List Hunk -> List String
applied start end base sideHunks =
    let
        go : Int -> List Hunk -> List (List String) -> List String
        go at rest out =
            case rest of
                hunk :: more ->
                    go hunk.end more (hunk.lines :: slice at hunk.start base :: out)

                [] ->
                    List.concat (List.reverse (slice at end base :: out))
    in
    go start sideHunks []


slice : Int -> Int -> List String -> List String
slice from to list =
    List.take (to - from) (List.drop from list)


{-| Whether a text still has a conflict marker line in it.
-}
hasConflictMarkers : String -> Bool
hasConflictMarkers text =
    List.any (\line -> String.startsWith "<<<<<<< " line || String.startsWith ">>>>>>> " line) (String.lines text)
