module TicTacToeTest exposing (suite)

import Expect
import Keyboard
import Test exposing (Test)
import TestEvent
import TicTacToe


{-| Places marks on the squares in order, starting with X.
-}
play : List Int -> TicTacToe.Model
play squares =
    List.foldl TicTacToe.press TicTacToe.init squares


suite : Test
suite =
    Test.describe "TicTacToe"
        [ Test.test "X starts" (\_ -> TicTacToe.init.next |> Expect.equal TicTacToe.X)
        , Test.test "marks alternate"
            (\_ ->
                (play [ 0, 4 ]).squares
                    |> Expect.equal
                        [ Just TicTacToe.X
                        , Nothing
                        , Nothing
                        , Nothing
                        , Just TicTacToe.O
                        , Nothing
                        , Nothing
                        , Nothing
                        , Nothing
                        ]
            )
        , Test.test "a square can't be taken twice"
            (\_ -> Expect.equal (play [ 0, 0 ]) (play [ 0 ]))
        , Test.test "a square off the board is ignored"
            (\_ -> Expect.equal (play [ 9 ]) TicTacToe.init)
        , Test.test "three in a row wins"
            (\_ -> Expect.equal (TicTacToe.status (play [ 0, 3, 1, 4, 2 ])) (TicTacToe.Won TicTacToe.X [ 0, 1, 2 ]))
        , Test.test "a diagonal wins"
            (\_ -> Expect.equal (TicTacToe.status (play [ 2, 0, 4, 1, 6 ])) (TicTacToe.Won TicTacToe.X [ 2, 4, 6 ]))
        , Test.test "O can win"
            (\_ -> Expect.equal (TicTacToe.status (play [ 0, 3, 1, 4, 8, 5 ])) (TicTacToe.Won TicTacToe.O [ 3, 4, 5 ]))
        , Test.test "a full board with no line is a draw"
            -- X O X / X O O / O X X
            (\_ -> Expect.equal (TicTacToe.status (play [ 0, 1, 2, 4, 3, 5, 7, 6, 8 ])) TicTacToe.Draw)
        , Test.test "nothing changes after a win"
            (\_ -> Expect.equal (play [ 0, 3, 1, 4, 2, 5, 8 ]) (play [ 0, 3, 1, 4, 2 ]))
        , Test.test "an unfinished game is still playing"
            (\_ -> Expect.equal (TicTacToe.status (play [ 0, 4 ])) TicTacToe.Playing)
        , Test.test "the digits are the squares as on the number pad, and Enter starts again"
            (\_ ->
                let
                    typed : List Keyboard.Key -> TicTacToe.Model
                    typed keys =
                        List.foldl
                            (\key model ->
                                TicTacToe.onKey TestEvent.event { key = key, repeat = False } model |> Tuple.first
                            )
                            TicTacToe.init
                            keys
                in
                ( typed (List.map Keyboard.Character [ "7", "5", "3", "0" ])
                , typed [ Keyboard.Character "7", Keyboard.Enter ]
                )
                    |> Expect.equal ( play [ 0, 4, 8 ], TicTacToe.init )
            )
        ]
