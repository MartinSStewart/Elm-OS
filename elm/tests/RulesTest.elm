module RulesTest exposing (fixes, halts, onlyOwnUiIds, qualifiedImports)

import Compiler.Elm.ModuleName
import Compiler.IR.Canonical
import Expect
import Rules.Ast
import Rules.Check
import Rules.Halts
import Rules.OnlyOwnUiIds
import Rules.Project
import Rules.QualifiedImports
import Rules.Rule
import Test exposing (Test)
import TypeCheck.Packages


{-| The code rules (elm/src/Rules), on small projects. The first two suites have the same cases
as the tests of elm-review's versions of the rules (elm/review/tests).
-}
onlyOwnUiIds : Test
onlyOwnUiIds =
    let
        check : List String -> List String -> Expect.Expectation
        check expected modules =
            project
                (Rules.Rule.CheckedRule
                    (Rules.OnlyOwnUiIds.rule
                        [ { moduleName = "Pictures", variants = [ "SaveButton" ] }
                        , { moduleName = "Debug2", variants = [ "MuteButton" ] }
                        ]
                    )
                )
                ([ typesOf "Code", typesOf "Paint", typesOf "Debug2", uiId ] ++ modules)
                |> Result.map (\checked -> Rules.Project.reports checked |> List.map summary)
                |> Expect.equal (Ok expected)
    in
    Test.describe "OnlyOwnUiIds"
        [ Test.test "an app can make its own ids"
            (\() ->
                [ moduleText "Paint exposing (a, b)" [ "Paint.Types", "UiId" ] "a =\n    UiId.Paint Paint.Types.Button\n\n\nb =\n    List.map UiId.Paint [ Paint.Types.Button ]"
                , moduleText "Paint.Canvas exposing (a)" [ "Paint.Types", "UiId" ] "a =\n    UiId.Paint Paint.Types.Button"
                ]
                    |> check []
            )
        , Test.test "an app can use an id it is given, match on any, and name an App"
            (\() ->
                [ moduleText "Paint exposing (a, b, c)" [ "UiId" ] "a id =\n    { id = id }\n\n\nb focus =\n    case focus of\n        Just (UiId.Code _) ->\n            True\n\n        Just UiId.PowerOffButton ->\n            True\n\n        _ ->\n            False\n\n\nc =\n    UiId.CodeApp" ]
                    |> check []
            )
        , Test.test "an app can't make another app's ids"
            (\() ->
                [ moduleText "Paint exposing (a)" [ "Code.Types", "UiId" ] "a =\n    UiId.Code Code.Types.Button" ]
                    |> check [ "Paint:8:5 " ++ otherApps "Code" ]
            )
        , Test.test "nor with the variant as a function, an alias or an exposed name"
            (\() ->
                [ moduleText "Paint exposing (a)" [ "UiId as Ids" ] "a =\n    Ids.Code"
                , moduleText "Paint.Canvas exposing (a)" [ "UiId exposing (UiId(..))" ] "a =\n    List.map Code"
                ]
                    |> check [ "Paint:7:5 " ++ otherApps "Code", "Paint.Canvas:7:14 " ++ otherApps "Code" ]
            )
        , Test.test "only the modules given can make the system's ids"
            (\() ->
                [ moduleText "Paint exposing (a, b)" [ "UiId" ] "a =\n    UiId.PowerOffButton\n\n\nb =\n    UiId.SaveButton"
                , moduleText "Pictures exposing (a)" [ "UiId" ] "a =\n    UiId.SaveButton"
                ]
                    |> check [ "Paint:7:5 " ++ systems "PowerOffButton", "Paint:11:5 " ++ systems "SaveButton" ]
            )
        , Test.test "a module that isn't an app has no ids of its own"
            (\() ->
                [ moduleText "Helper exposing (a)" [ "Code.Types", "UiId" ] "a =\n    UiId.Code Code.Types.Button" ]
                    |> check [ "Helper:8:5 " ++ otherApps "Code" ]
            )
        , Test.test "a generated decoder of UiId can't be used"
            (\() ->
                [ moduleText "Paint exposing (a)" [ "UiId" ] "a =\n    UiId.w3_decode_UiId" ]
                    |> check [ "Paint:7:5 " ++ systems "w3_decode_UiId" ]
            )
        , Test.test "an app can't make another app's ids through that app's functions"
            (\() ->
                [ moduleText "Code exposing (fixed, given, uiId, view)" [ "Code.Types", "UiId" ] "uiId =\n    UiId.Code\n\n\nview model =\n    { child = button model }\n\n\nbutton model =\n    { id = uiId Code.Types.Button, text = model }\n\n\ngiven id =\n    { id = id }\n\n\nfixed =\n    1"
                , moduleText "Paint exposing (a, b, c, d)" [ "Code", "Code.Types" ] "a =\n    Code.uiId Code.Types.Button\n\n\nb =\n    Code.view \"Paint\"\n\n\nc id =\n    Code.given id\n\n\nd =\n    Code.fixed"
                ]
                    |> check [ "Paint:8:5 " ++ indirect "Code.uiId" "Code", "Paint:12:5 " ++ indirect "Code.view" "Code" ]
            )
        , Test.test "nor through a system id that only another app makes"
            (\() ->
                [ moduleText "Debug2 exposing (mute)" [ "UiId" ] "mute =\n    UiId.MuteButton"
                , moduleText "Paint exposing (a)" [ "Debug2" ] "a =\n    Debug2.mute"
                ]
                    |> check [ "Paint:7:5 " ++ indirect "Debug2.mute" "Debug2" ]
            )
        , Test.test "an app can use the system's functions that make the system's ids"
            (\() ->
                [ moduleText "Pictures exposing (saveable)" [ "UiId" ] "saveable picture =\n    { id = UiId.SaveButton, child = picture }"
                , moduleText "Paint exposing (a)" [ "Pictures" ] "a =\n    Pictures.saveable \"picture\""
                ]
                    |> check []
            )
        ]


