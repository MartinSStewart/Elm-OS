module EditorTest exposing (suite)

{-| The text editor's files: saving, loading and deleting them, and that nothing that takes the
text's place loses changes without asking.
-}

import App
import Bytes
import Editor
import Editor.Types
import Expect
import FilePicker
import FilePicker.Types
import Keyboard
import LargeData
import Syncthing
import Test exposing (Test)
import TestEvent
import TextInput
import TextInputMultiline
import Ui
import UiId


{-| The name box says `name` and the text box holds `text`.
-}
boxes : String -> String -> App.Event Editor.Types.UiId
boxes name text =
    let
        ui =
            Ui.init
                |> Ui.insertElement (UiId.Editor Editor.Types.NameInput) (Ui.TextInputState (TextInput.withText name))
                |> Ui.insertElement
                    (UiId.Editor Editor.Types.Input)
                    (Ui.TextInputMultilineState (TextInputMultiline.withText text))

        event : App.Event Editor.Types.UiId
        event =
            TestEvent.event
    in
    { event | uiState = ui.uiState }


click : Editor.Types.UiId -> String -> String -> Editor.Model -> ( Editor.Model, Editor.OutMsg )
click id name text model =
    Editor.onClick (boxes name text) id model


{-| The files kept, as names and texts.
-}
files : Editor.Model -> List ( String, String )
files model =
    List.map
        (\file ->
            let
                (Editor.Types.FileName name) =
                    file.name
            in
            ( name, file.text )
        )
        model.files


{-| What is put in the text box, if anything is.
-}
shownText : Editor.OutMsg -> Maybe String
shownText outMsg =
    case outMsg of
        Editor.Show shown ->
            shown.text

        Editor.NoOutMsg ->
            Nothing

        Editor.Focus _ ->
            Nothing

        Editor.FocusName ->
            Nothing

        Editor.ShowRow _ ->
            Nothing

        Editor.KeyUsed ->
            Nothing


{-| Two saved files, "a" holding "one" and "b" holding "two", with "b" in the text box.
-}
two : () -> Editor.Model
two () =
    Editor.init
        |> click Editor.Types.SaveButton "a" "one"
        |> Tuple.first
        |> click Editor.Types.SaveButton "b" "two"
        |> Tuple.first


ctrl : String -> String -> String -> Editor.Model -> ( Editor.Model, Editor.OutMsg )
ctrl key name text model =
    let
        event : App.Event Editor.Types.UiId
        event =
            boxes name text
    in
    Editor.onKey
        { event | ctrl = True, focus = Just Editor.Types.Input }
        { key = Keyboard.Character key, repeat = False }
        model


