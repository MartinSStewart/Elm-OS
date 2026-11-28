module TypeCheckTest exposing (suite)

import Dict
import Expect
import Test exposing (Test)
import TypeCheck


{-| The Code app's type check, on two small modules of their own: `B` imports `A`.
-}
suite : Test
suite =
    let
        modules =
            Dict.fromList
                [ ( "A", "module A exposing (a)\n\n\na : Int\na =\n    1\n" ) ]

        moduleText name =
            Dict.get name modules

        -- Steps until the check of B is done.
        check : String -> Result String (List TypeCheck.Problem)
        check text =
            let
                go : Int -> TypeCheck.TypeCheckCache -> Result String (List TypeCheck.Problem)
                go left cache =
                    if left <= 0 then
                        Err "too many steps"

                    else
                        case TypeCheck.step moduleText "B" text cache of
                            ( next, TypeCheck.Working _ ) ->
                                go (left - 1) next

                            ( _, TypeCheck.Checked problems ) ->
                                Ok problems
            in
            go 10 TypeCheck.emptyCache

        summary problem =
            ( problem.title, problem.startLine, problem.startColumn )
    in
    Test.describe "TypeCheck"
        [ Test.test "no problems"
            (\_ ->
                check "module B exposing (b)\n\nimport A\n\n\nb : Int\nb =\n    A.a + 1\n"
                    |> Expect.equal (Ok [])
            )
        , Test.test "a type mismatch with an imported value, where it is"
            (\_ ->
                check "module B exposing (b)\n\nimport A\n\n\nb : String\nb =\n    A.a\n"
                    |> Result.map (List.map summary)
                    |> Expect.equal (Ok [ ( "TYPE MISMATCH", 8, 5 ) ])
            )
        , Test.test "a module that isn't there"
            (\_ ->
                check "module B exposing (b)\n\nimport Nowhere\n\n\nb : Int\nb =\n    1\n"
                    |> Result.map (List.map .title)
                    |> Expect.equal (Ok [ "MODULE NOT FOUND" ])
            )
        ]
