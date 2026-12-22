module LichessSoundsTest exposing (suite)

import Expect
import Lichess.Chess
import Lichess.Sounds
import Test exposing (Test)
import Time


{-| The game after these moves.
-}
game : List String -> Lichess.Sounds.Watched
game moves =
    { id = "a"
    , moves = List.length moves
    , position = List.foldl Lichess.Chess.applyUci Lichess.Chess.start moves
    , isOver = False
    }


tickAt : Int -> Bool -> Maybe Lichess.Sounds.Watched -> Lichess.Sounds.Model -> Lichess.Sounds.Model
tickAt ms shown watched model =
    Lichess.Sounds.tick { shown = shown, now = Time.millisToPosix (1800000000000 + ms) } watched model


{-| What starts to play when the game goes from one to the other, in order.
-}
heard : Bool -> Maybe Lichess.Sounds.Watched -> Lichess.Sounds.Watched -> List Lichess.Sounds.Sound
heard shown before after =
    Lichess.Sounds.init
        |> tickAt 0 False before
        |> tickAt 20 shown (Just after)
        |> .playing
        |> List.reverse
        |> List.map .sound


suite : Test
suite =
    Test.describe "Lichess.Sounds"
        [ Test.test "each change of the game has its sound"
            (\_ ->
                let
                    opening =
                        [ "e2e4", "d7d5" ]

                    ended =
                        game opening
                in
                Expect.equal
                    [ [ Lichess.Sounds.Started ]
                    , [ Lichess.Sounds.Moved ]
                    , [ Lichess.Sounds.Captured ]
                    , [ Lichess.Sounds.Checked ]
                    , [ Lichess.Sounds.Moved, Lichess.Sounds.Captured ]
                    , [ Lichess.Sounds.Ended ]
                    ]
                    [ heard True Nothing (game [])
                    , heard True (Just (game [])) (game [ "e2e4" ])
                    , heard True (Just (game opening)) (game (opening ++ [ "e4d5" ]))
                    , heard True (Just (game opening)) (game (opening ++ [ "f1b5" ]))
                    , heard True (Just (game [ "e2e4" ])) (game (opening ++ [ "e4d5" ]))
                    , heard True (Just ended) { ended | isOver = True }
                    ]
            )
        , Test.test "silent when nothing changed, a move is taken back, a game under way is opened, or the app is closed"
            (\_ ->
                let
                    now =
                        game [ "e2e4", "d7d5" ]
                in
                Expect.equal [ [], [], [], [] ]
                    [ heard True (Just now) now
                    , heard True (Just now) (game [ "e2e4" ])
                    , heard True Nothing now
                    , heard False (Just (game [ "e2e4" ])) now
                    ]
            )
        , Test.test "a sound is dropped once it has ended, or when the clock is set back"
            (\_ ->
                let
                    started =
                        Lichess.Sounds.init |> tickAt 0 True (Just (game []))
                in
                Expect.equal [ 1, 1, 0, 0 ]
                    (List.map List.length
                        [ started.playing
                        , (tickAt 500 True (Just (game [])) started).playing
                        , (tickAt 2000 True (Just (game [])) started).playing
                        , (tickAt -60000 True (Just (game [])) started).playing
                        ]
                    )
            )
        ]