suite : Test
suite =
    Test.describe "Text editor files"
        [ Test.test "Save keeps the text under the name, the last saved first"
            (\_ ->
                files (two ())
                    |> Expect.equal [ ( "b", "two" ), ( "a", "one" ) ]
            )
        , Test.test "Ctrl+S saves the open file again"
            (\_ ->
                two ()
                    |> ctrl "s" "b" "two and a half"
                    |> Tuple.first
                    |> files
                    |> Expect.equal [ ( "b", "two and a half" ), ( "a", "one" ) ]
            )
        , Test.test "Load puts a saved text in the box"
            (\_ ->
                two ()
                    |> click (Editor.Types.FileButton (Editor.Types.FileName "a")) "b" "two"
                    |> Tuple.second
                    |> shownText
                    |> Expect.equal (Just "one")
            )
        , Test.test "Load asks first when there are changes"
            (\_ ->
                two ()
                    |> click (Editor.Types.FileButton (Editor.Types.FileName "a")) "b" "changed"
                    |> Tuple.second
                    |> shownText
                    |> Expect.equal Nothing
            )
        , Test.test "Saving at that question saves, then loads"
            (\_ ->
                let
                    ( model, outMsg ) =
                        two ()
                            |> click (Editor.Types.FileButton (Editor.Types.FileName "a")) "b" "changed"
                            |> Tuple.first
                            |> click Editor.Types.SaveChangesButton "b" "changed"
                in
                ( files model, shownText outMsg )
                    |> Expect.equal ( [ ( "b", "changed" ), ( "a", "one" ) ], Just "one" )
            )
        , Test.test "Don't save at that question loses the changes"
            (\_ ->
                let
                    ( model, outMsg ) =
                        two ()
                            |> click Editor.Types.NewButton "b" "changed"
                            |> Tuple.first
                            |> click Editor.Types.DiscardButton "b" "changed"
                in
                ( files model, shownText outMsg )
                    |> Expect.equal ( [ ( "b", "two" ), ( "a", "one" ) ], Just "" )
            )
        , Test.test "Saving under another file's name asks before replacing it"
            (\_ ->
                let
                    ( asked, _ ) =
                        click Editor.Types.SaveButton "a" "two" (two ())

                    ( replaced, _ ) =
                        click Editor.Types.ReplaceButton "a" "two" asked
                in
                ( files asked, files replaced )
                    |> Expect.equal ( [ ( "b", "two" ), ( "a", "one" ) ], [ ( "a", "two" ), ( "b", "two" ) ] )
            )
        , Test.test "Save with no name asks for one, and Enter there with none makes one up"
            (\_ ->
                let
                    ( asked, outMsg ) =
                        click Editor.Types.SaveButton "" "text" Editor.init

                    event : App.Event Editor.Types.UiId
                    event =
                        boxes "" "text"

                    ( saved, _ ) =
                        Editor.onKey
                            { event | focus = Just Editor.Types.NameInput }
                            { key = Keyboard.Enter, repeat = False }
                            asked
                in
                ( outMsg, files asked, files saved )
                    |> Expect.equal ( Editor.FocusName, [], [ ( "Text 1", "text" ) ] )
            )
        , Test.test "Delete takes two presses, and leaves the open text unsaved"
            (\_ ->
                let
                    delete : Editor.Types.UiId
                    delete =
                        Editor.Types.DeleteButton (Editor.Types.FileName "b")

                    ( once, _ ) =
                        click delete "b" "two" (two ())

                    ( twice, _ ) =
                        click delete "b" "two" once

                    -- Unsaved, so New asks.
                    ( _, outMsg ) =
                        click Editor.Types.NewButton "b" "two" twice
                in
                ( files once, files twice, shownText outMsg )
                    |> Expect.equal ( [ ( "b", "two" ), ( "a", "one" ) ], [ ( "a", "one" ) ], Nothing )
            )
        , Test.test "A file from Syncthing doesn't take the place of unsaved changes"
            (\_ ->
                two ()
                    |> Editor.openText { name = "notes.txt", text = "synced" } "changed"
                    |> Tuple.second
                    |> shownText
                    |> Expect.equal Nothing
            )
        , Test.test "A file from Syncthing shows when there is nothing to lose"
            (\_ ->
                two ()
                    |> Editor.openText { name = "notes.txt", text = "synced" } "two"
                    |> Tuple.second
                    |> shownText
                    |> Expect.equal (Just "synced")
            )
        , Test.test "A saved text can be picked as a file, for an app to send"
            (\_ ->
                let
                    sources : FilePicker.Sources
                    sources =
                        { media = []
                        , paintings = []
                        , vectorDrawings = []
                        , songs = []
                        , textFiles = (two ()).files
                        , syncthing = Syncthing.init
                        }

                    ( _, picked ) =
                        FilePicker.open UiId.AtChatApp FilePicker.init
                            |> FilePicker.click (FilePicker.Types.TabButton FilePicker.Types.TextFiles) sources
                            |> Tuple.first
                            |> FilePicker.click (FilePicker.Types.ChooseButton "editor/a") sources
                in
                picked
                    |> Maybe.map
                        (\( _, chosen ) -> ( chosen.name, chosen.mimeType, Bytes.width (LargeData.get chosen.bytes) ))
                    |> Expect.equal (Just ( "a.txt", "text/plain", 3 ))
            )
        ]
