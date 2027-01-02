module Xm.Timeline exposing (Step, timeline, tickSamples)

{-| The order an XM song's rows are played in, and how fast each is: everything its jumps, breaks,
loops, delays and speed changes come to, for playing it once, until it would repeat itself.

@docs Step, timeline, tickSamples

-}

import FlatArray exposing (FlatArray)
import Set exposing (Set)
import Xm.File


{-| A row, played for `speed` ticks, `times` times over (only the first time plays its notes).
-}
type alias Step =
    { pattern : Int, row : Int, speed : Int, bpm : Int, times : Int }


type alias State =
    { order : Int
    , row : Int
    , speed : Int
    , bpm : Int
    , -- Each channel's "pattern loop": the row it goes back to, and how often it still will
      loops : List ( Int, Int )
    , -- The row a jump goes to. It is kept when a loop has gone to it, and then the next pattern
      -- starts there too, as in FastTracker 2.
      target : Int
    }


{-| What a row's effects say of the rows after it.
-}
type alias Flow =
    { order : Int, target : Int, jump : Bool, loop : Bool, times : Int, speed : Int, bpm : Int }


{-| No song is longer than this many rows, as one with many loops inside each other could go on for
days.
-}
longest : Int
longest =
    40000


timeline : Xm.File.Song -> List Step
timeline song =
    go song
        Set.empty
        { order = 0
        , row = 0
        , speed = song.speed
        , bpm = song.bpm
        , loops = List.repeat song.channels ( 0, 0 )
        , target = 0
        }
        0
        []


go : Xm.File.Song -> Set (List Int) -> State -> Int -> List Step -> List Step
go song seen state count done =
    let
        patternIndex : Int
        patternIndex =
            FlatArray.get state.order song.orders |> Maybe.withDefault 0

        pattern : Xm.File.Pattern
        pattern =
            FlatArray.get patternIndex song.patterns |> Maybe.withDefault { rows = 64, cells = FlatArray.empty }

        -- Where the song is. The same place again means that it repeats itself.
        place : List Int
        place =
            state.order :: state.row :: List.concatMap runningLoop (List.indexedMap Tuple.pair state.loops)
    in
    if count >= longest || Set.member place seen then
        List.reverse done

    else
        let
            ( flow, loops ) =
                rowFlow
                    state
                    (FlatArray.slice (state.row * song.channels) ((state.row + 1) * song.channels) pattern.cells)
        in
        if flow.speed == 0 then
            -- The song is stopped.
            List.reverse done

        else
            let
                next : Int
                next =
                    if flow.loop then
                        flow.target

                    else
                        state.row + 1

                after : State
                after =
                    if flow.jump || next >= pattern.rows then
                        let
                            order : Int
                            order =
                                if flow.order + 1 >= FlatArray.length song.orders then
                                    song.restart

                                else
                                    flow.order + 1
                        in
                        { order = order
                        , row = startRow song order flow.target
                        , speed = flow.speed
                        , bpm = flow.bpm
                        , loops = loops
                        , target = 0
                        }

                    else
                        { state | row = next, speed = flow.speed, bpm = flow.bpm, loops = loops, target = flow.target }
            in
            go song
                (Set.insert place seen)
                after
                (count + 1)
                ({ pattern = patternIndex, row = state.row, speed = flow.speed, bpm = flow.bpm, times = flow.times }
                    :: done
                )


{-| A break can go to a row the next pattern doesn't have: then it starts at the first.
-}
startRow : Xm.File.Song -> Int -> Int -> Int
startRow song order row =
    let
        rows : Int
        rows =
            FlatArray.get order song.orders
                |> Maybe.andThen (\index -> FlatArray.get index song.patterns)
                |> Maybe.map .rows
                |> Maybe.withDefault 64
    in
    if row < rows then
        row

    else
        0


runningLoop : ( Int, ( Int, Int ) ) -> List Int
runningLoop ( channel, ( row, left ) ) =
    if left > 0 then
        [ channel, row, left ]

    else
        []


rowFlow : State -> FlatArray Xm.File.Cell -> ( Flow, List ( Int, Int ) )
rowFlow state cells =
    let
        start : Flow
        start =
            { order = state.order
            , target = state.target
            , jump = False
            , loop = False
            , times = 1
            , speed = state.speed
            , bpm = state.bpm
            }
    in
    if FlatArray.isEmpty cells then
        ( start, state.loops )

    else
        List.map2 Tuple.pair (FlatArray.toList cells) state.loops
            |> List.foldl
                (\( cell, loop ) ( flow, loops ) ->
                    let
                        ( flowAfter, loopAfter ) =
                            cellFlow state.row cell flow loop
                    in
                    ( flowAfter, loopAfter :: loops )
                )
                ( start, [] )
            |> Tuple.mapSecond (\loops -> List.reverse loops ++ List.drop (FlatArray.length cells) state.loops)


cellFlow : Int -> Xm.File.Cell -> Flow -> ( Int, Int ) -> ( Flow, ( Int, Int ) )
cellFlow row cell flow (( loopRow, left ) as loop) =
    let
        high : Int
        high =
            cell.param // 16

        low : Int
        low =
            modBy 16 cell.param
    in
    case cell.effect of
        0x0B ->
            ( { flow | order = cell.param - 1, target = 0, jump = True }, loop )

        0x0D ->
            ( { flow
                | target =
                    if high * 10 + low <= 63 then
                        high * 10 + low

                    else
                        0
                , jump = True
              }
            , loop
            )

        0x0E ->
            if high == 6 then
                if low == 0 then
                    ( flow, ( row, left ) )

                else if left == 0 then
                    ( { flow | target = loopRow, loop = True }, ( loopRow, low ) )

                else if left > 1 then
                    ( { flow | target = loopRow, loop = True }, ( loopRow, left - 1 ) )

                else
                    ( flow, ( loopRow, 0 ) )

            else if high == 14 then
                ( { flow | times = low + 1 }, loop )

            else
                ( flow, loop )

        0x0F ->
            if cell.param >= 32 then
                ( { flow | bpm = cell.param }, loop )

            else
                ( { flow | speed = cell.param }, loop )

        _ ->
            ( flow, loop )


{-| How many samples a tick is, at this sample rate: rounded down, as FastTracker 2 does.
-}
tickSamples : Int -> Int -> Int
tickSamples sampleRate bpm =
    5 * sampleRate // (2 * bpm)