typesOf : String -> String
typesOf app =
    moduleText (app ++ ".Types exposing (UiId(..))") [] "type UiId\n    = Button"


uiId : String
uiId =
    moduleText "UiId exposing (App(..), UiId(..), w3_decode_UiId)"
        [ "Code.Types", "Debug2.Types", "Paint.Types" ]
        "type UiId\n    = Code Code.Types.UiId\n    | Paint Paint.Types.UiId\n    | Debug2 Debug2.Types.UiId\n    | SaveButton\n    | MuteButton\n    | PowerOffButton\n\n\ntype App\n    = CodeApp\n    | PaintApp\n\n\nw3_decode_UiId : Int -> UiId\nw3_decode_UiId _ =\n    SaveButton"


otherApps : String -> String
otherApps app =
    "`UiId." ++ app ++ "` makes an id of the " ++ app ++ " app, which only its own modules can do"


systems : String -> String
systems name =
    "`UiId." ++ name ++ "` isn't one of this module's own ids"


indirect : String -> String -> String
indirect function apps =
    "`" ++ function ++ "` makes ids of another app (" ++ apps ++ "), which only its own modules can do"


qualifiedImports : Test
qualifiedImports =
    let
        rule : Rules.Rule.AnyRule (List Rules.QualifiedImports.FromImport) Rules.QualifiedImports.FromDeclaration
        rule =
            Rules.Rule.CheckedRule Rules.QualifiedImports.rule

        allowed : List String -> String -> Expect.Expectation
        allowed others text =
            fixAll rule (others ++ [ text ]) |> Expect.equal (Ok { reports = [], text = text })

        -- Reports the import in the module's first import line, and the fix gives `to`.
        rewrites : List String -> { wanted : String, from : String, to : String } -> Expect.Expectation
        rewrites others { wanted, from, to } =
            fixAll rule (others ++ [ from ])
                |> Expect.equal (Ok { reports = [ "A:3:8 Write `" ++ wanted ++ "`, and what it gives qualified" ], text = to })
    in
    Test.describe "QualifiedImports"
        [ Test.test "allows plain imports"
            (\() ->
                moduleText "A exposing (a)" [ "Dict exposing (Dict)", "Json.Encode" ] "a : Dict Int Json.Encode.Value\na =\n    Dict.empty"
                    |> allowed []
            )
        , Test.test "writes a type named like its module unqualified"
            (\() ->
                { wanted = "import Dict exposing (Dict)"
                , from = moduleText "A exposing (a)" [ "Dict" ] "a : Dict.Dict Int (Maybe Int)\na =\n    Dict.empty"
                , to = moduleText "A exposing (a)" [ "Dict exposing (Dict)" ] "a : Dict Int (Maybe Int)\na =\n    Dict.empty"
                }
                    |> rewrites []
            )
        , Test.test "writes the constructor of a type named like its module unqualified"
            (\() ->
                { wanted = "import Q exposing (Q(..))"
                , from = moduleText "A exposing (a)" [ "Q" ] "a : Q.Q -> Int\na (Q.Q n) =\n    n"
                , to = moduleText "A exposing (a)" [ "Q exposing (Q(..))" ] "a : Q -> Int\na (Q n) =\n    n"
                }
                    |> rewrites [ moduleText "Q exposing (Q(..))" [] "type Q\n    = Q Int" ]
            )
        , Test.test "keeps a constructor of another type qualified"
            (\() ->
                moduleText "A exposing (a)" [ "E" ] "a : E.Piece -> Int\na p =\n    case p of\n        E.E n ->\n            n\n\n        E.T ->\n            0"
                    |> allowed [ moduleText "E exposing (Piece(..))" [] "type Piece\n    = E Int\n    | T" ]
            )
        , Test.test "doesn't expose a type named like its module that isn't used"
            (\() ->
                { wanted = "import Dict"
                , from = moduleText "A exposing (a)" [ "Dict exposing (Dict)" ] "a =\n    Dict.empty"
                , to = moduleText "A exposing (a)" [ "Dict" ] "a =\n    Dict.empty"
                }
                    |> rewrites []
            )
        , Test.test "rewrites an alias"
            (\() ->
                { wanted = "import Json.Encode"
                , from = moduleText "A exposing (a)" [ "Json.Encode as E" ] "a : E.Value\na =\n    E.list E.int [ 1 ]"
                , to = moduleText "A exposing (a)" [ "Json.Encode" ] "a : Json.Encode.Value\na =\n    Json.Encode.list Json.Encode.int [ 1 ]"
                }
                    |> rewrites []
            )
        , Test.test "qualifies exposed types and constructors, in patterns and lets too"
            (\() ->
                { wanted = "import B"
                , from = moduleText "A exposing (a)" [ "B exposing (R, T(..))", "Dict exposing (Dict)" ] "a : Dict Int T -> R\na d =\n    case Dict.get 1 d of\n        Just (X y) ->\n            let\n                f : T -> T\n                f t =\n                    case t of\n                        X z ->\n                            X z\n\n                        Y ->\n                            Y\n            in\n            R (f (X y))\n\n        _ ->\n            R Y"
                , to = moduleText "A exposing (a)" [ "B", "Dict exposing (Dict)" ] "a : Dict Int B.T -> B.R\na d =\n    case Dict.get 1 d of\n        Just (B.X y) ->\n            let\n                f : B.T -> B.T\n                f t =\n                    case t of\n                        B.X z ->\n                            B.X z\n\n                        B.Y ->\n                            B.Y\n            in\n            B.R (f (B.X y))\n\n        _ ->\n            B.R B.Y"
                }
                    |> rewrites [ moduleText "B exposing (R, T(..))" [] "type T\n    = X Int\n    | Y\n\n\ntype alias R =\n    { t : T }" ]
            )
        , Test.test "keeps default imports, and the module's own names, unqualified"
            (\() ->
                { wanted = "import Maybe"
                , from = moduleText "A exposing (a)" [ "Maybe exposing (Maybe(..))" ] "type A\n    = A (Maybe Int)\n\n\na : A\na =\n    A (Just 1)"
                , to = moduleText "A exposing (a)" [ "Maybe" ] "type A\n    = A (Maybe Int)\n\n\na : A\na =\n    A (Just 1)"
                }
                    |> rewrites []
            )
        , Test.test "reports an exposed operator without a fix"
            (\() ->
                let
                    text : String
                    text =
                        moduleText "A exposing (a)" [ "Url.Parser exposing ((</>))" ] "a =\n    Url.Parser.int </> Url.Parser.int"
                in
                { wanted = "import Url.Parser", from = text, to = text } |> rewrites []
            )
        ]


