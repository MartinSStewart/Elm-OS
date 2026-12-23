module TypeCheckTest exposing (beforeBuild, changes, codeRules, saving, sharedAliases, suite)

import Bytes exposing (Bytes)
import Bytes.Encode
import Code
import Code.Types
import Compiler.Checker
import Compiler.IR.Canonical
import Compiler.Parse.Module
import Dict
import Effect
import Expect
import LargeData
import SeqDict
import Test exposing (Test)
import TypeCheck
import TypeCheck.Changes
import TypeCheck.Packages
import TypeCheck.Run
import TypeCheck.Saved
import TypeCheckWorker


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

        -- Frames until the check of B is done.
        check : String -> Result String (List TypeCheck.Problem)
        check text =
            TypeCheckWorker.checked moduleText { module_ = "B", revision = 1, text = \() -> text } TypeCheck.emptyCache
                |> Tuple.first
                |> TypeCheck.latest "B"
                |> Maybe.map (\found -> Ok found.problems)
                |> Maybe.withDefault (Err "not checked")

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
        , Test.test "a syntax error, and a type mismatch elsewhere still found"
            (\_ ->
                check "module B exposing (b, c)\n\nimport A\n\n\nb : Int\nb =\n    A.a +\n\n\nc : String\nc =\n    A.a\n"
                    |> Result.map (\problems -> List.map summary (List.drop 1 problems))
                    |> Expect.equal (Ok [ ( "TYPE MISMATCH", 13, 5 ) ])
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

        -- Frames until B is checked, and how many of them sent jobs (for A or B).
        frames : (String -> Maybe String) -> TypeCheck.TypeCheckCache -> ( TypeCheck.TypeCheckCache, Int )
        frames moduleText start =
            TypeCheckWorker.checked moduleText shownB start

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
                        TypeCheck.restore { moduleText = sameA, saved = bytes, shipped = Nothing } TypeCheck.emptyCache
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
                                TypeCheck.restore { moduleText = changedA, saved = bytes, shipped = Nothing } TypeCheck.emptyCache
                                    |> TypeCheck.forgetResults
                        in
                        frames changedA restored
                            |> Tuple.second
                            -- A, then B, then the code rules.
                            |> Expect.equal 3

                    Nothing ->
                        Expect.fail "nothing saved"
            )
        , Test.test "with A the same, only B is checked again"
            (\_ ->
                case saved of
                    Just bytes ->
                        TypeCheck.restore { moduleText = sameA, saved = bytes, shipped = Nothing } TypeCheck.emptyCache
                            |> TypeCheck.forgetResults
                            |> frames sameA
                            |> Tuple.second
                            -- B alone, then the code rules.
                            |> Expect.equal 2

                    Nothing ->
                        Expect.fail "nothing saved"
            )
        , Test.test "with a change to A that doesn't change what it gives others, C (between A and B) isn't checked again"
            (\_ -> sendsAfter "module A exposing (a)\n\n\na : Int\na =\n    2\n" |> Expect.equal (Just 3))
        , Test.test "with one that does, it is"
            (\_ -> sendsAfter "module A exposing (a, c)\n\n\na : Int\na =\n    1\n\n\nc : Int\nc =\n    2\n" |> Expect.equal (Just 4))
        , Test.test "nothing saved: A is as the build came with it, checked"
            (\_ ->
                let
                    checkedA : TypeCheck.Run.Checked
                    checkedA =
                        TypeCheck.Run.check { text = textA, imports = [], fields = False }

                    shipped : Bytes
                    shipped =
                        TypeCheck.Saved.encodeModules
                            { stamps = 1
                            , modules =
                                [ ( "A"
                                  , { hash = checkedA.hash
                                    , length = String.length textA
                                    , imports = []
                                    , stamp = 1
                                    , interface = checkedA.interface
                                    , aliases = checkedA.aliases
                                    , collected = checkedA.collected
                                    , problems = []
                                    }
                                  )
                                ]
                            }
                            |> Bytes.Encode.encode
                in
                TypeCheck.restore { moduleText = sameA, saved = TypeCheck.Run.empty, shipped = Just (LargeData.set shipped) } TypeCheck.emptyCache
                    |> frames sameA
                    |> Tuple.second
                    -- B alone, then the code rules.
                    |> Expect.equal 2
            )
        ]


{-| How many frames send jobs to check B again, which imports C, which imports A, after A's text
changed to this: one for each module checked, and one for the code rules.
-}
sendsAfter : String -> Maybe Int
sendsAfter newA =
    let
        moduleText : String -> String -> Maybe String
        moduleText a name =
            case name of
                "A" ->
                    Just a

                "C" ->
                    Just "module C exposing (c)\n\nimport A\n\n\nc : Int\nc =\n    A.a\n"

                _ ->
                    Nothing

        shownB : TypeCheck.Shown
        shownB =
            { module_ = "B", revision = 1, text = \() -> "module B exposing (b)\n\nimport C\n\n\nb : Int\nb =\n    C.c\n" }
    in
    TypeCheckWorker.checked (moduleText "module A exposing (a)\n\n\na : Int\na =\n    1\n") shownB TypeCheck.emptyCache
        |> Tuple.first
        |> TypeCheck.toSave
        |> Maybe.map
            (\( saved, _ ) ->
                TypeCheck.restore { moduleText = moduleText newA, saved = saved, shipped = Nothing } TypeCheck.emptyCache
                    |> TypeCheck.forgetResults
                    |> TypeCheckWorker.checked (moduleText newA) shownB
                    |> Tuple.second
            )


