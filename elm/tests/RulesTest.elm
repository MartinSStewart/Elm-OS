module RulesTest exposing (codeInOneDeclaration, fixes, halts, onlyOwnUiIds, qualifiedImports, simplify, testModules, wholeModules)

import Compiler.Elm.ModuleName
import Compiler.IR.Canonical
import Expect
import Rules.AllConstructors
import Rules.AllRecordFields
import Rules.Ast
import Rules.Check
import Rules.CodecNames
import Rules.Halts
import Rules.Local
import Rules.ModuleHeaders
import Rules.NoDebug
import Rules.OnlyOwnUiIds
import Rules.Operators
import Rules.Project
import Rules.QualifiedImports
import Rules.Rule
import Rules.Simplify
import Rules.SimplifyUi
import Rules.StaleReferences
import Rules.UnusedCode
import Rules.UnusedExports
import Test exposing (Test)
import TypeCheck.Packages


{-| The code rules (elm/src/Rules), on small projects. -}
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
                [ moduleText
                    "Paint exposing (a, b)"
                    [ "Paint.Types", "UiId" ]
                    "a =\n    UiId.Paint Paint.Types.Button\n\n\nb =\n    List.map UiId.Paint [ Paint.Types.Button ]"
                , moduleText
                    "Paint.Canvas exposing (a)"
                    [ "Paint.Types", "UiId" ]
                    "a =\n    UiId.Paint Paint.Types.Button"
                ]
                    |> check []
            )
        , Test.test "an app can use an id it is given, match on any, and name an App"
            (\() ->
                [ moduleText
                    "Paint exposing (a, b, c)"
                    [ "UiId" ]
                    "a id =\n    { id = id }\n\n\nb focus =\n    case focus of\n        Just (UiId.Code _) ->\n            True\n\n        Just UiId.PowerOffButton ->\n            True\n\n        _ ->\n            False\n\n\nc =\n    UiId.CodeApp"
                ]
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
                [ moduleText
                    "Paint exposing (a, b)"
                    [ "UiId" ]
                    "a =\n    UiId.PowerOffButton\n\n\nb =\n    UiId.SaveButton"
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
                [ moduleText
                    "Code exposing (fixed, given, uiId, view)"
                    [ "Code.Types", "UiId" ]
                    "uiId =\n    UiId.Code\n\n\nview model =\n    { child = button model }\n\n\nbutton model =\n    { id = uiId Code.Types.Button, text = model }\n\n\ngiven id =\n    { id = id }\n\n\nfixed =\n    1"
                , moduleText
                    "Paint exposing (a, b, c, d)"
                    [ "Code", "Code.Types" ]
                    "a =\n    Code.uiId Code.Types.Button\n\n\nb =\n    Code.view \"Paint\"\n\n\nc id =\n    Code.given id\n\n\nd =\n    Code.fixed"
                ]
                    |> check
                        [ "Paint:8:5 " ++ indirect "Code.uiId" "Code", "Paint:12:5 " ++ indirect "Code.view" "Code" ]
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
                [ moduleText
                    "Pictures exposing (saveable)"
                    [ "UiId" ]
                    "saveable picture =\n    { id = UiId.SaveButton, child = picture }"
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
                |> Expect.equal
                    (Ok { reports = [ "A:3:8 Write `" ++ wanted ++ "`, and what it gives qualified" ], text = to })
    in
    Test.describe "QualifiedImports"
        [ Test.test "allows plain imports"
            (\() ->
                moduleText
                    "A exposing (a)"
                    [ "Dict exposing (Dict)", "Json.Encode" ]
                    "a : Dict Int Json.Encode.Value\na =\n    Dict.empty"
                    |> allowed []
            )
        , Test.test "writes a type named like its module unqualified"
            (\() ->
                { wanted = "import Dict exposing (Dict)"
                , from = moduleText "A exposing (a)" [ "Dict" ] "a : Dict.Dict Int (Maybe Int)\na =\n    Dict.empty"
                , to =
                    moduleText
                        "A exposing (a)"
                        [ "Dict exposing (Dict)" ]
                        "a : Dict Int (Maybe Int)\na =\n    Dict.empty"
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
                moduleText
                    "A exposing (a)"
                    [ "E" ]
                    "a : E.Piece -> Int\na p =\n    case p of\n        E.E n ->\n            n\n\n        E.T ->\n            0"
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
                , to =
                    moduleText
                        "A exposing (a)"
                        [ "Json.Encode" ]
                        "a : Json.Encode.Value\na =\n    Json.Encode.list Json.Encode.int [ 1 ]"
                }
                    |> rewrites []
            )
        , Test.test "qualifies exposed types and constructors, in patterns and lets too"
            (\() ->
                { wanted = "import B"
                , from =
                    moduleText
                        "A exposing (a)"
                        [ "B exposing (R, T(..))", "Dict exposing (Dict)" ]
                        "a : Dict Int T -> R\na d =\n    case Dict.get 1 d of\n        Just (X y) ->\n            let\n                f : T -> T\n                f t =\n                    case t of\n                        X z ->\n                            X z\n\n                        Y ->\n                            Y\n            in\n            R (f (X y))\n\n        _ ->\n            R Y"
                , to =
                    moduleText
                        "A exposing (a)"
                        [ "B", "Dict exposing (Dict)" ]
                        "a : Dict Int B.T -> B.R\na d =\n    case Dict.get 1 d of\n        Just (B.X y) ->\n            let\n                f : B.T -> B.T\n                f t =\n                    case t of\n                        B.X z ->\n                            B.X z\n\n                        B.Y ->\n                            B.Y\n            in\n            B.R (f (B.X y))\n\n        _ ->\n            B.R B.Y"
                }
                    |> rewrites
                        [ moduleText
                            "B exposing (R, T(..))"
                            []
                            "type T\n    = X Int\n    | Y\n\n\ntype alias R =\n    { t : T }"
                        ]
            )
        , Test.test "keeps default imports, and the module's own names, unqualified"
            (\() ->
                { wanted = "import Maybe"
                , from =
                    moduleText
                        "A exposing (a)"
                        [ "Maybe exposing (Maybe(..))" ]
                        "type A\n    = A (Maybe Int)\n\n\na : A\na =\n    A (Just 1)"
                , to =
                    moduleText
                        "A exposing (a)"
                        [ "Maybe" ]
                        "type A\n    = A (Maybe Int)\n\n\na : A\na =\n    A (Just 1)"
                }
                    |> rewrites []
            )
        , Test.test "reports an exposed operator without a fix"
            (\() ->
                let
                    text : String
                    text =
                        moduleText
                            "A exposing (a)"
                            [ "Url.Parser exposing ((</>))" ]
                            "a =\n    Url.Parser.int </> Url.Parser.int"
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
                            |> List.map
                                (\report ->
                                    String.split "` may call" report.error.message
                                        |> List.head
                                        |> Maybe.withDefault ""
                                        |> String.dropLeft 1
                                )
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


{-| The rules that look at one declaration at a time. Each case is the code of `a`, and what is reported
in it.
-}
codeInOneDeclaration : Test
codeInOneDeclaration =
    let
        parsed : Rules.Local.LocalRule () -> Rules.Rule.AnyRule () (List Rules.Local.Problem)
        parsed rule =
            Rules.Rule.ParsedRule (Rules.Local.rule rule)

        typed : Rules.Local.LocalRule Rules.Ast.Typed -> Rules.Rule.AnyRule () (List Rules.Local.Problem)
        typed rule =
            Rules.Rule.CheckedRule (Rules.Local.rule rule)

        unused : String -> String -> List String -> Test
        unused =
            finds (Rules.Rule.ParsedRule Rules.UnusedCode.rule)
    in
    Test.describe "Rules that look at one declaration"
        [ finds (parsed Rules.StaleReferences.rule)
            "an older version of a name"
            "a model =\n    let\n        model2 =\n            model + 1\n\n        model3 =\n            model * 2\n    in\n    model3"
            [ "10:13 `model` is an older version of `model2`" ]
        , finds (parsed Rules.StaleReferences.rule)
            "versions out of order"
            "a =\n    let\n        x2 =\n            1\n\n        x1 =\n            2\n    in\n    x2"
            [ "9:9 `x1` is defined after `x2`" ]
        , finds (parsed Rules.StaleReferences.rule)
            "each version from the one before, and a branch's own, are fine"
            "a model maybe =\n    let\n        model2 =\n            model + 1\n    in\n    case maybe of\n        Just model3 ->\n            model3\n\n        Nothing ->\n            model2"
            []
        , finds (typed Rules.AllRecordFields.rule)
            "an argument that leaves out a field"
            "a : { name : String, age : Int } -> String\na { name } =\n    name"
            [ "5:3 This leaves out some of the record's fields: age" ]
        , finds (typed Rules.AllRecordFields.rule)
            "one of a type alias"
            "a : Person Int -> String\na { name } =\n    name\n\n\ntype alias Person age =\n    { name : String, age : age }"
            [ "5:3 This leaves out some of the record's fields: age" ]
        , finds (typed Rules.AllRecordFields.rule)
            "all fields, and the ones an extensible record names, are fine"
            "a : { name : String, age : Int } -> { b | c : Int } -> Int\na { name, age } { c } =\n    String.length name + age + c"
            []
        , finds (parsed Rules.CodecNames.rule)
            "a decoder's name"
            "aThingDecoder =\n    1"
            [ "4:1 Name this `decodeAThing`" ]
        , finds (parsed Rules.CodecNames.rule) "a name that is only `encoder` is fine" "encoder =\n    1" []
        , finds (typed Rules.NoDebug.rule)
            "Debug.toString and Debug.todo"
            "a x =\n    if x == 1 then\n        Debug.toString x\n\n    else\n        Debug.todo \"\""
            [ "6:9 `Debug.toString` can't be used", "9:9 `Debug.todo` can't be used" ]
        , finds (typed Rules.NoDebug.rule) "another toString is fine" "a =\n    toString 1\n\n\ntoString x =\n    x" []
        , unused "arguments"
            "a x y =\n    List.map (\\z -> y) [ 1 ]"
            [ "4:3 The argument `x` isn't used", "5:16 The argument `z` isn't used" ]
        , unused "an argument that is only passed on"
            "a x n =\n    if n <= 0 then\n        0\n\n    else\n        a x (n - 1)"
            [ "4:3 The argument `x` is only passed on when the function calls itself" ]
        , unused
            "one that is changed on the way is used, as it is read"
            "a x n =\n    if n <= 0 then\n        0\n\n    else\n        a (x + 1) (n - 1)"
            []
        , unused "definitions in a let, and what they take apart"
            "a =\n    let\n        b =\n            1\n\n        c x =\n            c x\n\n        ( d, e ) =\n            ( 1, 2 )\n    in\n    d"
            [ "6:9 `b` isn't used"
            , "9:9 `c` isn't used"
            , "9:11 The argument `x` is only passed on when the function calls itself"
            , "12:14 `e` isn't used"
            ]
        , unused "a name used in one branch isn't used in another"
            "a m =\n    case m of\n        Ok x ->\n            x\n\n        Err x ->\n            0"
            [ "9:13 `x` isn't used" ]
        , unused "a record that is updated is used" "a r =\n    { r | x = 1 }" []
        , unused "patterns that say nothing"
            "a ( _, _ ) =\n    case ( 1, 2 ) of\n        ( _, _ ) ->\n            3"
            [ "4:3 This pattern gives nothing a name", "6:9 This pattern gives nothing a name" ]
        , finds (parsed Rules.Operators.rule)
            "compositions"
            "a =\n    List.map (negate >> abs) [ 1 ]"
            [ "5:22 `>>` isn't used in Elm OS" ]
        , finds (parsed Rules.Operators.rule)
            "an operator that is easy to read the wrong way round"
            "a =\n    List.map ((-) 1) [ 1 ]"
            [ "5:15 `(-)` with one argument is easy to read the wrong way round" ]
        , finds
            (parsed Rules.Operators.rule)
            "one whose order doesn't matter is fine"
            "a =\n    List.map ((+) 1) [ 1 ]"
            []
        , becomes
            (parsed Rules.Operators.rule)
            "a <|"
            "String.concat <| List.map String.fromInt <| [ 1 ] ++ [ 2 ]"
            "String.concat (List.map String.fromInt ([ 1 ] ++ [ 2 ]))"
        ]


{-| Reports `code`, written as `a`.
-}
finds : Rules.Rule.AnyRule header declaration -> String -> String -> List String -> Test
finds rule description code expected =
    Test.test description
        (\() ->
            project rule [ "module A exposing (..)\n\n\n" ++ code ++ "\n" ]
                |> Result.map
                    (\checked ->
                        Rules.Project.reports checked
                            |> List.map
                                (\{ error } ->
                                    String.fromInt error.region.start.row
                                        ++ ":"
                                        ++ String.fromInt error.region.start.column
                                        ++ " "
                                        ++ error.message
                                )
                    )
                |> Expect.equal (Ok expected)
        )


{-| The body of `a` in one line, and what one round of fixes makes of it.
-}
becomes : Rules.Rule.AnyRule header declaration -> String -> String -> String -> Test
becomes rule description before after =
    Test.test description
        (\() ->
            let
                around : String -> String
                around body =
                    "module A exposing (..)\n\n\na x f list record =\n    " ++ body ++ "\n"
            in
            fixAll rule [ around before ] |> Result.map .text |> Expect.equal (Ok (around after))
        )


simplify : Test
simplify =
    let
        ui : String -> String -> String -> Test
        ui description before after =
            Test.test description
                (\() ->
                    let
                        around : String -> String
                        around body =
                            moduleText "A exposing (a)" [ "Ui" ] ("a child =\n    " ++ body)
                    in
                    fixAll (Rules.Rule.ParsedRule (Rules.Local.rule Rules.SimplifyUi.rule)) [ uiModule, around before ]
                        |> Result.map .text
                        |> Expect.equal (Ok (around after))
                )
    in
    Test.describe "Simplify"
        (List.map
            (\( before, after ) ->
                becomes (Rules.Rule.ParsedRule (Rules.Local.rule Rules.Simplify.rule)) before before after
            )
            [ ( "identity x", "x" )
            , ( "List.map identity list", "list" )
            , ( "list |> List.map identity |> List.reverse", "list |> List.reverse" )
            , ( "list |> List.map f |> List.concat", "list |> List.concatMap f" )
            , ( "List.concat (List.map f list)", "List.concatMap f list" )
            , ( "List.filterMap identity (List.map f list)", "List.filterMap f list" )
            , ( "List.head (List.map f list)", "List.head list |> Maybe.map f" )
            , ( "List.foldl f x (List.reverse list)", "List.foldr f x list" )
            , ( "list |> List.reverse |> List.foldr f x", "list |> List.foldl f x" )
            , ( "List.foldl (::) [] list", "List.reverse list" )
            , ( "String.join \"\" list", "String.concat list" )
            , ( "String.fromInt 3", "\"3\"" )
            , ( "Maybe.withDefault x (Just f)", "f" )
            , ( "not (not x)", "x" )
            , ( "not (x == f + 1)", "x /= f + 1" )
            , ( "list == [] && f 1", "List.isEmpty list && f 1" )
            , ( "f 1 && True || x", "f 1 || x" )
            , ( "x == True", "x" )
            , ( "x * 1 + f 2 * 3", "x + f 2 * 3" )
            , ( "(x + 0) * 2", "x * 2" )
            , ( "list ++ [] ++ [ x ]", "list ++ [ x ]" )
            , ( "{ record | x = record.x, y = x }", "{ record | y = x }" )
            , ( "{ record | x = record.x }", "record" )

            -- Left as they are.
            , ( "not (x < 1)", "not (x < 1)" )
            , ( "x - 0 - 1", "x - 1" )
            , ( "x - (0 - 1)", "x - (0 - 1)" )
            , ( "x |> f 1 |> List.map x", "x |> f 1 |> List.map x" )
            ]
            ++ [ finds (Rules.Rule.ParsedRule (Rules.Local.rule Rules.Simplify.rule))
                    "ifs, cases and lets"
                    "a x f =\n    let\n        b =\n            if x then\n                True\n\n            else\n                False\n\n        c =\n            case x of\n                True ->\n                    b\n\n                False ->\n                    f\n    in\n    c"
                    [ "5:5 Write what `c` is after `in`, without the name"
                    , "7:13 Write the condition alone"
                    , "14:13 Write this with `if`"
                    ]
               , ui "an el that does nothing" "Ui.el { pad = Ui.noPadding, style = Ui.NoBorderOrFill } child" "child"
               , ui "an el that only adds padding"
                    "Ui.el { pad = Ui.padXY 8 8, style = Ui.Filled } (Ui.el { pad = Ui.padXY 4 0, style = Ui.NoBorderOrFill } child)"
                    "Ui.el { pad = Ui.padXY 12 8, style = Ui.Filled }\n        child"
               , ui "a padding with other sides"
                    "Ui.el { pad = Ui.padXY 8 8, style = Ui.Filled } (Ui.el { pad = { top = 1, bottom = 0, left = 0, right = 0 }, style = Ui.NoBorderOrFill } child)"
                    "Ui.el { pad = { top = 9, bottom = 8, left = 8, right = 8 }, style = Ui.Filled }\n        child"
               , ui
                    "an el with a style is needed"
                    "Ui.el { pad = Ui.noPadding, style = Ui.Filled } child"
                    "Ui.el { pad = Ui.noPadding, style = Ui.Filled } child"
               , ui "a row of one" "Ui.row 8 [ child ]" "child"
               ]
        )


uiModule : String
uiModule =
    moduleText
        "Ui exposing (Style(..), el, noPadding, padXY, row)"
        []
        "type Style\n    = NoBorderOrFill\n    | Filled\n\n\nnoPadding =\n    padXY 0 0\n\n\npadXY x y =\n    { top = y, bottom = y, left = x, right = x }\n\n\nel : { pad : { top : Int, bottom : Int, left : Int, right : Int }, style : Style } -> Int -> Int\nel _ child =\n    child\n\n\nrow : Int -> List Int -> Int\nrow _ children =\n    List.sum children"


{-| The rules that need all of a module, or several.
-}
wholeModules : Test
wholeModules =
    let
        check : Rules.Rule.AnyRule header declaration -> String -> List String -> List String -> Test
        check rule description texts expected =
            Test.test description
                (\() ->
                    project rule texts
                        |> Result.map (\checked -> Rules.Project.reports checked |> List.map summary)
                        |> Expect.equal (Ok expected)
                )

        unusedCode : String -> List String -> List String -> Test
        unusedCode =
            check (Rules.Rule.ParsedRule Rules.UnusedCode.rule)

        unusedExports : String -> List String -> List String -> Test
        unusedExports =
            check (Rules.Rule.CheckedRule Rules.UnusedExports.rule)

        headers : String -> List String -> List String -> Test
        headers =
            check (Rules.Rule.ParsedRule Rules.ModuleHeaders.rule)

        allColors : String -> List String -> List String -> Test
        allColors =
            check (Rules.Rule.CheckedRule Rules.AllConstructors.rule)

        colors : String
        colors =
            moduleText "Colors exposing (Color(..))" [] "type Color\n    = Red\n    | Other Int"
    in
    Test.describe "Rules that look at modules"
        [ unusedCode "a value and types that aren't used or exposed"
            [ moduleText
                "A exposing (a)"
                []
                "a : Used -> Int\na _ =\n    1\n\n\nb n =\n    b n\n\n\ntype alias Used =\n    Int\n\n\ntype Unused\n    = Unused Int"
            ]
            [ "A:9:1 `b` isn't used"
            , "A:9:3 The argument `n` is only passed on when the function calls itself"
            , "A:17:6 `Unused` isn't used"
            ]
        , unusedCode "a type is used if its constructor is"
            [ moduleText "A exposing (a)" [] "a =\n    case B of\n        B ->\n            1\n\n\ntype T\n    = B" ]
            []
        , Test.test "an import that isn't used, and the fix"
            (\() ->
                fixAll (Rules.Rule.ParsedRule Rules.UnusedCode.rule)
                    [ moduleText
                        "A exposing (a)"
                        [ "Dict exposing (Dict)", "Json.Encode", "Set exposing (Set)" ]
                        "a : Dict Int Int -> Int\na _ =\n    Set.size (Set.fromList [ 1 ])"
                    ]
                    |> Expect.equal
                        (Ok
                            { reports = [ "A:4:8 `Json.Encode` is imported but not used" ]
                            , text =
                                moduleText
                                    "A exposing (a)"
                                    [ "Dict exposing (Dict)", "Set exposing (Set)" ]
                                    "a : Dict Int Int -> Int\na _ =\n    Set.size (Set.fromList [ 1 ])"
                            }
                        )
            )
        , unusedExports "what no other module uses"
            [ moduleText
                "B exposing (T, U(..), used, unused)"
                []
                "type alias T =\n    Int\n\n\ntype U\n    = V\n    | W\n\n\nused : T -> U\nused _ =\n    V\n\n\nunused =\n    1"
            , moduleText "Main exposing (main)" [ "B" ] "main =\n    B.used 1"
            ]
            [ "B:1:36 No other module uses `B.unused`", "B:10:7 Nothing makes a `W`" ]
        , unusedExports "a module nothing imports"
            [ moduleText "B exposing (b)" [] "b =\n    1" ]
            [ "B:1:20 Nothing imports the module `B`" ]
        , headers "exposing everything, no annotation, and a hidden type"
            [ "module A exposing (..)\n\n\na =\n    1\n"
            , moduleText
                "B exposing (T(..), b)"
                []
                "type T\n    = T U\n\n\ntype U\n    = U\n\n\nb : U -> Int\nb _ =\n    1"
            ]
            [ "A:1:19 List what the module exposes"
            , "A:4:1 `a` has no type annotation"
            , "B:5:9 `T` is exposed, but its type names `U`, which isn't"
            , "B:12:5 `b` is exposed, but its type names `U`, which isn't"
            ]
        , headers "a type that keeps its constructors to itself can hold a hidden one"
            [ moduleText "B exposing (T)" [] "type T\n    = T U\n\n\ntype U\n    = U" ]
            []
        , headers "names that aren't in the comment"
            [ "module A exposing (a, b)\n\n{-| Things.\n\n@docs a\n\n-}\n\n\na : Int\na =\n    1\n\n\nb : Int\nb =\n    1\n" ]
            [ "A:1:23 `b` isn't after `@docs` in the module's comment" ]
        , allColors "a list named all that leaves out a constructor"
            [ colors
            , moduleText
                "A exposing (allColors)"
                [ "Colors" ]
                "allColors : List Colors.Color\nallColors =\n    [ Colors.Red ]"
            ]
            [ "A:7:1 `allColors` leaves out Other" ]
        , allColors "one that has them all, and one of another type"
            [ colors
            , moduleText
                "A exposing (allColors, allNames)"
                [ "Colors" ]
                "allColors : List Colors.Color\nallColors =\n    [ Colors.Red, Colors.Other 1 ]\n\n\nallNames : List String\nallNames =\n    [ \"a\" ]"
            ]
            []
        ]


{-| The tests (elm/tests) are only parsed.
-}
testModules : Test
testModules =
    let
        reports : Rules.Rule.AnyRule header declaration -> List String -> String -> Result (List String) (List String)
        reports rule others test =
            project rule others
                |> Result.map
                    (\checked -> Rules.Project.addTest test checked |> Rules.Project.reports |> List.map summary)
    in
    Test.describe "Rules in elm/tests"
        [ Test.test "what a test uses is used, and a Test needs no one to use it"
            (\() ->
                moduleText
                    "BTest exposing (helper, tests)"
                    [ "B exposing (B)", "Test exposing (Test)" ]
                    "tests : Test\ntests =\n    Test.test B.used (B.X Own)\n\n\ntype Own\n    = Own\n    | Other\n\n\nhelper : B\nhelper =\n    1"
                    |> reports
                        (Rules.Rule.CheckedRuleAndTests Rules.UnusedExports.rule Rules.UnusedExports.testsCollector)
                        [ moduleText
                            "B exposing (B, T(..), unused, used)"
                            []
                            "type alias B =\n    Int\n\n\ntype T\n    = X\n    | Y\n\n\nused : T\nused =\n    Y\n\n\nunused =\n    1"
                        ]
                    |> Expect.equal
                        (Ok
                            [ "B:1:30 No other module uses `B.unused`"
                            , "BTest:1:24 No other module uses `BTest.helper`"
                            , "BTest:14:7 Nothing makes a `Other`"
                            ]
                        )
            )
        , Test.test "imports are written the same way"
            (\() ->
                moduleText
                    "BTest exposing (a)"
                    [ "Dict exposing (Dict)", "Json.Encode as E", "Set" ]
                    "a : Dict Int Set.Set\na =\n    E.int"
                    |> reports
                        (Rules.Rule.CheckedRuleAndTests
                            Rules.QualifiedImports.rule
                            Rules.QualifiedImports.testsCollector
                        )
                        []
                    |> Expect.equal
                        (Ok
                            [ "BTest:4:8 Write `import Json.Encode`, and what it gives qualified"
                            , "BTest:5:8 Write `import Set exposing (Set)`, and what it gives qualified"
                            ]
                        )
            )
        , Test.test "Debug.todo"
            (\() ->
                moduleText "BTest exposing (a)" [] "a =\n    Debug.todo \"\""
                    |> reports
                        (Rules.Rule.CheckedRuleAndTests
                            (Rules.Local.rule Rules.NoDebug.rule)
                            (Rules.Local.testsCollector Rules.NoDebug.inTests)
                        )
                        []
                    |> Expect.equal (Ok [ "BTest:5:5 `Debug.todo` can't be used" ])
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
                , collectHeader = \_ -> ()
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
                                            , fix =
                                                Just
                                                    (Rules.Rule.FixDeclaration
                                                        declaration
                                                        (Rules.Ast.replace withoutPizza)
                                                    )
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
                    [ moduleText
                        "A exposing (a, b)"
                        [ "Dict" ]
                        "{-| Doc. -}\na =\n    -- Why.\n    Dict.size <| Dict.singleton 1 2\n\n\nb =\n    [ 1 -- one\n    , 2\n    ]"
                    ]
                    |> Expect.equal
                        (Ok
                            { reports = [ "A:9:15 No <|" ]
                            , text =
                                moduleText
                                    "A exposing (a, b)"
                                    [ "Dict" ]
                                    "{-| Doc. -}\na =\n    -- Why.\n    Dict.size (Dict.singleton 1 2)\n\n\nb =\n    [ 1 -- one\n    , 2\n    ]"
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
                Rules.Check.check
                    TypeCheck.Packages.interfaces
                    (moduleText "A exposing (a)" [] "a : item -> List item\na x =\n    [ x ]")
                    |> Result.map
                        (\( tree, _ ) ->
                            List.concatMap Rules.Ast.infos tree.declarations
                                |> List.map (\info -> info.tipe ())
                                |> List.filter
                                    (\tipe ->
                                        tipe
                                            == variable
                                            || tipe
                                            == Compiler.IR.Canonical.TType
                                                Compiler.Elm.ModuleName.list
                                                "List"
                                                [ variable ]
                                    )
                                |> List.length
                        )
                    -- In the annotation `item`, `item` and `List item`, then `x`, `x` and `[ x ]`.
                    |> Expect.equal (Ok 6)
            )
        , Test.test "a rule that needs no types works in a module with a type error, but fixes nothing there"
            (\() ->
                let
                    ( _, checked ) =
                        addAll
                            noPizza
                            [ moduleText "A exposing (a)" [ "Dict" ] "a : String\na =\n    Dict.size <| Dict.empty" ]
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
                            , collectHeader = \_ -> ()
                            , collectDeclaration = \_ _ -> ()
                            , check =
                                List.map
                                    (\( name, _ ) ->
                                        { moduleName = name
                                        , declaration = Nothing
                                        , error =
                                            { region =
                                                { start = { row = 1, column = 1 }
                                                , end = { row = 1, column = 1 }
                                                }
                                            , message = ""
                                            , details = []
                                            }
                                        , fix =
                                            Just
                                                (Rules.Rule.FixDeclaration
                                                    "a"
                                                    (Rules.Ast.replace (\_ -> Just (Rules.Ast.value "" "True")))
                                                )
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
addAll :
    Rules.Rule.AnyRule imports declaration
    -> List String
    -> ( List String, Rules.Project.Project imports declaration )
addAll rule modules =
    List.foldl
        (\text ( problems, soFar ) ->
            let
                added :
                    { project : Rules.Project.Project imports declaration
                    , problems : List Rules.Check.Problem
                    , interfaceChanged : Bool
                    }
                added =
                    Rules.Project.add text soFar
            in
            ( problems ++ List.map .title added.problems, added.project )
        )
        ( [], Rules.Project.empty [ { rule = rule, reportsIn = \_ -> True } ] TypeCheck.Packages.interfaces )
        modules


project :
    Rules.Rule.AnyRule imports declaration
    -> List String
    -> Result (List String) (Rules.Project.Project imports declaration)
project rule modules =
    case addAll rule modules of
        ( [], checked ) ->
            Ok checked

        ( problems, _ ) ->
            Err problems


summary : Rules.Project.Report -> String
summary report =
    report.moduleName
        ++ ":"
        ++ String.fromInt report.error.region.start.row
        ++ ":"
        ++ String.fromInt report.error.region.start.column
        ++ " "
        ++ report.error.message


{-| What is reported, and the text of the last module once it is fixed.
-}
fixAll :
    Rules.Rule.AnyRule imports declaration
    -> List String
    -> Result (List String) { reports : List String, text : String }
fixAll rule modules =
    project rule modules
        |> Result.andThen
            (\checked ->
                case Rules.Project.fix Nothing checked of
                    [ ( _, fixed ) ] ->
                        Result.map
                            (\text -> { reports = List.map summary (Rules.Project.reports checked), text = text })
                            fixed
                            |> Result.mapError (List.map .title)

                    _ ->
                        Ok
                            { reports = List.map summary (Rules.Project.reports checked)
                            , text = List.reverse modules |> List.head |> Maybe.withDefault ""
                            }
            )