halts : Test
halts =
    let
        -- The functions reported.
        check : List String -> String -> Expect.Expectation
        check expected body =
            project (Rules.Rule.CheckedRule (Rules.Halts.rule (\_ -> True))) [ moduleText "A exposing (..)" [] body ]
                |> Result.map
                    (\checked ->
                        Rules.Project.reports checked
                            |> List.map (\report -> String.split "` may call" report.error.message |> List.head |> Maybe.withDefault "" |> String.dropLeft 1)
                    )
                |> Expect.equal (Ok expected)
    in
    Test.describe "Halts"
        [ Test.test "a part of a value is closer to an end"
            (\() ->
                """sum : List Int -> Int
sum list =
    case list of
        first :: rest ->
            first + sum rest

        [] ->
            0


type Tree
    = Tree Int (List Tree)


total : Tree -> Int
total (Tree value children) =
    value + List.sum (List.map total children)"""
                    |> check []
            )
        , Test.test "the same list isn't"
            (\() ->
                """wrongList : (a -> Bool) -> List a -> List a
wrongList test list =
    case list of
        first :: _ ->
            if test first then
                wrongList test list

            else
                list

        [] ->
            []"""
                    |> check [ "wrongList" ]
            )
        , Test.test "a shorter list needs a count that is sure to be 1 or more"
            (\() ->
                """chunksBad : Int -> List a -> List (List a)
chunksBad n list =
    if List.isEmpty list then
        []

    else
        List.take n list :: chunksBad n (List.drop n list)


chunksOk : Int -> List a -> List (List a)
chunksOk n list =
    if List.isEmpty list then
        []

    else
        List.take n list :: chunksOk n (List.drop (max 1 n) list)"""
                    |> check [ "chunksBad" ]
            )
        , Test.test "a number has to have an end it can't step over"
            (\() ->
                """downBad : Int -> Int -> Int
downBad n sum =
    if n == 0 then
        sum

    else
        downBad (n - 1) (sum + n)


downOk : Int -> Int -> Int
downOk n sum =
    if n <= 0 then
        sum

    else
        downOk (n - 1) (sum + n)


wordEndBad : (Int -> Bool) -> Int -> Int
wordEndBad isWordAt i =
    if isWordAt i then
        wordEndBad isWordAt (i + 1)

    else
        i


wordEndOk : (Int -> Bool) -> String -> Int -> Int
wordEndOk isWordAt text i =
    if i < String.length text && isWordAt i then
        wordEndOk isWordAt text (i + 1)

    else
        i"""
                    |> check [ "downBad", "wordEndBad" ]
            )
        , Test.test "a search in halves"
            (\() ->
                """searchBad : (Int -> Bool) -> Int -> Int -> Int
searchBad test low high =
    if high - low <= 1 then
        low

    else if test ((low + high) // 2) then
        searchBad test ((low + high) // 2) high

    else
        searchBad test low ((low + high) // 2)


searchOk : (Int -> Bool) -> Int -> Int -> Int
searchOk test low high =
    let
        middle =
            low + (high - low) // 2
    in
    if high - low <= 1 then
        low

    else if test middle then
        searchOk test middle high

    else
        searchOk test low middle"""
                    |> check [ "searchBad" ]
            )
        , Test.test "steps left stop what has no other end"
            (\() ->
                """graphBad : (Int -> List Int) -> List Int -> List Int -> List Int
graphBad next todo done =
    case todo of
        first :: rest ->
            graphBad next (next first ++ rest) (first :: done)

        [] ->
            done


graphOk : Int -> (Int -> List Int) -> List Int -> List Int -> List Int
graphOk stepsLeft next todo done =
    case todo of
        first :: rest ->
            if stepsLeft <= 0 then
                done

            else
                graphOk (stepsLeft - 1) next (next first ++ rest) (first :: done)

        [] ->
            done"""
                    |> check [ "graphBad" ]
            )
        , Test.test "functions that call each other"
            (\() ->
                """isEven : Int -> Bool
isEven n =
    n <= 0 || isOdd (n - 1)


isOdd : Int -> Bool
isOdd n =
    n > 0 && isEven (n - 1)


ping : Int -> Int
ping n =
    pong n


pong : Int -> Int
pong n =
    ping n"""
                    |> check [ "pong`, `ping" ]
            )
        , Test.test "a function in a let, and one given to another function"
            (\() ->
                """count : List a -> Int
count list =
    let
        go : List a -> Int -> Int
        go left done =
            go left (done + 1)
    in
    go list 0


again : List Int -> List Int
again list =
    List.concatMap (\\_ -> again list) list"""
                    |> check [ "go", "again" ]
            )
        , Test.test "SkipHaltCheck at the start of the comment turns it off"
            (\() ->
                """one : Int
one =
    1


{-| SkipHaltCheck: this is a test.
-}
skipped : Int -> Int
skipped n =
    skipped n


{-| Doesn't start with SkipHaltCheck.
-}
notSkipped : Int -> Int
notSkipped n =
    notSkipped n


inside : Int -> Int
inside n =
    let
        next : Int
        next =
            n + 1

        -- SkipHaltCheck: this is a test.
        go : Int -> Int
        go i =
            go i
    in
    go next"""
                    |> check [ "notSkipped" ]
            )
        ]