{-| Checking only the top level values that changed (TypeCheck.Changes, TypeCheck.OnlyChanges).
-}
changes : Test
changes =
    let
        before : String
        before =
            "module B exposing (b, c)\n\nimport Dict\n\n\n{-| B.\n-}\nb : Int\nb =\n    c + 1\n\n\nc : Int\nc =\n    d\n\n\nd =\n    2\n"

        changed : String -> String -> Maybe (List String)
        changed from to =
            TypeCheck.Changes.values before (String.replace from to before)

        -- The problems found, and whether only the changes are checked yet, after some frames
        -- half a second apart that started from `before` checked.
        after : Int -> String -> Maybe ( List ( String, Int ), Bool )
        after frames text =
            List.foldl
                (\_ cache ->
                    TypeCheck.frame 500 (\_ -> Nothing) (Just { module_ = "B", revision = 2, text = \() -> text }) cache
                        |> TypeCheckWorker.answerAll (\_ -> Nothing)
                )
                (TypeCheckWorker.checked (\_ -> Nothing) { module_ = "B", revision = 1, text = \() -> before } TypeCheck.emptyCache |> Tuple.first)
                (List.range 1 frames)
                |> TypeCheck.latest "B"
                |> Maybe.andThen
                    (\found ->
                        if found.revision == 2 then
                            Just ( List.map (\problem -> ( problem.title, problem.startLine )) found.problems, found.rules == TypeCheck.OnlyChanges )

                        else
                            Nothing
                    )

        wrong : String
        wrong =
            String.replace "c + 1" "c ++ \"\"" before
    in
    Test.describe "changes"
        [ Test.test "a value's code" (\_ -> changed "c + 1" "c + 2" |> Expect.equal (Just [ "b" ]))
        , Test.test "a new value" (\_ -> changed "d =\n    2" "d =\n    2\n\n\ne : Int\ne =\n    3" |> Expect.equal (Just [ "e" ]))
        , Test.test "a comment" (\_ -> changed "| B." "| It's B." |> Expect.equal (Just []))
        , Test.test "an annotation" (\_ -> changed "c : Int" "c : Float" |> Expect.equal Nothing)
        , Test.test "an import" (\_ -> changed "import Dict" "import Set" |> Expect.equal Nothing)
        , Test.test "a value that is gone" (\_ -> changed "d =\n    2" "" |> Expect.equal Nothing)
        , Test.test "an error in a changed value is found first" (\_ -> after 2 wrong |> Expect.equal (Just ( [ ( "TYPE MISMATCH", 10 ) ], True )))
        , Test.test "and is the same once the module is checked" (\_ -> after 5 wrong |> Expect.equal (Just ( [ ( "TYPE MISMATCH", 10 ) ], False )))
        , Test.test "an error in a value without an annotation that another uses"
            (\_ ->
                -- c's use of it is only found with the module.
                [ after 2, after 5 ]
                    |> List.map (\check -> check (String.replace "d =\n    2" "d =\n    \"2\"" before))
                    |> Expect.equal [ Just ( [], True ), Just ( [ ( "TYPE MISMATCH", 15 ) ], False ) ]
            )
        ]


{-| The code rules' errors (Rules.Config) in the module shown, and its text with them fixed.
-}
codeRules : Test
codeRules =
    let
        check : List ( String, String ) -> String -> Maybe ( List ( String, Int ), TypeCheck.RulesCheck )
        check modules text =
            TypeCheckWorker.checked (\name -> Dict.get name (Dict.fromList modules)) { module_ = "B", revision = 1, text = \() -> text } TypeCheck.emptyCache
                |> Tuple.first
                |> TypeCheck.latest "B"
                |> Maybe.map (\found -> ( List.map (\problem -> ( problem.title, problem.startLine )) found.problems, found.rules ))
    in
    Test.describe "code rules"
        [ Test.test "an import with an alias, and the fix"
            (\_ ->
                check [] "module B exposing (b)\n\nimport Dict as D\n\n\nb =\n    D.empty\n"
                    |> Expect.equal
                        (Just
                            ( [ ( "QualifiedImports", 3 ) ]
                            , TypeCheck.RulesDone (Just "module B exposing (b)\n\nimport Dict\n\n\nb =\n    Dict.empty\n")
                            )
                        )
            )
        , Test.test "another app's id, made through two modules"
            (\_ ->
                check otherAppsId "module B exposing (b)\n\nimport Middle\n\n\nb =\n    Middle.c\n"
                    |> Expect.equal (Just ( [ ( "OnlyOwnUiIds", 7 ) ], TypeCheck.RulesDone Nothing ))
            )
        ]


