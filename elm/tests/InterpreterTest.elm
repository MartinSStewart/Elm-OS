module InterpreterTest exposing (suite)

{-| The interpreter the Code app's Msgs tab steps with (Interpreter.\*): small programs, and real msgs, which
must give the same Model as the compiled program did.
-}

import Coord
import Dict
import Expect
import Generated.PackageSources
import HostMessage
import Inspect
import Interpreter.Machine
import Interpreter.Program
import Interpreter.Shims
import Interpreter.Types
import Main
import MsgHistory
import Replay.Stepper
import Replay.Types
import Set
import Test exposing (Test)


{-| The text of the value that a module's `answer` has.
-}
answerOf : List String -> String -> String
answerOf =
    answerTo Interpreter.Types.Unit


{-| `answer` can use what it is given.
-}
answerTo : Interpreter.Types.Value -> List String -> String -> String
answerTo argument declarations answer =
    let
        text : String
        text =
            [ "module Test exposing (..)"
            , "import Array"
            , "import Bytes"
            , "import Bytes.Decode"
            , "import Bytes.Encode"
            , "import Date"
            , "import Dict"
            , "import Hex"
            , "import Json.Decode"
            , "import Json.Encode"
            , "import Quantity"
            , "import SeqDict"
            , "import Set"
            , "import Time"
            ]
                ++ declarations
                ++ [ "answer given =", "    " ++ answer ]
                |> String.join "\n"

        source : String -> Maybe String
        source name =
            if name == "Test" then
                Just text

            else
                case Interpreter.Shims.source name of
                    Just shim ->
                        Just shim

                    Nothing ->
                        Generated.PackageSources.source name
    in
    case Interpreter.Program.global "Test" "answer" (Interpreter.Program.program source) of
        Interpreter.Program.Known program function ->
            let
                machine : Interpreter.Machine.Machine
                machine =
                    Interpreter.Machine.call program { function = function, arguments = [ argument ] }
                        |> advanceFar 100
            in
            case machine.status of
                Interpreter.Machine.Finished value ->
                    Interpreter.Program.preview value

                Interpreter.Machine.Stuck problem ->
                    "stuck: " ++ problem

                Interpreter.Machine.Running _ ->
                    "still running"

        Interpreter.Program.ToEvaluate _ _ ->
            "not a function"

        Interpreter.Program.Missing problem ->
            "missing: " ++ problem


advanceFar : Int -> Interpreter.Machine.Machine -> Interpreter.Machine.Machine
advanceFar times machine =
    if times == 0 then
        machine

    else
        advanceFar (times - 1) (Interpreter.Machine.advance 100000 machine)


gives : String -> List String -> String -> String -> Test
gives name declarations answer expected =
    Test.test name (\_ -> answerOf declarations answer |> Expect.equal expected)


