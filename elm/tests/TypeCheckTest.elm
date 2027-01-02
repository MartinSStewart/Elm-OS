module TypeCheckTest exposing (beforeBuild, changes, codeRules, saving, sharedAliases, suite)

import Bytes exposing (Bytes)
import Code
import Code.Module
import Code.Types
import Compiler.Checker
import Compiler.Core.Annotation
import Compiler.IR.Canonical
import Compiler.Parse.Module
import Dict
import Effect
import Expect
import LargeData
import SeqDict
import Set
import Test exposing (Test)
import TypeCheck
import TypeCheck.Changes
import TypeCheck.Packages
import TypeCheck.Run
import TypeCheck.Saved
import TypeCheckWorker
import Wire
import WireCodecs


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
            TypeCheckWorker.checked moduleText (TypeCheckWorker.shown 1 text) TypeCheck.emptyCache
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
                check
                    "module B exposing (b, c)\n\nimport A\n\n\nb : Int\nb =\n    A.a +\n\n\nc : String\nc =\n    A.a\n"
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
            TypeCheckWorker.shown 1 "module B exposing (b)\n\nimport A\n\n\nb : Int\nb =\n    A.a + 1\n"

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
                    Just found ->
                        TypeCheck.restore
                            { moduleText = sameA, saved = Just found, shipped = Nothing }
                            TypeCheck.emptyCache
                            |> TypeCheck.latest "B"
                            |> Expect.equal
                                (TypeCheck.latest "B" checked |> Maybe.map (\check -> { check | fields = Nothing }))

                    Nothing ->
                        Expect.fail "nothing saved"
            )
        , Test.test "with A changed since, A is checked again"
            (\_ ->
                case saved of
                    Just found ->
                        let
                            changedA name =
                                if name == "A" then
                                    Just (textA ++ "\n\nc : Int\nc =\n    2\n")

                                else
                                    Nothing

                            restored =
                                TypeCheck.restore
                                    { moduleText = changedA, saved = Just found, shipped = Nothing }
                                    TypeCheck.emptyCache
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
                    Just found ->
                        TypeCheck.restore
                            { moduleText = sameA, saved = Just found, shipped = Nothing }
                            TypeCheck.emptyCache
                            |> TypeCheck.forgetResults
                            |> frames sameA
                            |> Tuple.second
                            -- B alone, then the code rules.
                            |> Expect.equal 2

                    Nothing ->
                        Expect.fail "nothing saved"
            )
        , Test.test
            "with a change to A that doesn't change what it gives others, C (between A and B) isn't checked again"
            (\_ -> sendsAfter "module A exposing (a)\n\n\na : Int\na =\n    2\n" |> Expect.equal (Just 3))
        , Test.test "with one that does, it is"
            (\_ ->
                sendsAfter "module A exposing (a, c)\n\n\na : Int\na =\n    1\n\n\nc : Int\nc =\n    2\n"
                    |> Expect.equal (Just 4)
            )
        , Test.test "nothing saved: A is as the build came with it, checked"
            (\_ ->
                let
                    checkedA : TypeCheck.Run.Checked
                    checkedA =
                        TypeCheck.Run.check { text = textA, imports = [], fields = False }

                    shipped : Bytes
                    shipped =
                        WireCodecs.encodeCheckedModules
                            { version = TypeCheck.Saved.version
                            , stamps = 1
                            , modules =
                                Dict.singleton "A"
                                    { hash = checkedA.hash
                                    , length = String.length textA
                                    , imports = []
                                    , stamp = 1
                                    , interface = checkedA.interface
                                    , aliases = checkedA.aliases
                                    , collected = checkedA.collected
                                    , problems = []
                                    }
                            }
                            |> Wire.toBytes
                in
                TypeCheck.restore
                    { moduleText = sameA, saved = Nothing, shipped = Just (LargeData.set shipped) }
                    TypeCheck.emptyCache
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
            TypeCheckWorker.shown 1 "module B exposing (b)\n\nimport C\n\n\nb : Int\nb =\n    C.c\n"
    in
    TypeCheckWorker.checked (moduleText "module A exposing (a)\n\n\na : Int\na =\n    1\n") shownB TypeCheck.emptyCache
        |> Tuple.first
        |> TypeCheck.toSave
        |> Maybe.map
            (\( saved, _ ) ->
                TypeCheck.restore
                    { moduleText = moduleText newA, saved = Just saved, shipped = Nothing }
                    TypeCheck.emptyCache
                    |> TypeCheck.forgetResults
                    |> TypeCheckWorker.checked (moduleText newA) shownB
                    |> Tuple.second
            )


{-| Checking only the declarations that changed (TypeCheck.Changes) finds what checking the whole module
does.
-}
changes : Test
changes =
    let
        before : String
        before =
            """module B exposing (..)

import Dict
import UiId


type alias Model =
    { count : Int, name : String }


{-| B.
-}
b : Model -> Int
b model =
    model.count + c


c : Int
c =
    d


d =
    2


off : UiId.UiId
off =
    UiId.PowerOffButton


rename :
    String
    -> Model
    -> Model
rename name model =
    { model | name = name }


e : Int
e =
    if c == 1 then
        1

    else
        g


g : Int
g =
    1
"""

        modules : String -> Maybe String
        modules name =
            if name == "UiId" then
                Just "module UiId exposing (UiId(..))\n\n\ntype UiId\n    = PowerOffButton\n    | OtherButton\n"

            else
                Nothing

        toCheck : String -> String -> Maybe (List String)
        toCheck from to =
            TypeCheck.Changes.toCheck
                (TypeCheck.Changes.fromText before)
                (TypeCheck.Changes.fromText (String.replace from to before))
                |> Maybe.map (\found -> Set.toList found.names)

        checkedAfter : Int -> String -> TypeCheck.TypeCheckCache -> TypeCheck.TypeCheckCache
        checkedAfter revision text cache =
            TypeCheckWorker.checked modules (TypeCheckWorker.shown revision text) cache |> Tuple.first

        found_ : Int -> TypeCheck.TypeCheckCache -> Maybe TypeCheck.Check
        found_ revision cache =
            TypeCheck.latest "B" cache
                |> Maybe.map
                    (\found ->
                        { found
                            | revision = found.revision - revision
                            , fields =
                                -- With some problems a check of the whole module finds none.
                                if List.isEmpty found.problems then
                                    Maybe.map (List.sortBy siteKey) found.fields

                                else
                                    Nothing
                        }
                    )

        siteKey : Compiler.Checker.FieldSite -> ( Int, Int )
        siteKey site =
            let
                (Compiler.Core.Annotation.Region (Compiler.Core.Annotation.Position row column) _) =
                    site.region
            in
            ( row, column )

        edits : List ( String, String )
        edits =
            [ ( "model.count + c", "model.count + c + 1" )
            , ( "model.count + c", "model.count ++ c" )
            , ( "model.count + c", "let\n        x =\n            model.count\n    in\n    x + c" )
            , ( "c : Int", "c : Float" )
            , ( "    2\n", "    \"2\"\n" )
            , ( "c : Int\nc =\n    d\n", "" )
            , ( "c : Int\nc =\n    d\n", "c : Int\nc =\n    d\n\n\nname : Int\nname =\n    3\n" )
            , ( "    UiId.PowerOffButton", "    UiId.OtherButton" )
            , ( "| B.", "| It's B.\n\nb is a function.\n" )
            , ( "import Dict\n", "import Array\nimport Dict\n" )
            , ( "import Dict\n", "import Dict as D\n" )
            , ( "count : Int", "count : Float" )
            , ( "g =\n    1", "g =\n    c + e" )
            , ( "g =\n    1", "g =\n    (" )
            , ( "g =\n    1", "g =\n    nothing" )
            , ( "g =\n    1", "g =\n    Dict.size Dict.empty\n\n\nh dict =\n    Dict.toList dict" )
            , ( "off =\n", "off =\n\n    -- Off.\n" )
            ]

        after : ( String, String ) -> Test
        after ( from, to ) =
            Test.test (String.replace "\n" " " (from ++ " -> " ++ to))
                (\_ ->
                    let
                        text : String
                        text =
                            String.replace from to before
                    in
                    checkedAfter 1 before TypeCheck.emptyCache
                        |> checkedAfter 2 text
                        |> found_ 2
                        |> Expect.equal (checkedAfter 1 text TypeCheck.emptyCache |> found_ 1)
                )
    in
    Test.describe "changes"
        [ Test.describe "what is checked"
            -- `d` has no annotation, so it always is.
            [ Test.test "a value's code" (\_ -> toCheck "+ c" "- c" |> Expect.equal (Just [ "b", "d" ]))
            , Test.test
                "a constant, with those it uses"
                (\_ -> toCheck "=\n    1" "=\n    2" |> Expect.equal (Just [ "d", "g" ]))
            , Test.test
                "what is new, with those that name it"
                (\_ ->
                    toCheck "d =\n    2" "d =\n    2\n\n\nname : Int\nname =\n    3"
                        |> Expect.equal (Just [ "d", "name", "rename" ])
                )
            , Test.test
                "an annotation"
                (\_ -> toCheck "off : UiId.UiId" "off : Int" |> Expect.equal (Just [ "d", "off" ]))
            , Test.test "a type" (\_ -> toCheck "count : Int" "count : Float" |> Expect.equal Nothing)
            , Test.test
                "an import that others may use"
                (\_ -> toCheck "import Dict" "import Set" |> Expect.equal Nothing)
            ]
        , Test.describe "what is found" (List.map after edits)
        , Test.test "one after the other"
            (\_ ->
                let
                    ( last, cache ) =
                        List.foldl
                            (\( from, to ) ( revision, soFar ) ->
                                ( revision + 1, checkedAfter (revision + 1) (String.replace from to before) soFar )
                            )
                            ( 1, checkedAfter 1 before TypeCheck.emptyCache )
                            (edits ++ List.reverse edits)

                    ( from1, to1 ) =
                        ( "model.count + c", "model.count + c + 1" )
                in
                found_ last cache
                    |> Expect.equal (checkedAfter 1 (String.replace from1 to1 before) TypeCheck.emptyCache |> found_ 1)
            )
        ]


{-| The code rules' errors (Rules.Config) in the module shown, and its text with them fixed.
-}
codeRules : Test
codeRules =
    let
        check : List ( String, String ) -> String -> Maybe ( List ( String, Int ), TypeCheck.Saved.RulesCheck )
        check modules text =
            TypeCheckWorker.checked
                (\name -> Dict.get name (Dict.fromList modules))
                (TypeCheckWorker.shown 1 text)
                TypeCheck.emptyCache
                |> Tuple.first
                |> TypeCheck.latest "B"
                |> Maybe.map
                    (\found ->
                        ( List.map (\problem -> ( problem.title, problem.startLine )) found.problems, found.rules )
                    )
    in
    Test.describe "code rules"
        [ Test.test "an import with an alias, and the fix"
            (\_ ->
                check [] "module B exposing (b)\n\nimport Dict as D\n\n\nb : D.Dict () ()\nb =\n    D.empty\n"
                    |> Expect.equal
                        (Just
                            ( [ ( "QualifiedImports", 3 ) ]
                            , TypeCheck.Saved.RulesDone
                                (Just
                                    "module B exposing (b)\n\nimport Dict exposing (Dict)\n\n\nb : Dict () ()\nb =\n    Dict.empty\n"
                                )
                            )
                        )
            )
        , Test.test "another app's id, made through two modules"
            (\_ ->
                check
                    otherAppsId
                    "module B exposing (b)\n\nimport Middle\nimport UiId exposing (UiId)\n\n\nb : UiId\nb =\n    Middle.c\n"
                    |> Expect.equal (Just ( [ ( "OnlyOwnUiIds", 9 ) ], TypeCheck.Saved.RulesDone Nothing ))
            )
        ]


otherAppsId : List ( String, String )
otherAppsId =
    [ ( "Code.Types", "module Code.Types exposing (UiId(..))\n\n\ntype UiId\n    = Button\n" )
    , ( "UiId", "module UiId exposing (UiId(..))\n\nimport Code.Types\n\n\ntype UiId\n    = Code Code.Types.UiId\n" )
    , ( "Code"
      , "module Code exposing (a)\n\nimport Code.Types\nimport UiId\n\n\na =\n    UiId.Code Code.Types.Button\n"
      )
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
                    | head = { head | files = Code.Module.fromTexts SeqDict.empty (SeqDict.fromList texts) }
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
                build
                    [ ( "A", "module A exposing (a)\n\n\na =\n    1\n" )
                    , ( "B", "module B exposing (b)\n\nimport A\n\n\nb =\n    A.a\n" )
                    ]
                    |> Expect.equal
                        (Just ( Just (Code.Types.BuildRunning "Starting"), [ "BuildInfo.elm", "A.elm", "B.elm" ] ))
            )
        , Test.test "errors in any module stop the build"
            (\_ ->
                failure otherAppsId |> Expect.equal (Just [ "-- OnlyOwnUiIds -- Middle, line 7" ])
            )
        , Test.test "so does a type error, reported only where it is"
            (\_ ->
                failure
                    [ ( "A", "module A exposing (a)\n\n\na : Int\na =\n    \"\"\n" )
                    , ( "B", "module B exposing (b)\n\nimport A\n\n\nb =\n    A.a\n" )
                    ]
                    |> Expect.equal (Just [ "-- TYPE MISMATCH -- A, line 6" ])
            )
        , Test.test "the Model viewer's module may be from before a variant was added: the build writes it again"
            (\_ ->
                build
                    [ ( "A", "module A exposing (A(..), b)\n\n\ntype A\n    = One\n    | Added\n\n\nb =\n    Added\n" )
                    , ( "ModelTree"
                      , "module ModelTree exposing (noChild, record)\n\n\nnoChild _ =\n    0\n\n\nrecord _ child =\n    child\n"
                      )
                    , ( "Generated.ModelTree"
                      , "module Generated.ModelTree exposing (model)\n\nimport A\n\n\nmodel put value =\n    case value of\n        A.One ->\n            put 1\n"
                      )
                    ]
                    |> Expect.equal
                        (Just
                            ( Just (Code.Types.BuildRunning "Starting")
                            , [ "BuildInfo.elm", "A.elm", "Generated/ModelTree.elm", "ModelTree.elm" ]
                            )
                        )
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
                (String.join
                    "\n"
                    ([ "module A exposing (..)"
                     , ""
                     , "type alias Place ="
                     , "    { line : Int }"
                     , ""
                     , "type alias Model ="
                     , "    { places : List Place }"
                     , ""
                     ]
                        ++ lines
                        ++ [ "" ]
                    )
                )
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