{-| Fixes of single declarations, and rules that need no types.
-}
fixes : Test
fixes =
    let
        -- `f <| x` is `f (x)`: only the last one of a chain is fixed at a time.
        noPizza : Rules.Rule.AnyRule () (List Rules.Ast.Region)
        noPizza =
            Rules.Rule.ParsedRule
                { name = "NoPizza"
                , collectImports = \_ -> ()
                , collectDeclaration = \_ declaration -> List.concatMap pizzas (Rules.Ast.expressions declaration)
                , check =
                    List.concatMap
                        (\( name, { declarations } ) ->
                            List.concatMap
                                (\( declaration, regions ) ->
                                    List.map
                                        (\region ->
                                            { moduleName = name
                                            , declaration = Just declaration
                                            , error = { region = region, message = "No <|", details = [] }
                                            , fix = Just (Rules.Rule.FixDeclaration declaration (Rules.Ast.replace withoutPizza))
                                            }
                                        )
                                        regions
                                )
                                declarations
                        )
                }
    in
    Test.describe "Rules.Project"
        [ Test.test "fixes a declaration, and leaves the others and their comments as they are"
            (\() ->
                fixAll noPizza
                    [ moduleText "A exposing (a, b)" [ "Dict" ] "{-| Doc. -}\na =\n    -- Why.\n    Dict.size <| Dict.singleton 1 2\n\n\nb =\n    [ 1 -- one\n    , 2\n    ]" ]
                    |> Expect.equal
                        (Ok
                            { reports = [ "A:9:15 No <|" ]
                            , text = moduleText "A exposing (a, b)" [ "Dict" ] "{-| Doc. -}\na =\n    -- Why.\n    Dict.size (Dict.singleton 1 2)\n\n\nb =\n    [ 1 -- one\n    , 2\n    ]"
                            }
                        )
            )
        , Test.test "each node has its type, with its type variables named as in the declaration's annotation"
            (\() ->
                let
                    variable : Compiler.IR.Canonical.Type String
                    variable =
                        Compiler.IR.Canonical.TVar "item"
                in
                Rules.Check.check TypeCheck.Packages.interfaces (moduleText "A exposing (a)" [] "a : item -> List item\na x =\n    [ x ]")
                    |> Result.map
                        (\( tree, _ ) ->
                            List.concatMap Rules.Ast.infos tree.declarations
                                |> List.map (\info -> info.tipe ())
                                |> List.filter (\tipe -> tipe == variable || tipe == Compiler.IR.Canonical.TType Compiler.Elm.ModuleName.list "List" [ variable ])
                                |> List.length
                        )
                    -- In the annotation `item`, `item` and `List item`, then `x`, `x` and `[ x ]`.
                    |> Expect.equal (Ok 6)
            )
        , Test.test "a rule that needs no types works in a module with a type error, but fixes nothing there"
            (\() ->
                let
                    ( _, checked ) =
                        addAll noPizza [ moduleText "A exposing (a)" [ "Dict" ] "a : String\na =\n    Dict.size <| Dict.empty" ]
                in
                ( Rules.Project.reports checked |> List.map summary
                , Rules.Project.fix Nothing checked |> List.map (Tuple.mapSecond (Result.mapError (List.map .title)))
                )
                    |> Expect.equal ( [ "A:8:15 No <|" ], [ ( "A", Err [ "TYPE MISMATCH" ] ) ] )
            )
        , Test.test "a fix that makes code with a type error isn't used"
            (\() ->
                let
                    toText : Rules.Rule.AnyRule () ()
                    toText =
                        Rules.Rule.CheckedRule
                            { name = "ToText"
                            , collectImports = \_ -> ()
                            , collectDeclaration = \_ _ -> ()
                            , check =
                                List.map
                                    (\( name, _ ) ->
                                        { moduleName = name
                                        , declaration = Nothing
                                        , error = { region = { start = { row = 1, column = 1 }, end = { row = 1, column = 1 } }, message = "", details = [] }
                                        , fix = Just (Rules.Rule.FixDeclaration "a" (Rules.Ast.replace (\_ -> Just (Rules.Ast.value "" "True"))))
                                        }
                                    )
                            }
                in
                fixAll toText [ moduleText "A exposing (a)" [] "a : Int\na =\n    1" ]
                    |> Expect.equal (Err [ "TYPE MISMATCH" ])
            )
        ]