programs : Test
programs =
    Test.describe "programs"
        [ gives "operators have their precedence" [] "( 1 + 2 * 3 - 4 // 2 ^ 1, 7 - 2 - 1, 2 ^ 3 ^ 2 )" "( 5, 4, 512 )"
        , gives "pipelines and sorting" [] "[ 3, 1, 2 ] |> List.sort |> List.map (\\n -> n * 2)" "[ 2, 4, 6 ]"
        , gives "functions in a let that call each other, defined after they are used"
            [ "isEven number ="
            , "    let"
            , "        even n = if n == 0 then True else odd (n - one)"
            , "        odd n = if n == 0 then False else even (n - one)"
            , "        one = 1"
            , "    in"
            , "    even number"
            ]
            "( isEven 10, isEven 7 )"
            "( True, False )"
        , gives "fifty thousand calls don't fill the stack"
            [ "count n = if n == 0 then \"done\" else count (n - 1)" ]
            "count 50000"
            "\"done\""
        , gives "patterns"
            [ "type Shape = Circle Float | Box { w : Int, h : Int }"
            , "area shape ="
            , "    case shape of"
            , "        Circle _ -> 0"
            , "        Box { w, h } -> w * h"
            , "third list ="
            , "    case list of"
            , "        _ :: _ :: found :: _ -> Just found"
            , "        _ -> Nothing"
            ]
            "( area (Box { w = 3, h = 4 }), third [ 1, 2, 3 ], third [ 1 ] )"
            "( 12, Just 3, Nothing )"
        , gives
            "record updates and accessors"
            []
            "let point = { x = 1, y = 2 } in ( { point | x = 5 }, .y point )"
            "( { x = 5, y = 2 }, 2 )"
        , gives
            "dictionaries"
            []
            "Dict.fromList [ ( \"b\", 2 ), ( \"a\", 1 ) ] |> Dict.insert \"c\" 3 |> Dict.remove \"a\" |> Dict.toList"
            "[ ( \"b\", 2 ), ( \"c\", 3 ) ]"
        , gives
            "records as keys, whatever the order of their fields"
            []
            "SeqDict.fromList [ ( { w = 1, h = 2 }, \"found\" ) ] |> SeqDict.get { h = 2, w = 1 }"
            "Just \"found\""
        , gives
            "arrays and sets"
            []
            "( Array.fromList [ 1, 2, 3 ] |> Array.set 1 9 |> Array.toList, Set.fromList [ 3, 1, 3 ] |> Set.toList )"
            "( [ 1, 9, 3 ], [ 1, 3 ] )"
        , gives
            "bytes"
            []
            "Bytes.Encode.unsignedInt16 Bytes.BE 513 |> Bytes.Encode.encode |> Bytes.Decode.decode (Bytes.Decode.unsignedInt16 Bytes.LE)"
            "Just 258"
        , gives "JSON" [] "Json.Decode.decodeString (Json.Decode.field \"x\" Json.Decode.int) \"{\\\"x\\\":7}\"" "Ok 7"
        , gives "JSON made of parts"
            [ "optional field decoder = Json.Decode.maybe (Json.Decode.field field decoder)"
            , "name = Json.Decode.oneOf [ Json.Decode.string, Json.Decode.field \"name\" Json.Decode.string ]"
            , "names ="
            , "    optional \"by\" (Json.Decode.oneOf [ Json.Decode.map List.singleton name, Json.Decode.list name ])"
            , "        |> Json.Decode.map (\\found -> Maybe.withDefault [] found |> List.map String.trim)"
            ]
            "List.map (Json.Decode.decodeString names) [ \"{\\\"by\\\":[\\\"a \\\",{\\\"name\\\":\\\"b\\\"}]}\", \"{}\" ]"
            "[ Ok [ \"a\", \"b\" ], Ok [] ]"
        , gives "JSON with eight parts"
            [ "at index = Json.Decode.index index Json.Decode.int"
            , "sum a b c d e f g h = [ a, b, c, d, e, f, g, h ]"
            ]
            "Json.Decode.decodeString (Json.Decode.map8 sum (at 0) (at 1) (at 2) (at 3) (at 4) (at 5) (at 6) (at 7)) \"[1,2,3,4,5,6,7,8]\""
            "Ok [ 1, 2, 3, 4, 5, 6, 7, 8 ]"
        , gives
            "other packages"
            []
            "( Date.fromPosix Time.utc (Time.millisToPosix 1766500000000) |> Date.toIsoString, Hex.toString 255 )"
            "( \"2025-12-23\", \"ff\" )"
        , gives "a name that isn't there stops it" [] "List.nothing 1" "stuck: The debugger can't run List.nothing"
        ]


{-| The msgs of a session, the oldest first.
-}
session : List MsgHistory.Entry
session =
    let
        tap : Int -> List HostMessage.ToElm
        tap code =
            [ HostMessage.Key code True False, HostMessage.Key code False False ]
    in
    HostMessage.Displays
        [ { id = 33
          , name = "eDP-1"
          , position = Coord.xy 0 0
          , size = Coord.xy 1920 1080
          , sizeMm = ( 0, 0 )
          , refreshHz = 60
          , chosenScale = Nothing
          }
        ]
        :: List.concatMap tap [ 46, 30, 38, 46, 28 ]
        ++ [ HostMessage.Mouse 60 490
           , HostMessage.Button 0 True
           , HostMessage.Button 0 False
           , HostMessage.Wheel 1
           , HostMessage.Gesture 22.5 -140.75 1
           ]
        |> List.foldl
            (\message model ->
                Main.persistConfig.update (Main.persistConfig.fromHost (Ok message)) model |> Tuple.first
            )
            Main.persistConfig.init
        |> .msgHistory
        |> MsgHistory.entries
        |> List.reverse


stepInto : MsgHistory.Entry -> Replay.Stepper.Stepper -> Replay.Stepper.Stepper
stepInto entry =
    Replay.Stepper.step
        { search = Nothing
        , call = Just { entry = entry, start = Replay.Types.AtRoot Replay.Types.UpdateRoot, places = [] }
        }


