module CodeUndoTest exposing (suite)

import App
import Code
import Code.Module
import Code.Types
import CodeEditor
import Expect
import Git.CommitHash
import Keyboard
import SeqDict
import Test exposing (Test)
import TestEvent
import TypeCheck
import Ui
import UiId exposing (UiId)


{-| Renames and moves undone in every module they changed.
-}
suite : Test
suite =
    Test.describe "Undoing changes to several modules"
        [ Test.test "a rename is undone in every module, from the one it was made in"
            (\() -> start |> rename "f" "g" |> undo |> texts |> Expect.equal original)
        , Test.test "and from another module it changed"
            (\() -> start |> rename "f" "g" |> open "B" |> undo |> texts |> Expect.equal original)
        , Test.test "and breaks no lines that the longer name had broken"
            (\() ->
                let
                    long : String
                    long =
                        "module B exposing (b)\n\nimport A\n\n\nb : List Int\nb =\n    [ A.f, A.f, A.f ]\n"
                in
                start
                    |> open "B"
                    |> edit (always long)
                    |> open "A"
                    |> rename "f" ("g" ++ String.repeat 60 "o")
                    |> undo
                    |> texts
                    |> Expect.equal [ ( "A", a ), ( "B", long ), ( "C", c ) ]
            )
        , Test.test "and is made again by redo"
            (\() ->
                let
                    renamed : Opened
                    renamed =
                        start |> rename "f" "g"
                in
                renamed |> undo |> redo |> texts |> Expect.equal (texts renamed)
            )
        , Test.test "undone in one module, it is redone from another"
            (\() ->
                let
                    renamed : Opened
                    renamed =
                        start |> rename "f" "g"
                in
                renamed |> undo |> open "B" |> redo |> texts |> Expect.equal (texts renamed)
            )
        , Test.test "edits made since stay, and new code that uses the new name follows"
            (\() ->
                start
                    |> rename "f" "g"
                    |> open "B"
                    |> edit (\text -> String.replace "A.g + 1" "A.g + 2 + A.g" text ++ "\n\nc : Int\nc =\n    A.g\n")
                    |> open "A"
                    |> undo
                    |> texts
                    |> Expect.equal
                        [ ( "A", a )
                        , ( "B"
                          , "module B exposing (b)\n\nimport A\n\n\nb : Int\nb =\n    A.f + 2 + A.f\n\n\nc : Int\nc =\n    A.f\n"
                          )
                        , ( "C", c )
                        ]
            )
        , Test.test "and an edit made since in another module can still be undone"
            (\() ->
                start
                    |> rename "f" "g"
                    |> open "B"
                    |> edit (\text -> String.replace "+ 1" "+ 200" text)
                    |> open "A"
                    |> undo
                    |> open "B"
                    |> undo
                    |> texts
                    |> Expect.equal original
            )
        , Test.test "a module's own edits are undone after going to another module and back"
            (\() ->
                start
                    |> edit (String.replace "    1" "    100")
                    |> open "B"
                    |> open "A"
                    |> undo
                    |> texts
                    |> Expect.equal original
            )
        , Test.test "a move is undone in every module"
            (\() ->
                let
                    moved : Opened
                    moved =
                        start |> move "f" "C"
                in
                ( texts moved == original, moved |> open "B" |> undo |> texts )
                    |> Expect.equal ( False, original )
            )
        , Test.test "a move to a new module is undone, and the module goes"
            (\() ->
                let
                    moved : Opened
                    moved =
                        start |> move "f" "New"
                in
                ( List.map Tuple.first (texts moved), moved |> undo |> texts )
                    |> Expect.equal ( [ "A", "B", "C", "New" ], original )
            )
        , Test.test "undoing a move keeps edits elsewhere"
            (\() ->
                start
                    |> move "f" "C"
                    |> open "B"
                    |> edit (\text -> text ++ "\n\nd : Int\nd =\n    4\n")
                    |> open "A"
                    |> undo
                    |> texts
                    |> Expect.equal [ ( "A", a ), ( "B", b ++ "\n\nd : Int\nd =\n    4\n" ), ( "C", c ) ]
            )
        , Test.test "but asks first when what moved has changed"
            (\() ->
                let
                    asked : Opened
                    asked =
                        start
                            |> move "f" "C"
                            |> open "C"
                            |> edit (String.replace "    1" "    100")
                            |> open "A"
                            |> undo
                in
                ( List.map (String.contains "100") (List.map Tuple.second (texts asked))
                , message asked
                , asked |> undo |> texts
                )
                    |> Expect.equal
                        ( [ False, False, True ]
                        , "Undoing moving f to C would lose what changed in the same place since, in C. Ctrl+Z again undoes it anyway."
                        , original
                        )
            )
        , Test.test "a name that is renamed again since is undone in order"
            (\() ->
                let
                    twice : Opened
                    twice =
                        start |> rename "f" "g" |> rename "g" "k"
                in
                ( twice |> undo |> texts |> List.map (\( _, text ) -> String.contains "g :" text)
                , twice |> undo |> undo |> texts
                )
                    |> Expect.equal ( [ True, False, False ], original )
            )
        ]