otherAppsId : List ( String, String )
otherAppsId =
    [ ( "Code.Types", "module Code.Types exposing (UiId(..))\n\n\ntype UiId\n    = Button\n" )
    , ( "UiId", "module UiId exposing (UiId(..))\n\nimport Code.Types\n\n\ntype UiId\n    = Code Code.Types.UiId\n" )
    , ( "Code", "module Code exposing (a)\n\nimport Code.Types\nimport UiId\n\n\na =\n    UiId.Code Code.Types.Button\n" )
    , ( "Middle", "module Middle exposing (c)\n\nimport Code\n\n\nc =\n    Code.a\n" )
    ]


{-| Build and run waits for every module to be checked with the code rules, and is refused if one
has an error, in a module that didn't change too.
-}
beforeBuild : Test
beforeBuild =
    let
        init : Code.Model
        init =
            Code.init

        head : Code.Types.Head
        head =
            init.head

        build : List ( String, String ) -> Maybe ( Maybe Code.Types.BuildStatus, List String )
        build texts =
            TypeCheckWorker.checkedBuild
                { init
                    | head = { head | files = SeqDict.fromList texts }
                    , asked = [ "tree-1" ]
                    , build = Just (Code.Types.BuildRunning "Checking the code rules")
                }
                |> Maybe.map
                    (\( model, effects ) ->
                        ( model.build
                        , List.concatMap
                            (\effect ->
                                case effect of
                                    Effect.Build { modules } ->
                                        List.map Tuple.first modules

                                    _ ->
                                        [ "another effect" ]
                            )
                            effects
                        )
                    )

        failure : List ( String, String ) -> Maybe (List String)
        failure modules =
            build modules
                |> Maybe.andThen
                    (\( status, effects ) ->
                        case status of
                            Just (Code.Types.BuildFailed _ why) ->
                                Just (List.filter (String.startsWith "-- ") (String.lines why) ++ effects)

                            _ ->
                                Nothing
                    )
    in
    Test.describe "before a build"
        [ Test.test "modules without problems are built"
            (\_ ->
                build [ ( "A", "module A exposing (a)\n\n\na =\n    1\n" ), ( "B", "module B exposing (b)\n\nimport A\n\n\nb =\n    A.a\n" ) ]
                    |> Expect.equal (Just ( Just (Code.Types.BuildRunning "Starting"), [ "BuildInfo.elm", "A.elm", "B.elm" ] ))
            )
        , Test.test "errors in any module stop the build"
            (\_ ->
                failure otherAppsId |> Expect.equal (Just [ "-- OnlyOwnUiIds -- Middle, line 7" ])
            )
        , Test.test "so does a type error, reported only where it is"
            (\_ ->
                failure [ ( "A", "module A exposing (a)\n\n\na : Int\na =\n    \"\"\n" ), ( "B", "module B exposing (b)\n\nimport A\n\n\nb =\n    A.a\n" ) ]
                    |> Expect.equal (Just [ "-- TYPE MISMATCH -- A, line 6" ])
            )
        ]


{-| All uses of a type alias share its type while a module is checked (Compiler.Type.Solve.run).
-}
sharedAliases : Test
sharedAliases =
    let
        check : List String -> Compiler.Checker.Result
        check lines =
            Compiler.Checker.check Compiler.Parse.Module.Application
                (Compiler.Checker.packageName "author" "project")
                TypeCheck.Packages.interfaces
                (String.join "\n" ([ "module A exposing (..)", "", "type alias Place =", "    { line : Int }", "", "type alias Model =", "    { places : List Place }", "" ] ++ lines ++ [ "" ]))
    in
    Test.describe "type aliases, shared by all their uses"
        [ Test.test "every error about one is found, not just the first"
            (\() ->
                (check
                    [ "a : Model -> Model"
                    , "a model ="
                    , "    { model | places = 1 }"
                    , ""
                    , "b : Model"
                    , "b ="
                    , "    \"\""
                    , ""
                    , "c : Model -> Int"
                    , "c model ="
                    , "    model"
                    ]
                ).problems
                    |> List.map .title
                    |> Expect.equal [ "TYPE MISMATCH", "TYPE MISMATCH", "TYPE MISMATCH" ]
            )
        , Test.test "one keeps the names of the aliases in it, where a record written out is put"
            (\() ->
                (check
                    [ "a : Model -> Model"
                    , "a model ="
                    , "    { model | places = [ { line = 1 } ] }"
                    , ""
                    , "b model ="
                    , "    List.head (a model).places"
                    ]
                ).annotations
                    |> Dict.get "b"
                    |> Maybe.map
                        (\(Compiler.IR.Canonical.Forall _ tipe) ->
                            case tipe of
                                Compiler.IR.Canonical.TLambda _ _ (Compiler.IR.Canonical.TType _ name [ Compiler.IR.Canonical.TAlias _ alias _ _ ]) ->
                                    ( name, alias )

                                _ ->
                                    ( "", "" )
                        )
                    |> Expect.equal (Just ( "Maybe", "Place" ))
            )
        ]