finish : Int -> MsgHistory.Entry -> Replay.Stepper.Stepper -> Replay.Stepper.Stepper
finish framesLeft entry stepper =
    let
        isDone : Bool
        isDone =
            case Replay.Stepper.current stepper |> Maybe.map (\level -> level.machine.status) of
                Just (Interpreter.Machine.Finished _) ->
                    True

                Just (Interpreter.Machine.Stuck _) ->
                    True

                _ ->
                    framesLeft == 0
    in
    if isDone then
        stepper

    else
        finish (framesLeft - 1) entry (stepInto entry stepper)


differences : Replay.Stepper.Stepper -> Maybe (List (List String))
differences stepper =
    Replay.Stepper.current stepper
        |> Maybe.andThen .differences
        |> Maybe.map (List.map .path)


{-| What is seen of the call of Test.answer.
-}
openedAnswer : List String -> Interpreter.Machine.Opened
openedAnswer declarations =
    let
        source : String -> Maybe String
        source name =
            if name == "Test" then
                Just (String.join "\n" ("module Test exposing (..)" :: declarations))

            else
                Generated.PackageSources.source name
    in
    case Interpreter.Program.global "Test" "answer" (Interpreter.Program.program source) of
        Interpreter.Program.Known program function ->
            Interpreter.Machine.open
                program
                { function = function, arguments = [ Interpreter.Types.Int 1, Interpreter.Types.Int 2 ] }
                |> advanceFar 100
                |> .opened

        _ ->
            { values = Dict.empty, calls = Dict.empty, inner = Dict.empty, branches = Set.empty }


{-| What a LargeData kept that is gone: only what is worked out from it is gone too.
-}
unavailable : Test
unavailable =
    let
        goesOn : String -> String -> String -> Test
        goesOn name answer expected =
            Test.test name
                (\_ ->
                    answerTo (Interpreter.Types.Shared Inspect.unavailable)
                        [ "import LargeData", "type Shape = Dot | Box Int", "size { w } = w" ]
                        answer
                        |> String.replace (Inspect.preview Inspect.unavailable) "?"
                        |> Expect.equal expected
                )
    in
    Test.describe "goes on without LargeData that is gone"
        [ goesOn "reading it" "( LargeData.get given, 1 )" "( ?, 1 )"
        , goesOn "a case" "( case LargeData.get given of\n        Dot -> 1\n        _ -> 2, 1 )" "( ?, 1 )"
        , goesOn
            "a case of something it is in"
            "case Just (LargeData.get given) of\n        Just (Box size) -> size\n        _ -> 2"
            "?"
        , goesOn
            "a case that doesn't need it"
            "case ( 1, LargeData.get given ) of\n        ( 2, Dot ) -> 1\n        _ -> 2"
            "2"
        , goesOn "an if" "( if LargeData.get given then 1 else 2, 1 )" "( ?, 1 )"
        , goesOn
            "taking it apart"
            "let ( a, b ) = LargeData.get given in ( a, size (LargeData.get given), 1 )"
            "( ?, ?, 1 )"
        , goesOn
            "a built-in function"
            "( String.length (LargeData.get given) + 1, List.length [ LargeData.get given ] )"
            "( ?, 1 )"
        , goesOn "calling it" "( LargeData.get given 1, 1 )" "( ?, 1 )"
        ]


steppingIn : Test
steppingIn =
    Test.describe "calls that can be stepped into"
        [ Test.test "one that is only given its last argument from outside"
            (\_ ->
                openedAnswer [ "answer a =", "    add a", "", "add a b =", "    a + b" ]
                    |> .calls
                    |> Dict.toList
                    |> List.filter (\( _, call ) -> Interpreter.Machine.canOpen call)
                    |> List.map (\( key, call ) -> ( key, Replay.Stepper.functionName call ))
                    |> Expect.equal [ ( ( ( 3, 5 ), ( 3, 8 ) ), "Test.add" ) ]
            )
        , Test.test "a function written inside it, but not one from around it"
            (\_ ->
                openedAnswer [ "answer a b =", "    List.map (\\n -> n + a) [ b, 3 ]" ]
                    |> .inner
                    |> Dict.toList
                    |> List.map (\( key, made ) -> ( key, List.length made ))
                    |> Expect.equal [ ( ( ( 3, 21 ), ( 3, 26 ) ), 2 ) ]
            )
        ]


