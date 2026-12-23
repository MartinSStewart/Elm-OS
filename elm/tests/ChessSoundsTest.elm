module ChessSoundsTest exposing (suite)

import Chess.Rules
import Chess.Sounds
import Expect
import Test exposing (Test)


{-| The sound of the last of these moves.
-}
heard : { isOver : Bool } -> List String -> Chess.Sounds.Sound
heard { isOver } moves =
    let
        position played =
            List.foldl Chess.Rules.applyUci Chess.Rules.start played
    in
    Chess.Sounds.ofMove
        { before = position (List.take (List.length moves - 1) moves), after = position moves, isOver = isOver }


{-| A time like today's, plus this many milliseconds.
-}
at : Int -> Int
at ms =
    1800000000000 + ms


suite : Test
suite =
    Test.describe "Chess.Sounds"
        [ Test.test "each kind of move has its sound"
            (\_ ->
                Expect.equal
                    [ Chess.Sounds.Moved, Chess.Sounds.Captured, Chess.Sounds.Checked, Chess.Sounds.Ended ]
                    [ heard { isOver = False } [ "e2e4" ]
                    , heard { isOver = False } [ "e2e4", "d7d5", "e4d5" ]
                    , heard { isOver = False } [ "e2e4", "d7d5", "f1b5" ]
                    , heard { isOver = True } [ "e2e4", "d7d5", "f1b5" ]
                    ]
            )
        , Test.test "a sound waits for the one before it"
            (\_ ->
                Chess.Sounds.init
                    |> Chess.Sounds.play (at 0) Chess.Sounds.Moved
                    |> Chess.Sounds.play (at 0) Chess.Sounds.Captured
                    |> List.map .sound
                    |> Expect.equal [ Chess.Sounds.Captured, Chess.Sounds.Moved ]
            )
        , Test.test "a sound is dropped once it has ended, or when the clock is set back"
            (\_ ->
                let
                    started =
                        Chess.Sounds.play (at 0) Chess.Sounds.Started Chess.Sounds.init
                in
                Expect.equal [ 1, 0, 0 ]
                    (List.map (\ms -> List.length (Chess.Sounds.forgetEnded (at ms) started)) [ 500, 2000, -60000 ])
            )
        ]