type alias Opened =
    { code : Code.Model, ui : Ui.Model UiId }


a : String
a =
    "module A exposing (f, h)\n\n\nf : Int\nf =\n    1\n\n\nh : Int\nh =\n    f + 1\n"


b : String
b =
    "module B exposing (b)\n\nimport A\n\n\nb : Int\nb =\n    A.f + 1\n"


c : String
c =
    "module C exposing (d)\n\n\nd : Int\nd =\n    3\n"


original : List ( String, String )
original =
    [ ( "A", a ), ( "B", b ), ( "C", c ) ]


start : Opened
start =
    let
        init : Code.Model
        init =
            Code.init
    in
    open
        "A"
        { code =
            { init
                | head =
                    { commit = Git.CommitHash.none
                    , branch = "main"
                    , files = Code.Module.fromTexts SeqDict.empty (SeqDict.fromList original)
                    }
            }
        , ui = Ui.init
        }


{-| Every module's text, the open one's as its text box has it.
-}
texts : Opened -> List ( String, String )
texts app =
    List.filterMap
        (\name ->
            (if app.code.module_ == Just name then
                Just (CodeEditor.text (editorOf app))

             else
                Code.moduleText name app.code
            )
                |> Maybe.map (Tuple.pair name)
        )
        [ "A", "B", "C", "New" ]


editorOf : Opened -> CodeEditor.Model
editorOf app =
    Ui.getCodeEditor (UiId.Code Code.Types.Input) app.ui


withEditor : (CodeEditor.Model -> CodeEditor.Model) -> Opened -> Opened
withEditor change app =
    { app | ui = Ui.insertElement (UiId.Code Code.Types.Input) (Ui.CodeEditorState (change (editorOf app))) app.ui }


edit : (String -> String) -> Opened -> Opened
edit change app =
    withEditor (\editor -> CodeEditor.replaceDifferences (change (CodeEditor.text editor)) editor) app


undo : Opened -> Opened
undo =
    ctrl "z"


redo : Opened -> Opened
redo =
    ctrl "y"


{-| A key with Ctrl in the code: the Code app's, or else the text box's, as Main does it.
-}
ctrl : String -> Opened -> Opened
ctrl letter app =
    let
        ( code, outMsg ) =
            Code.onKey
                TypeCheck.emptyCache
                { event | ctrl = True, focus = Just Code.Types.Input, uiState = app.ui.uiState }
                { key = Keyboard.Character letter, repeat = False }
                app.code

        event : App.Event Code.Types.UiId
        event =
            TestEvent.event
    in
    case outMsg of
        Code.NoOutMsg ->
            withEditor
                (\editor ->
                    CodeEditor.keyMsg (Code.style event.size code) True False (Keyboard.Character letter) editor
                        |> Tuple.first
                )
                { app | code = code }

        _ ->
            after app ( code, outMsg )


rename : String -> String -> Opened -> Opened
rename name newName app =
    typed name Code.Types.Renaming Code.Types.RenameInput newName app


move : String -> String -> Opened -> Opened
move name target app =
    typed name (Code.Types.ChoosingModule 0 []) Code.Types.MoveTargetInput target app


{-| The Alt+Enter menu for `name` at `step`, with `text` typed in its box, and Enter.
-}
typed : String -> Code.Types.ActionsStep -> Code.Types.UiId -> String -> Opened -> Opened
typed name step input text app =
    let
        code : Code.Model
        code =
            app.code

        ui : Ui.Model UiId
        ui =
            Ui.insertElement (UiId.Code input)
                (Ui.TextInputState
                    { current = { text = text, cursorPosition = 0, cursorSize = 0 }
                    , undoHistory = []
                    , redoHistory = []
                    , lastClick = Nothing
                    }
                )
                app.ui

        event : App.Event Code.Types.UiId
        event =
            TestEvent.event
    in
    Code.onKey TypeCheck.emptyCache
        { event | focus = Just input, uiState = ui.uiState }
        { key = Keyboard.Enter, repeat = False }
        { code
            | actions =
                Just
                    { module_ = Maybe.withDefault "" code.module_
                    , declaration = name
                    , unannotated = False
                    , step = step
                    }
        }
        |> after { app | ui = ui }


message : Opened -> String
message app =
    case Maybe.map .step app.code.actions of
        Just (Code.Types.ActionMessage _ text) ->
            text

        _ ->
            ""


open : String -> Opened -> Opened
open name app =
    let
        event : App.Event Code.Types.UiId
        event =
            TestEvent.event
    in
    Code.onClick [] TypeCheck.emptyCache { event | uiState = app.ui.uiState } (Code.Types.ModuleButton name) app.code
        |> after app


after : Opened -> ( Code.Model, Code.OutMsg ) -> Opened
after app ( code, outMsg ) =
    case outMsg of
        Code.Changed ui _ ->
            { code = code, ui = ui }

        Code.NoOutMsg ->
            { app | code = code }

        Code.KeyUsed ->
            { app | code = code }

        Code.FindCalls _ ->
            { app | code = code }
