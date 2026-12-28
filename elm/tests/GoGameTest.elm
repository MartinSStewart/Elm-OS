module GoGameTest exposing (suite)

{-| The Go app: the rules of go it knows, and a game against the computer with what the
computer would say made up. GoGameNetTest.elm has the neural network itself.
-}

import Array
import Expect
import GoGame
import GoGame.Bot
import GoGame.Rules
import GoGame.Types
import Set
import Test exposing (Test)
import TestEvent


suite : Test
suite =
    Test.describe "Go"
        [ rules
        , game
        ]



-- THE RULES


at : Int -> Int -> GoGame.Rules.Move
at column row =
    GoGame.Rules.Play (GoGame.Rules.point column row)


{-| The position after these moves, or why the last one couldn't be played.
-}
after : List GoGame.Rules.Move -> Result GoGame.Rules.Refusal GoGame.Rules.Position
after moves =
    List.foldl (\move -> Result.andThen (GoGame.Rules.play move))
        (Ok (GoGame.Rules.start 0))
        moves


{-| A stone at (1,1) that Black takes by playing at (2,1), which White may not take back at
once.
-}
koShape : List GoGame.Rules.Move
koShape =
    [ at 1 0, at 2 0, at 0 1, at 3 1, at 1 2, at 2 2, at 9 9, at 1 1, at 2 1 ]


rules : Test
rules =
    Test.describe "Rules"
        [ Test.test "a stone with no free point beside it is taken"
            (\() ->
                after [ at 1 0, at 0 0, at 0 1 ]
                    |> Result.map (\position -> ( GoGame.Rules.stoneAt (GoGame.Rules.point 0 0) position, position.blackTook ))
                    |> Expect.equal (Ok ( Nothing, 1 ))
            )
        , Test.test "a stone can't be put where it would have no free point"
            (\() ->
                after [ at 1 0, at 5 5, at 0 1, at 0 0 ]
                    |> Expect.equal (Err GoGame.Rules.Suicide)
            )
        , Test.test "a ko can't be taken back at once"
            (\() ->
                after (koShape ++ [ at 1 1 ])
                    |> Expect.equal (Err GoGame.Rules.Ko)
            )
        , Test.test "a ko can be taken back after a move elsewhere"
            (\() ->
                after (koShape ++ [ at 8 8, at 8 7, at 1 1 ])
                    |> Result.map .whiteTook
                    |> Expect.equal (Ok 1)
            )
        , Test.test "Chinese rules count each side's stones and the points only they border"
            (\() ->
                after (walls ++ [ GoGame.Rules.Pass, at 0 0 ])
                    |> Result.map
                        (\position ->
                            ( counted GoGame.Rules.Chinese [] [] position, counted GoGame.Rules.Chinese [ 0 ] [] position )
                        )
                    |> Expect.equal (Ok ( ( 13, 92 ), ( 78, 91 ) ))
            )
        , Test.test "Japanese rules count surrounded points and lost stones, but not the stones standing"
            (\() ->
                after (walls ++ [ GoGame.Rules.Pass, at 0 0 ])
                    |> Result.map (counted GoGame.Rules.Japanese [ 0 ] [])
                    |> Expect.equal (Ok ( 66, 78 ))
            )
        , Test.test "Japanese rules count no point that is nobody's, as in a seki"
            (\() ->
                after walls
                    |> Result.map (\position -> ( counted GoGame.Rules.Japanese [] [ 1, 2 ] position, counted GoGame.Rules.Chinese [] [ 1, 2 ] position ))
                    |> Expect.equal (Ok ( ( 63, 78 ), ( 78, 91 ) ))
            )
        , Test.test "Japanese rules count a stone taken during the game"
            (\() ->
                after koShape
                    |> Result.map (\position -> (GoGame.Rules.score GoGame.Rules.Japanese { dead = Set.empty, open = Set.empty } position).blackPrisoners)
                    |> Expect.equal (Ok 1)
            )
        , Test.test "a head start puts Black's stones down and White moves first"
            (\() ->
                let
                    position =
                        GoGame.Rules.start 4
                in
                ( position.turn
                , Array.foldl
                    (\stone count ->
                        if stone == Just GoGame.Rules.Black then
                            count + 1

                        else
                            count
                    )
                    0
                    position.stones
                )
                    |> Expect.equal ( GoGame.Rules.White, 4 )
            )
        ]


{-| Black's and White's points, with these points' stones lost and these nobody's.
-}
counted : GoGame.Rules.Ruleset -> List Int -> List Int -> GoGame.Rules.Position -> ( Int, Int )
counted ruleset dead open position =
    let
        total =
            GoGame.Rules.score ruleset { dead = Set.fromList dead, open = Set.fromList open } position
    in
    ( total.black, total.white )


{-| Black's wall down the sixth column and White's beside it down the seventh.
-}
walls : List GoGame.Rules.Move
walls =
    List.concatMap (\row -> [ at 5 row, at 6 row ]) (List.range 0 (GoGame.Rules.size - 1))



-- A GAME


click : GoGame.Types.UiId -> ( GoGame.Model, GoGame.OutMsg ) -> ( GoGame.Model, GoGame.OutMsg )
click id ( model, _ ) =
    GoGame.onClick TestEvent.event id model