pizzas : Rules.Ast.Expr Rules.Ast.Region info -> List Rules.Ast.Region
pizzas (Rules.Ast.Expr expr) =
    case expr.node of
        Rules.Ast.Operators _ _ rest ->
            List.filter (\{ operator } -> operator == "<|") rest |> List.map .region

        _ ->
            []


withoutPizza : Rules.Ast.Expr region info -> Maybe Rules.Ast.NewExpr
withoutPizza (Rules.Ast.Expr expr) =
    case expr.node of
        Rules.Ast.Operators _ function [ { operator, right } ] ->
            if operator == "<|" then
                Just (Rules.Ast.call (Rules.Ast.uncheck function) [ Rules.Ast.uncheck right ])

            else
                Nothing

        _ ->
            Nothing



-- HELPERS


{-| A module, formatted as `make format` does.
-}
moduleText : String -> List String -> String -> String
moduleText header imports body =
    "module "
        ++ header
        ++ "\n\n"
        ++ (case imports of
                [] ->
                    ""

                _ ->
                    String.concat (List.map (\name -> "import " ++ name ++ "\n") imports) ++ "\n"
           )
        ++ "\n"
        ++ body
        ++ "\n"


{-| Adds modules, each after those it imports, and gives the titles of the problems found.
-}
addAll : Rules.Rule.AnyRule imports declaration -> List String -> ( List String, Rules.Project.Project imports declaration )
addAll rule modules =
    List.foldl
        (\text ( problems, soFar ) ->
            let
                added : { project : Rules.Project.Project imports declaration, problems : List Rules.Check.Problem, interfaceChanged : Bool }
                added =
                    Rules.Project.add text soFar
            in
            ( problems ++ List.map .title added.problems, added.project )
        )
        ( [], Rules.Project.empty [ { rule = rule, reportsIn = \_ -> True } ] TypeCheck.Packages.interfaces )
        modules


project : Rules.Rule.AnyRule imports declaration -> List String -> Result (List String) (Rules.Project.Project imports declaration)
project rule modules =
    case addAll rule modules of
        ( [], checked ) ->
            Ok checked

        ( problems, _ ) ->
            Err problems


summary : Rules.Project.Report -> String
summary report =
    report.moduleName ++ ":" ++ String.fromInt report.error.region.start.row ++ ":" ++ String.fromInt report.error.region.start.column ++ " " ++ report.error.message


{-| What is reported, and the text of the last module once it is fixed.
-}
fixAll : Rules.Rule.AnyRule imports declaration -> List String -> Result (List String) { reports : List String, text : String }
fixAll rule modules =
    project rule modules
        |> Result.andThen
            (\checked ->
                case Rules.Project.fix Nothing checked of
                    [ ( _, fixed ) ] ->
                        Result.map (\text -> { reports = List.map summary (Rules.Project.reports checked), text = text }) fixed
                            |> Result.mapError (List.map .title)

                    _ ->
                        Ok
                            { reports = List.map summary (Rules.Project.reports checked)
                            , text = List.reverse modules |> List.head |> Maybe.withDefault ""
                            }
            )
