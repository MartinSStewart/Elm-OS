module LichessSoundsTest exposing (suite)

import Expect
import Lichess.Chess
import Lichess.Sounds
import Test exposing (Test)


{-| The sound of the last of these moves.
-}
heard : { isOver : Bool } -> List String -> Lichess.Sounds.Sound
heard { isOver } moves =
    let
        position played =
            List.foldl Lichess.Chess.applyUci Lichess.Chess.start played
    in
    Lichess.Sounds.ofMove
        { before = position (List.take (List.length moves - 1) moves), after = position moves, isOver = isOver }


{-| A time like today's, plus this many milliseconds.
-}
at : Int -> Int
at ms =
    1800000000000 + ms


suite : Test
suite =
    Test.describe "Lichess.Sounds"
        [ Test.test "each kind of move has its sound"
            (\_ ->
                Expect.equal
                    [ Lichess.Sounds.Moved, Lichess.Sounds.Captured, Lichess.Sounds.Checked, Lichess.Sounds.Ended ]
                    [ heard { isOver = False } [ "e2e4" ]
                    , heard { isOver = False } [ "e2e4", "d7d5", "e4d5" ]
                    , heard { isOver = False } [ "e2e4", "d7d5", "f1b5" ]
                    , heard { isOver = True } [ "e2e4", "d7d5", "f1b5" ]
                    ]
            )
        , Test.test "a sound waits for the one before it"
            (\_ ->
                Lichess.Sounds.init
                    |> Lichess.Sounds.play (at 0) Lichess.Sounds.Moved
                    |> Lichess.Sounds.play (at 0) Lichess.Sounds.Captured
                    |> List.map .sound
                    |> Expect.equal [ Lichess.Sounds.Captured, Lichess.Sounds.Moved ]
            )
        , Test.test "a sound is dropped once it has ended, or when the clock is set back"
            (\_ ->
                let
                    started =
                        Lichess.Sounds.play (at 0) Lichess.Sounds.Started Lichess.Sounds.init
                in
                Expect.equal [ 1, 0, 0 ]
                    (List.map (\ms -> List.length (Lichess.Sounds.forgetEnded (at ms) started)) [ 500, 2000, -60000 ])
            )
        ]