{-| What a click on each part of the code of Test.answer is about: the part, and the text of what it is about.
-}
aboutParts : List String -> List ( String, String )
aboutParts declarations =
    let
        text : String
        text =
            String.join "\n" ("module Test exposing (..)" :: declarations)

        source : String -> Maybe String
        source name =
            if name == "Test" then
                Just text

            else
                Generated.PackageSources.source name

        textOf : Interpreter.Machine.Key -> String
        textOf ( ( row, column ), ( endRow, endColumn ) ) =
            String.lines text
                |> List.drop (row - 1)
                |> List.take (endRow - row + 1)
                |> List.indexedMap
                    (\i line ->
                        String.slice
                            (if i == 0 then
                                column - 1

                             else
                                0
                            )
                            (if row + i == endRow then
                                endColumn - 1

                             else
                                String.length line
                            )
                            line
                            |> String.trim
                    )
                |> String.join " "
    in
    case Interpreter.Program.global "Test" "answer" (Interpreter.Program.program source) of
        Interpreter.Program.Known _ (Interpreter.Types.Function (Interpreter.Types.Closure { code }) _) ->
            Replay.Stepper.linesOf text code (Replay.Stepper.spotsOf code)
                |> List.concatMap .pieces
                |> List.filterMap
                    (\{ runs, spot } ->
                        Maybe.map
                            (\found ->
                                ( String.concat (List.map Tuple.second runs)
                                , case found of
                                    Replay.Types.ValueAt key ->
                                        textOf key

                                    Replay.Types.FunctionAt key _ ->
                                        "function: " ++ textOf key
                                )
                            )
                            spot
                    )

        _ ->
            []


clicking : Test
clicking =
    Test.describe "what a click on the code is about"
        [ Test.test "a call and the fields in it"
            (\_ ->
                aboutParts [ "answer model =", "    not model.paint.isOn -- why" ]
                    |> Expect.equal
                        [ ( "not ", "not model.paint.isOn" )
                        , ( "model", "model" )
                        , ( ".paint", "model.paint" )
                        , ( ".isOn", "model.paint.isOn" )
                        ]
            )
        , Test.test "operators, as they bind"
            (\_ ->
                aboutParts [ "answer a b =", "    a + b * 2 |> negate" ]
                    |> Expect.equal
                        [ ( "a", "a" )
                        , ( " + ", "a + b * 2" )
                        , ( "b", "b" )
                        , ( " * ", "b * 2" )
                        , ( "2", "2" )
                        , ( " |> negate", "a + b * 2 |> negate" )
                        ]
            )
        , Test.test "names in a let, in another order than they are needed"
            (\_ ->
                aboutParts
                    [ "answer a ="
                    , "    let"
                    , "        b ="
                    , "            c a"
                    , ""
                    , "        c n ="
                    , "            n"
                    , "    in"
                    , "    b"
                    ]
                    |> List.filter (\( part, _ ) -> String.trim part /= "")
                    |> Expect.equal
                        [ ( "let", "let b = c a  c n = n in b" )
                        , ( "b =", "c a" )
                        , ( "c ", "c a" )
                        , ( "a", "a" )
                        , ( "c n =", "function: c n = n" )
                        , ( "n", "n" )
                        , ( "in", "let b = c a  c n = n in b" )
                        , ( "b", "b" )
                        ]
            )
        , Test.test "a pattern is about what is compared with it"
            (\_ ->
                aboutParts
                    [ "answer a ="
                    , "    case a of"
                    , "        Just b ->"
                    , "            b"
                    , ""
                    , "        Nothing ->"
                    , "            1"
                    ]
                    |> List.map (Tuple.mapFirst String.trim)
                    |> List.filter (\( part, _ ) -> part /= "")
                    |> Expect.equal
                        [ ( "case", "case a of Just b -> b  Nothing -> 1" )
                        , ( "a of", "a" )
                        , ( "Just b ->", "a" )
                        , ( "b", "b" )
                        , ( "Nothing ->", "a" )
                        , ( "1", "1" )
                        ]
            )
        , Test.test "else if, and a function"
            (\_ ->
                aboutParts
                    [ "answer a b ="
                    , "    if a then"
                    , "        1"
                    , ""
                    , "    else if b then"
                    , "        .x"
                    , ""
                    , "    else"
                    , "        \\c -> c"
                    ]
                    |> List.map (Tuple.mapFirst String.trim)
                    |> List.filter (\( part, _ ) -> List.member part [ "b", ".x", "\\c ->", "c" ])
                    |> Expect.equal
                        [ ( "b", "b" ), ( ".x", "function: .x" ), ( "\\c ->", "function: \\c -> c" ), ( "c", "c" ) ]
            )
        ]


