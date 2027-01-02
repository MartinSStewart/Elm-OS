module CodeNewAppTest exposing (codeApp, names, suite)

import Code
import Code.NewApp
import Code.Types
import CodeEditor
import Coord
import Expect
import Formatter
import Keyboard
import SeqDict
import SourceCode
import Test exposing (Test)
import TestEvent
import TextInput
import TypeCheck
import Ui
import UiId exposing (UiId)


textOf : String -> String
textOf name =
    SeqDict.get name SourceCode.sourceCode |> Maybe.withDefault ""


create : String -> Result String Code.NewApp.NewApp
create =
    Code.NewApp.create
        { main = textOf "Main"
        , uiId = textOf "UiId"
        , moduleNames = SeqDict.keys SourceCode.sourceCode ++ [ "Dict" ]
        , changedHere = []
        }


{-| The text of a module of a new app.
-}
made : String -> Result String Code.NewApp.NewApp -> String
made name result =
    case result of
        Ok app ->
            List.filter (\( module_, _ ) -> module_ == name) app.modules
                |> List.head
                |> Maybe.map Tuple.second
                |> Maybe.withDefault ""

        Err problem ->
            problem


{-| Elm OS's own Main and UiId, with an app added. `make test-new-app` compiles the result.
-}
suite : Test
suite =
    let
        stopWatch : Result String Code.NewApp.NewApp
        stopWatch =
            create "Stop watch"

        -- How many lines a module gained, where the rest of it must be as it was.
        added : String -> String -> String -> { added : Int, lost : Int }
        added before after name =
            let
                go : List String -> List String -> Int -> { added : Int, lost : Int }
                go old new count =
                    case ( old, new ) of
                        ( o :: olds, n :: news ) ->
                            if o == n then
                                go olds news count

                            else
                                go old news (count + 1)

                        _ ->
                            { added = count + List.length new, lost = List.length old }
            in
            if after == "" then
                { added = 0, lost = String.length name }

            else
                go (String.lines before) (String.lines after) 0
    in
    Test.describe "A new app"
        [ Test.test "is two modules, and changes Main and UiId"
            (\_ ->
                Result.map (\app -> ( app.module_, List.map Tuple.first app.modules )) stopWatch
                    |> Expect.equal (Ok ( "StopWatch", [ "StopWatch", "StopWatch.Types", "Main", "UiId" ] ))
            )
        , Test.test "only adds lines to Main"
            (\_ -> (added (textOf "Main") (made "Main" stopWatch) "Main").lost |> Expect.equal 0)
        , Test.test "only adds an import and two variants to UiId"
            (\_ -> added (textOf "UiId") (made "UiId" stopWatch) "UiId" |> Expect.equal { added = 3, lost = 0 })
        , Test.test "is formatted"
            (\_ ->
                List.map (\name -> Formatter.format (made name stopWatch)) [ "StopWatch", "StopWatch.Types" ]
                    |> Expect.equal [ Just (made "StopWatch" stopWatch), Just (made "StopWatch.Types" stopWatch) ]
            )
        , Test.test "can be made after another"
            (\_ ->
                Code.NewApp.create
                    { main = made "Main" stopWatch
                    , uiId = made "UiId" stopWatch
                    , moduleNames = SeqDict.keys SourceCode.sourceCode ++ [ "StopWatch", "StopWatch.Types" ]
                    , changedHere = []
                    }
                    "Dice"
                    |> made "UiId"
                    |> Expect.all
                        [ \text ->
                            String.contains "    | StopWatch StopWatch.Types.UiId\n    | Dice Dice.Types.UiId\n" text
                                |> Expect.equal True
                        , \text -> String.contains "    | StopWatchApp\n    | DiceApp\n" text |> Expect.equal True
                        ]
            )
        ]


