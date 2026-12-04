module TypeCheckTest exposing (saving, suite)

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

                            ( _, TypeCheck.Checked problems _ _ ) ->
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


{-| What the checks found comes back after a restart (TypeCheck.toSave, restore): each
module whose text is the same keeps its interface, so only the others are checked again.
-}
saving : Test
saving =
    let
        textA =
            "module A exposing (a)\n\n\na : Int\na =\n    1\n"

        shownB =
            { module_ = "B", revision = 1, text = \() -> "module B exposing (b)\n\nimport A\n\n\nb : Int\nb =\n    A.a + 1\n" }

        -- Frames until B is checked, and how many of them stepped (worked on A or B).
        frames : (String -> Maybe String) -> TypeCheck.TypeCheckCache -> ( TypeCheck.TypeCheckCache, Int )
        frames moduleText start =
            let
                go left steps cache =
                    if left <= 0 || TypeCheck.latest "B" cache /= Nothing then
                        ( cache, steps )

                    else
                        let
                            next =
                                TypeCheck.frame 1000 moduleText (Just shownB) cache
                        in
                        go (left - 1)
                            (if TypeCheck.progress next /= Nothing then
                                steps + 1

                             else
                                steps
                            )
                            next
            in
            go 20 0 start

        sameA name =
            if name == "A" then
                Just textA

            else
                Nothing

        ( checked, _ ) =
            frames sameA TypeCheck.emptyCache

        saved =
            TypeCheck.toSave checked |> Maybe.map Tuple.first
    in
    Test.describe "saving"
        [ Test.test "there is something to save once B is checked"
            (\_ -> saved |> Maybe.map (\_ -> True) |> Expect.equal (Just True))
        , Test.test "B's check comes back as it was (but its record fields, which aren't saved)"
            (\_ ->
                case saved of
                    Just bytes ->
                        TypeCheck.restore sameA bytes TypeCheck.emptyCache
                            |> TypeCheck.latest "B"
                            |> Expect.equal (TypeCheck.latest "B" checked |> Maybe.map (\check -> { check | fields = Nothing }))

                    Nothing ->
                        Expect.fail "nothing saved"
            )
        , Test.test "with A changed since, A is checked again"
            (\_ ->
                case saved of
                    Just bytes ->
                        let
                            changedA name =
                                if name == "A" then
                                    Just (textA ++ "\n\nc : Int\nc =\n    2\n")

                                else
                                    Nothing

                            restored =
                                TypeCheck.restore changedA bytes TypeCheck.emptyCache
                                    |> TypeCheck.forgetResults
                        in
                        frames changedA restored
                            |> Tuple.second
                            -- The packages, A, then B.
                            |> Expect.equal 2

                    Nothing ->
                        Expect.fail "nothing saved"
            )
        , Test.test "with A the same, only B is checked again"
            (\_ ->
                case saved of
                    Just bytes ->
                        TypeCheck.restore sameA bytes TypeCheck.emptyCache
                            |> TypeCheck.forgetResults
                            |> frames sameA
                            |> Tuple.second
                            -- Reading the packages' interfaces, then B.
                            |> Expect.equal 1

                    Nothing ->
                        Expect.fail "nothing saved"
            )
        ]