search : Test
search =
    Test.test "every call of a function is found, with what it gave"
        (\_ ->
            let
                source : String -> Maybe String
                source name =
                    if name == "Test" then
                        Just
                            (String.join
                                "\n"
                                [ "module Test exposing (..)"
                                , "answer n ="
                                , "    double (double n)"
                                , ""
                                , "double n ="
                                , "    n * 2"
                                ]
                            )

                    else
                        Generated.PackageSources.source name

                find : String -> List ( List String, Maybe String )
                find name =
                    case Interpreter.Program.global "Test" "answer" (Interpreter.Program.program source) of
                        Interpreter.Program.Known program function ->
                            Interpreter.Machine.find
                                name
                                program
                                { function = function, arguments = [ Interpreter.Types.Int 3 ] }
                                |> advanceFar 100
                                |> .found
                                |> Dict.values
                                |> List.map
                                    (\{ call, result } ->
                                        ( List.map Interpreter.Program.preview call.arguments
                                        , Maybe.map Interpreter.Program.preview result
                                        )
                                    )

                        _ ->
                            []
            in
            ( find "Test.double", find "double", find "ouble" )
                |> Expect.equal
                    ( [ ( [ "3" ], Just "6" ), ( [ "6" ], Just "12" ) ]
                    , [ ( [ "3" ], Just "6" ), ( [ "6" ], Just "12" ) ]
                    , []
                    )
        )


searchingMsgs : Test
searchingMsgs =
    let
        search_ :
            String
            -> List Replay.Stepper.Job
            -> { for : Replay.Stepper.SearchFor, jobs : () -> List Replay.Stepper.Job }
        search_ function jobs =
            { for = { function = function, withRoutine = False, newest = 1 }, jobs = \() -> jobs }

        looked : String -> List Replay.Stepper.Job -> Int -> Replay.Stepper.Stepper -> Replay.Stepper.Stepper
        looked function jobs frames stepper =
            if frames == 0 || (Replay.Stepper.foundCalls stepper |> Maybe.map .isDone |> Maybe.withDefault False) then
                stepper

            else
                looked
                    function
                    jobs
                    (frames - 1)
                    (Replay.Stepper.step { search = Just (search_ function jobs), call = Nothing } stepper)

        updates : List Replay.Stepper.Job
        updates =
            List.reverse session |> List.map (\entry -> { entry = entry, root = Replay.Types.UpdateRoot })
    in
    Test.describe "looks for calls in msgs"
        [ Test.test "in the drawing after one"
            (\_ ->
                looked
                    "Calculator.view"
                    (List.take 1 updates |> List.map (\{ entry } -> { entry = entry, root = Replay.Types.DrawRoot 0 }))
                    1000
                    Replay.Stepper.empty
                    |> Replay.Stepper.foundCalls
                    |> Maybe.map (\{ calls } -> List.length calls)
                    |> Expect.equal (Just 1)
            )
        , Test.test "in each one's update, and a call that was found can be stepped into"
            (\_ ->
                let
                    stepper : Replay.Stepper.Stepper
                    stepper =
                        looked "Main.updateHelp" updates 3000 Replay.Stepper.empty
                in
                case Replay.Stepper.foundCalls stepper |> Maybe.map .calls of
                    Just (first :: second :: rest) ->
                        Replay.Stepper.step
                            { search = Just (search_ "Main.updateHelp" updates)
                            , call = Just { entry = second.job.entry, start = Replay.Types.AtFoundCall 1, places = [] }
                            }
                            stepper
                            |> Replay.Stepper.current
                            |> Maybe.map
                                (\level ->
                                    ( Replay.Stepper.functionName level.call
                                    , List.length rest + 2
                                    , first.job.entry.number > second.job.entry.number
                                    )
                                )
                            |> Expect.equal (Just ( "Main.updateHelp", List.length session, True ))

                    _ ->
                        Expect.fail "too few found"
            )
        , Test.test "a function that isn't in the program"
            (\_ ->
                looked "Main.notThere" updates 10 Replay.Stepper.empty
                    |> Replay.Stepper.foundCalls
                    |> Maybe.andThen .problem
                    |> Expect.equal (Just "The running program has no Main.notThere.")
            )
        ]