names : Test
names =
    let
        refused : String -> String -> Test
        refused name why =
            Test.test ("refuses \"" ++ name ++ "\"")
                (\_ ->
                    case create name of
                        Ok app ->
                            Expect.fail ("Made " ++ app.module_)

                        Err problem ->
                            if String.contains why problem then
                                Expect.pass

                            else
                                Expect.fail problem
                )

        moduleOf : String -> Result String String
        moduleOf name =
            Result.map .module_ (create name)
    in
    Test.describe "A new app's name"
        [ Test.test
            "gives its module's"
            (\_ ->
                List.map moduleOf [ " dice ", "to-do list", "StopWatch" ]
                    |> Expect.equal [ Ok "Dice", Ok "ToDoList", Ok "StopWatch" ]
            )
        , refused "" "Type the app's name"
        , refused "2048" "start with a letter"
        , refused "Rock & roll" "letters A to Z"
        , refused "Port" "word of Elm's own"
        , refused "A name that is longer than fits in the title" "at most 30"

        -- A module, one in other letters, only the start of others' names, and a package's.
        , refused "Calculator" "a module called Calculator"
        , refused "Tic tac toe" "a module called TicTacToe"
        , refused "Evergreen" "a module called Evergreen."
        , refused "Dict" "a module called Dict"

        -- What else has the names it would use.
        , refused "Mute button" "UiId has a variant called MuteButton"
        , refused "Displays" "Main's Model has a field called displays"
        , refused "Lazy" "UiId has a variant called Lazy"
        , refused "View" "Main has a function called view"
        ]


{-| The Code app's New app button.
-}
codeApp : Test
codeApp =
    let
        click : Code.Types.UiId -> ( Code.Model, Ui.Model UiId ) -> ( Code.Model, Ui.Model UiId )
        click id ( model, uiState ) =
            Code.onClick [] TypeCheck.emptyCache (event uiState) id model |> after uiState

        event uiState =
            let
                sized =
                    TestEvent.sized (Coord.xy 900 700)
            in
            { sized | uiState = uiState.uiState, focus = Maybe.andThen codeId uiState.focus }

        after : Ui.Model UiId -> ( Code.Model, Code.OutMsg ) -> ( Code.Model, Ui.Model UiId )
        after uiState ( model, outMsg ) =
            case outMsg of
                Code.Changed changed _ ->
                    ( model, changed )

                Code.NoOutMsg ->
                    ( model, uiState )

                Code.KeyUsed ->
                    ( model, uiState )

                Code.FindCalls _ ->
                    ( model, uiState )

        enter : ( Code.Model, Ui.Model UiId ) -> ( Code.Model, Ui.Model UiId )
        enter ( model, uiState ) =
            Code.onKey TypeCheck.emptyCache (event uiState) { key = Keyboard.Enter, repeat = False } model
                |> after uiState

        named : String -> ( Code.Model, Ui.Model UiId )
        named name =
            ( Code.init, Ui.init )
                |> click Code.Types.NewAppButton
                |> Tuple.mapSecond
                    (Ui.insertElement
                        (UiId.Code Code.Types.NewAppInput)
                        (Ui.TextInputState (TextInput.paste name TextInput.init))
                    )
    in
    Test.describe "The Code app's New app button"
        [ Test.test "saves the new and changed modules, and shows the app's"
            (\_ ->
                let
                    ( model, uiState ) =
                        named "Dice" |> click Code.Types.NewAppCreateButton
                in
                ( SeqDict.keys model.saved |> List.sort
                , model.module_
                , CodeEditor.text (Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState) == made "Dice" (create "Dice")
                )
                    |> Expect.equal ( [ "Dice", "Dice.Types", "Main", "UiId" ], Just "Dice", True )
            )
        , Test.test "Enter in the box makes it too"
            (\_ -> (named "Dice" |> enter |> Tuple.first).module_ |> Expect.equal (Just "Dice"))
        , Test.test "a name that's taken changes nothing, and says why"
            (\_ ->
                let
                    model : Code.Model
                    model =
                        named "Calculator" |> enter |> Tuple.first
                in
                ( SeqDict.keys model.saved, Maybe.map (\newApp -> newApp.problem /= Nothing) model.newApp )
                    |> Expect.equal ( [], Just True )
            )
        , Test.test "local changes to Main are named when it can't be wired up"
            (\_ ->
                let
                    problem : List String -> String
                    problem changedHere =
                        case
                            Code.NewApp.create
                                { main = String.replace "elementChanged" "elementWasChanged" (textOf "Main")
                                , uiId = textOf "UiId"
                                , moduleNames = SeqDict.keys SourceCode.sourceCode
                                , changedHere = changedHere
                                }
                                "Dice"
                        of
                            Ok _ ->
                                ""

                            Err text ->
                                text
                in
                ( String.contains "`elementChanged` in Main" (problem [])
                , String.contains "local changes" (problem [])
                , String.contains "local changes to Main," (problem [ "Drawings", "Main" ])
                )
                    |> Expect.equal ( True, False, True )
            )
        ]


codeId : UiId -> Maybe Code.Types.UiId
codeId id =
    case id of
        UiId.Code codeUiId ->
            Just codeUiId

        _ ->
            Nothing