{-| A game started with the player on this side.
-}
startedAs : GoGame.Rules.Side -> ( GoGame.Model, GoGame.OutMsg )
startedAs side =
    ( GoGame.init, GoGame.NoOutMsg )
        |> click (GoGame.Types.ChooseSide (Just side))
        |> click GoGame.Types.StartGame


{-| The computer answers the job it was last asked for with this move.
-}
computerPlays : GoGame.Rules.Move -> ( GoGame.Model, GoGame.OutMsg ) -> ( GoGame.Model, GoGame.OutMsg )
computerPlays move ( model, outMsg ) =
    case outMsg of
        GoGame.Judge id _ ->
            GoGame.judged 0
                id
                (Just
                    { moves = [ ( move, 1 ) ]
                    , blackWins = 0.5
                    , blackLead = 0
                    , ownership = List.repeat GoGame.Rules.area 0
                    }
                )
                model

        GoGame.NoOutMsg ->
            ( model, GoGame.NoOutMsg )


movesOf : ( GoGame.Model, GoGame.OutMsg ) -> List GoGame.Rules.Move
movesOf ( model, _ ) =
    case model.game of
        Just current ->
            List.reverse current.moves

        Nothing ->
            []


askedFor : ( GoGame.Model, GoGame.OutMsg ) -> Maybe (List GoGame.Rules.Move)
askedFor ( _, outMsg ) =
    case outMsg of
        GoGame.Judge _ job ->
            Just job.moves

        GoGame.NoOutMsg ->
            Nothing


point : Int -> Int -> GoGame.Types.UiId
point column row =
    GoGame.Types.Intersection (GoGame.Rules.point column row)


game : Test
game =
    Test.describe "A game against the computer"
        [ Test.test "the player's stone is put down and the computer is asked"
            (\() ->
                startedAs GoGame.Rules.Black
                    |> click (point 3 3)
                    |> askedFor
                    |> Expect.equal (Just [ at 3 3 ])
            )
        , Test.test "the computer moves first as Black"
            (\() ->
                startedAs GoGame.Rules.White
                    |> askedFor
                    |> Expect.equal (Just [])
            )
        , Test.test "the computer's move is put on the board"
            (\() ->
                startedAs GoGame.Rules.Black
                    |> click (point 3 3)
                    |> computerPlays (at 9 9)
                    |> movesOf
                    |> Expect.equal [ at 3 3, at 9 9 ]
            )
        , Test.test "no second stone before the computer has moved"
            (\() ->
                startedAs GoGame.Rules.Black
                    |> click (point 3 3)
                    |> click (point 4 4)
                    |> movesOf
                    |> Expect.equal [ at 3 3 ]
            )
        , Test.test "take back undoes the player's move and the answer to it"
            (\() ->
                startedAs GoGame.Rules.Black
                    |> click (point 3 3)
                    |> computerPlays (at 9 9)
                    |> click GoGame.Types.TakeBack
                    |> movesOf
                    |> Expect.equal []
            )
        , Test.test "two passes end the game, and play on takes them back"
            (\() ->
                let
                    over =
                        startedAs GoGame.Rules.Black
                            |> click (point 3 3)
                            |> computerPlays (at 9 9)
                            |> click GoGame.Types.PassTurn
                            |> computerPlays GoGame.Rules.Pass
                in
                ( movesOf over, movesOf (click GoGame.Types.PlayOn over) )
                    |> Expect.equal
                        ( [ at 3 3, at 9 9, GoGame.Rules.Pass, GoGame.Rules.Pass ]
                        , [ at 3 3, at 9 9 ]
                        )
            )
        , Test.test "once the game is counted, a click on a group marks it lost and another unmarks it"
            (\() ->
                let
                    over =
                        startedAs GoGame.Rules.Black
                            |> click (point 3 3)
                            |> computerPlays (at 9 9)
                            |> click GoGame.Types.PassTurn
                            |> computerPlays GoGame.Rules.Pass

                    marked =
                        click (point 3 3) over

                    phaseOf ( model, _ ) =
                        Maybe.map .phase model.game
                in
                ( phaseOf marked == phaseOf over, phaseOf (click (point 3 3) marked) == phaseOf over, movesOf marked == movesOf over )
                    |> Expect.equal ( False, True, True )
            )
        , Test.test "the network is told the rules that were chosen"
            (\() ->
                let
                    told ( _, outMsg ) =
                        case outMsg of
                            GoGame.Judge _ job ->
                                Just ( job.rules, job.komi )

                            GoGame.NoOutMsg ->
                                Nothing
                in
                ( GoGame.init, GoGame.NoOutMsg )
                    |> click (GoGame.Types.ChooseRules GoGame.Rules.Japanese)
                    |> click (GoGame.Types.ChooseSide (Just GoGame.Rules.White))
                    |> click GoGame.Types.StartGame
                    |> told
                    |> Expect.equal (Just ( GoGame.Rules.Japanese, 6.5 ))
            )
        , Test.test "the computer passes when the network would"
            (\() ->
                GoGame.Bot.choose GoGame.Bot.Beginner
                    0
                    (GoGame.Rules.start 0)
                    { moves = [ ( GoGame.Rules.Pass, 0.9 ), ( at 3 3, 0.1 ) ]
                    , blackWins = 0.5
                    , blackLead = 0
                    , ownership = List.repeat GoGame.Rules.area 0
                    }
                    |> Expect.equal GoGame.Rules.Pass
            )
        ]