realMsgs : Test
realMsgs =
    Test.describe "real msgs"
        [ Test.test "the interpreter gets the Model that the program got"
            (\_ ->
                List.foldl
                    (\entry ( stepper, found ) ->
                        let
                            after : Replay.Stepper.Stepper
                            after =
                                -- A new msg starts it over.
                                finish 1000 entry (stepInto entry stepper)
                        in
                        ( after, ( Inspect.preview entry.msg, differences after ) :: found )
                    )
                    ( Replay.Stepper.empty, [] )
                    session
                    |> Tuple.second
                    |> List.filter (\( _, found ) -> found /= Just [])
                    |> Expect.equal []
            )
        , Test.test "the drawing isn't gone through step by step to find what a click is on"
            (\_ ->
                List.filterMap
                    (\entry ->
                        finish 1000 entry (stepInto entry Replay.Stepper.empty)
                            |> Replay.Stepper.current
                            |> Maybe.map (\level -> ( Inspect.preview entry.msg, level.machine.steps ))
                    )
                    session
                    |> List.filter (\( _, steps ) -> steps > 200000)
                    |> Expect.equal []
            )
        , Test.test "a Model that isn't what the program got is found"
            (\_ ->
                case session of
                    first :: _ ->
                        finish 1000 { first | after = first.before } (stepInto first Replay.Stepper.empty)
                            |> differences
                            |> Maybe.map List.isEmpty
                            |> Expect.equal (Just False)

                    [] ->
                        Expect.fail "no msgs"
            )
        , Test.test "the call is looked at from inside: the values in it, and the calls it does"
            (\_ ->
                case session of
                    first :: _ ->
                        case finish 1000 first (stepInto first Replay.Stepper.empty) |> Replay.Stepper.current of
                            Just level ->
                                Dict.values level.machine.opened.calls
                                    |> List.map Replay.Stepper.functionName
                                    |> List.member "Main.updateHelp"
                                    |> Expect.equal True

                            Nothing ->
                                Expect.fail "nothing opened"

                    [] ->
                        Expect.fail "no msgs"
            )
        , Test.test "a call can be stepped into before the one around it is done, which then goes on"
            (\_ ->
                case List.reverse session of
                    last :: _ ->
                        let
                            stepAt : List Replay.Types.Place -> Replay.Stepper.Stepper -> Replay.Stepper.Stepper
                            stepAt places =
                                Replay.Stepper.step
                                    { search = Nothing
                                    , call =
                                        Just
                                            { entry = last
                                            , start = Replay.Types.AtRoot Replay.Types.UpdateRoot
                                            , places = places
                                            }
                                    }

                            started : Replay.Stepper.Stepper
                            started =
                                stepAt [] Replay.Stepper.empty |> stepAt []

                            updateHelp : List Replay.Types.Place
                            updateHelp =
                                Replay.Stepper.current started
                                    |> Maybe.map (\level -> Dict.toList level.machine.opened.calls)
                                    |> Maybe.withDefault []
                                    |> List.filter
                                        (\( _, call ) -> Replay.Stepper.functionName call == "Main.updateHelp")
                                    |> List.map (\( key, _ ) -> Replay.Types.CallAt key)

                            inside : Replay.Stepper.Stepper
                            inside =
                                stepAt updateHelp started
                        in
                        ( Replay.Stepper.levels inside
                            |> List.map (\level -> ( Replay.Stepper.functionName level.call, isRunning level ))
                        , finish 1000 last (stepAt [] inside) |> differences
                        )
                            |> Expect.equal ( [ ( "Main.updateModel", True ), ( "Main.updateHelp", True ) ], Just [] )

                    [] ->
                        Expect.fail "no msgs"
            )
        ]


isRunning : Replay.Stepper.Level -> Bool
isRunning level =
    case level.machine.status of
        Interpreter.Machine.Running _ ->
            True

        Interpreter.Machine.Finished _ ->
            False

        Interpreter.Machine.Stuck _ ->
            False


suite : Test
suite =
    Test.describe "Interpreter" [ programs, unavailable, steppingIn, clicking, search, searchingMsgs, realMsgs ]
