module Editor exposing (KeysGoTo(..), Model, OutMsg(..), Question, audio, init, nameStyle, onAppClose, onAppOpen, onClick, onKey, onSlide, onTextInput, openText, view, windowSizes)

{-| The text editor: a title, the text (or a preview of it, formatted), and where the cursor is. The
text stays when the window closes and when Elm OS restarts.

Save keeps the text as a file under the name in the name box, and Load lists the files kept, to
open or delete one. Elm OS has no folders of files, so they are in the editor's Model, as Paint's
pictures are in Paint's. New, Load and a file from Syncthing take the text's place, so when it
has changes that aren't saved, a question above it asks first. Ctrl+S saves (with Shift, under
another name), Ctrl+L loads and Ctrl+N starts a new text. Their letters are underlined on the
buttons.

The text shows its formatting as it is typed (Rich), or just as typed (Plain).

-}

import App
import AtChat
import Color
import Coord exposing (Coord)
import Editor.Types
import Keyboard
import Layout
import Nonempty exposing (Nonempty(..))
import Quantity exposing (Quantity)
import Sprite
import TextInput
import TextInputMultiline
import Ui
import UiId exposing (UiId)
import Units


{-| The text itself lives in its text box's state (Ui), as the name box's does.
-}
type alias Model =
    { preview : Bool
    , formatting : Editor.Types.Formatting
    , -- The files kept with Save, the last saved first.
      files : List Editor.Types.TextFile
    , -- The file the text is, if it was loaded from one or saved as one.
      file : Maybe Editor.Types.FileName
    , -- The text as it was last saved or loaded, to tell whether it has changed since.
      savedText : String
    , -- The saved files show in the text's place, with this row highlighted.
      list : Maybe Int
    , question : Maybe Question
    , -- The file whose Delete button was pressed once: pressing it again deletes it.
      deleting : Maybe Editor.Types.FileName
    }


{-| What is asked above the text before going on. `Maybe Replacement` is what was asked for
before the text had to be saved, done once it is.
-}
type Question
    = -- The text has changes that aren't saved, and this would take its place.
      SaveChanges Replacement
    | -- Another file has the name in the name box.
      ReplaceFile Editor.Types.FileName (Maybe Replacement)
    | -- Save was pressed with no name typed, or to save under another.
      NameWanted (Maybe Replacement)


{-| Something that takes the text's place.
-}
type Replacement
    = EmptyText
    | SavedText Editor.Types.FileName
    | -- A file from somewhere else (Syncthing), which isn't one of the editor's.
      OtherText { name : String, text : String }


init : Model
init =
    { preview = False
    , formatting = Editor.Types.Rich
    , files = []
    , file = Nothing
    , savedText = ""
    , list = Nothing
    , question = Nothing
    , deleting = Nothing
    }


windowSizes : Nonempty Layout.Size
windowSizes =
    Nonempty Layout.HalfScreen [ Layout.QuarterScreen ]


{-| The box for the name to save under (Main reads it to handle the mouse).
-}
nameStyle : TextInput.Style
nameStyle =
    { font = Sprite.Sans Sprite.Regular, fontSize = Sprite.Small, width = Units.ui 160, masked = False }


nameId : UiId
nameId =
    UiId.Editor Editor.Types.NameInput


inputId : UiId
inputId =
    UiId.Editor Editor.Types.Input


{-| The text box: as big as the editor's window lets it be, less `taken` UI pixels for a
question above it. With `Rich`, bold, headings, code and so on show as they are typed, written as
in at-chat.
-}
input : Coord Units.UiPixels -> Int -> Editor.Types.Formatting -> String -> Ui.RichTextInput UiId
input windowSize taken formatting text =
    let
        ( windowWidth, windowHeight ) =
            Coord.toTuple windowSize

        lines : Int
        lines =
            textLines (windowHeight - taken)
    in
    { id = inputId
    , width = Units.ui (windowWidth - 16)
    , fontSize = App.bodySize
    , minLines = lines
    , maxLines = lines
    , placeholder =
        case formatting of
            Editor.Types.Plain ->
                "Type here"

            Editor.Types.Rich ->
                "# Heading, *bold*, _italic_, __underline__, ~~crossed out~~, `code`, > quote"
    , segments =
        case formatting of
            Editor.Types.Plain ->
                plainSegments text

            Editor.Types.Rich ->
                AtChat.documentSegments text
    }


plainSegments : String -> List TextInputMultiline.Segment
plainSegments text =
    [ { text = text
      , shown = Nothing
      , font = App.sans
      , color = Color.textColor
      , background = Nothing
      , decorations = []
      }
    ]


{-| How many lines of text fit in a window this tall.
-}
textLines : Int -> Int
textLines windowHeight =
    max 1 ((windowHeight - chrome) // Quantity.unwrap (Sprite.lineHeight App.bodySize))


{-| The editor window's height besides its lines of text: the pad, the title, the
status line, the gap between them and the text box's own pad.
-}
chrome : Int
chrome =
    (2 * 8)
        + Quantity.unwrap (Sprite.lineHeight App.headingSize)
        + Quantity.unwrap (Sprite.lineHeight App.bodySize)
        + (2 * 6)
        + (2 * 4)


{-| The space between the title, the question, the text and the status line.
-}
gap : Int
gap =
    6


{-| The window, in a window this big, with the text box's state.
-}
view : Coord Units.UiPixels -> TextInputMultiline.Model -> Model -> Ui.Element UiId
view windowSize textInput model =
    let
        state =
            textInput.input.current

        question : Maybe (Ui.Element UiId)
        question =
            Maybe.map questionRow model.question

        box : Ui.RichTextInput UiId
        box =
            input
                windowSize
                (case question of
                    Just row ->
                        Coord.yRaw (Ui.size row) + gap

                    Nothing ->
                        0
                )
                model.formatting
                state.text

        width : Int
        width =
            Quantity.unwrap box.width
    in
    Ui.elWithId
        (UiId.Editor Editor.Types.AroundText)
        { pad = Ui.padXY 8 8, style = Ui.NoBorderOrFill }
        (Ui.columnFromTop
            gap
            ((\_ -> titleRow width model)
                :: (case question of
                        Just row ->
                            [ \_ -> row ]

                        Nothing ->
                            []
                   )
                ++ [ \_ ->
                        case model.list of
                            Just highlighted ->
                                filesView (Ui.size (Ui.richTextInput box)) highlighted model

                            Nothing ->
                                if showsPreview model then
                                    previewView (Ui.size (Ui.richTextInput box)) state.text

                                else
                                    Ui.richTextInput box
                   , -- The window is seldom a whole number of lines tall: what's left over goes here.
                     Ui.el2 { pad = Ui.noPadding, style = Ui.NoBorderOrFill }
                        (\_ -> statusRow box.width state model)
                   ]
            )
            { width = Just width, height = Just (Coord.yRaw windowSize - 2 * 8) }
        )


titleRow : Int -> Model -> Ui.Element UiId
titleRow width model =
    -- The file's controls are on the left, so nothing there moves when Preview comes and goes.
    Ui.leftAndRight (Units.ui width)
        (Ui.row 16
            [ App.heading "Text editor"
            , Ui.row 4
                [ Ui.text "Name"
                , Ui.textInput { id = nameId, style = nameStyle, isValid = True }
                , Ui.button
                    { id = UiId.Editor Editor.Types.SaveButton, pad = Ui.padXY 8 0 }
                    (App.hotkeyLabel "" "S" "ave")
                , Ui.checkbox
                    { id = UiId.Editor Editor.Types.LoadButton, pad = Ui.padXY 8 0, isChecked = model.list /= Nothing }
                    (App.hotkeyLabel "" "L" "oad")
                , Ui.button
                    { id = UiId.Editor Editor.Types.NewButton, pad = Ui.padXY 8 0 }
                    (App.hotkeyLabel "" "N" "ew")
                ]
            ]
        )
        (Ui.row 4
            ((case model.formatting of
                Editor.Types.Plain ->
                    []

                Editor.Types.Rich ->
                    [ Ui.checkbox
                        { id = UiId.Editor Editor.Types.PreviewButton, pad = Ui.padXY 6 0, isChecked = model.preview }
                        (Ui.text "Preview")
                    ]
             )
                -- Last, so it stays put when the Preview checkbox comes and goes.
                ++ [ Ui.radioRow (Ui.padXY 8 0)
                        [ formattingOption Editor.Types.Plain "Plain" model
                        , formattingOption Editor.Types.Rich "Rich" model
                        ]
                   ]
            )
        )


formattingOption :
    Editor.Types.Formatting
    -> String
    -> Model
    -> { id : UiId, isSelected : Bool, label : Ui.Element UiId }
formattingOption formatting label model =
    { id = UiId.Editor (Editor.Types.FormattingButton formatting)
    , isSelected = model.formatting == formatting
    , label = Ui.text label
    }


button : Editor.Types.UiId -> String -> Ui.Element UiId
button id label =
    Ui.button { id = UiId.Editor id, pad = Ui.padXY 8 0 } (Ui.text label)


questionRow : Question -> Ui.Element UiId
questionRow question =
    Ui.row 8
        (case question of
            SaveChanges _ ->
                [ Ui.text "This text has changes that aren't saved."
                , button Editor.Types.SaveChangesButton "Save"
                , button Editor.Types.DiscardButton "Don't save"
                , button Editor.Types.CancelButton "Cancel"
                ]

            ReplaceFile (Editor.Types.FileName name) _ ->
                [ Ui.text ("There is already a saved \"" ++ name ++ "\".")
                , button Editor.Types.ReplaceButton "Replace it"
                , button Editor.Types.CancelButton "Cancel"
                ]

            NameWanted _ ->
                [ Ui.text "Type a name in the box above, then press Enter to save."
                , button Editor.Types.CancelButton "Cancel"
                ]
        )


{-| Where the cursor is and whether the text is saved. While the saved files show, their keys.
-}
statusRow : Quantity Int Units.UiPixels -> TextInput.State -> Model -> Ui.Element UiId
statusRow width state model =
    let
        ( line, column ) =
            TextInputMultiline.lineAndColumn state.text state.cursorPosition

        saved : String
        saved =
            if state.text /= model.savedText then
                "Not saved. "

            else if model.file /= Nothing then
                "Saved. "

            else
                ""

        position : String
        position =
            "Line "
                ++ String.fromInt (line + 1)
                ++ " of "
                ++ String.fromInt (List.length (String.split "\n" state.text))
                ++ ", column "
                ++ String.fromInt (column + 1)
                ++ (if state.cursorSize == 0 then
                        ", "
                            ++ (case List.length (String.words state.text |> List.filter (\word -> word /= "")) of
                                    1 ->
                                        "1 word"

                                    count ->
                                        String.fromInt count ++ " words"
                               )

                    else
                        ", " ++ String.fromInt (abs state.cursorSize) ++ " selected"
                   )
    in
    case model.list of
        Just _ ->
            Ui.leftAndRight width
                Ui.empty
                (keyHints [ ( "Enter", " load, " ), ( "Delete", " delete, " ), ( "Escape", " back" ) ])

        Nothing ->
            Ui.text (saved ++ position)


keyHints : List ( String, String ) -> Ui.Element UiId
keyHints hints =
    Ui.customText App.bodySize
        (List.concatMap
            (\( key, does ) ->
                [ { text = key
                  , color = Color.outlineColor
                  , font = Sprite.Sans Sprite.Bold
                  , decorations = []
                  , link = Nothing
                  }
                , { text = does, color = Color.outlineColor, font = App.sans, decorations = [], link = Nothing }
                ]
            )
            hints
        )


{-| The saved files, in the text box's place.
-}
filesView : Coord Units.UiPixels -> Int -> Model -> Ui.Element UiId
filesView size highlighted model =
    let
        ( width, height ) =
            Coord.toTuple size
    in
    Ui.viewport2 (UiId.Editor Editor.Types.FilesViewport)
        (Ui.column2
            rowGap
            (if List.isEmpty model.files then
                [ Ui.colorText2 Color.dimTextColor "No saved texts yet. Type a name in the box above and press Save." ]

             else
                List.indexedMap (\index file -> \_ -> fileRow width (index == highlighted) file.name model) model.files
            )
        )
        { width = Just width, height = Just height }


rowGap : Int
rowGap =
    4


fileRow : Int -> Bool -> Editor.Types.FileName -> Model -> Ui.Element UiId
fileRow width isHighlighted name model =
    let
        (Editor.Types.FileName label) =
            name

        removeButton : Ui.Element UiId
        removeButton =
            deleteButton (model.deleting == Just name) name
    in
    Ui.row 8
        [ Ui.selectableButton
            { id = UiId.Editor (Editor.Types.FileButton name), pad = Ui.padXY 8 3 }
            isHighlighted
            (Ui.left (Units.ui (max 0 (width - 8 - Coord.xRaw (Ui.size removeButton) - 2 * 8))) (Ui.text label))
        , removeButton
        ]


deleteButton : Bool -> Editor.Types.FileName -> Ui.Element UiId
deleteButton isArmed name =
    Ui.button
        { id = UiId.Editor (Editor.Types.DeleteButton name), pad = Ui.padXY 8 3 }
        (if isArmed then
            Ui.colorText Color.errorColor "Click again to delete"

         else
            Ui.text "Delete"
        )


{-| The text as it looks without the markup, in the text box's place.
-}
previewView : Coord Units.UiPixels -> String -> Ui.Element UiId
previewView size text =
    let
        ( width, height ) =
            Coord.toTuple size
    in
    Ui.viewport2 (UiId.Editor Editor.Types.Preview)
        (Ui.el2 { pad = Ui.padXY 6 4, style = Ui.NoBorderOrFill }
            (\_ ->
                Ui.column 0
                    (List.map
                        (\block ->
                            Ui.customTextWrapped block.fontSize (Units.ui (width - 2 * 6)) block.segments
                                |> Ui.links (UiId.Editor Editor.Types.PreviewText)
                        )
                        (AtChat.documentPreview text)
                    )
            )
        )
        { width = Just width, height = Just height }


type OutMsg
    = NoOutMsg
      -- Keys go to the text box, or to the window (for the list and the question).
    | Focus KeysGoTo
      -- Keys go to the name box, with what is in it selected, so typing replaces it.
    | FocusName
    | -- The name box says `name`. `text`, when given, goes in the text box as a new text: Undo
      -- doesn't bring back the one before, which would then be saved under this name.
      Show { name : String, text : Maybe String, focus : KeysGoTo }
      -- Keys go to the window, and the list of files scrolls to show this part of it.
    | ShowRow { top : Int, bottom : Int, height : Int }
      -- The key was the editor's, so it doesn't go to a text box.
    | KeyUsed


type KeysGoTo
    = TextBox
    | Window


showsPreview : Model -> Bool
showsPreview model =
    model.preview && model.formatting == Editor.Types.Rich


{-| Where keys go when there is no question or list: the text box, or the window while the
preview shows.
-}
textFocus : Model -> KeysGoTo
textFocus model =
    if showsPreview model then
        Window

    else
        TextBox


focus : Model -> OutMsg
focus model =
    if model.question /= Nothing || model.list /= Nothing then
        Focus Window

    else
        Focus (textFocus model)


{-| It opens ready to type in.
-}
onAppOpen : App.Event Editor.Types.UiId -> Model -> ( Model, OutMsg )
onAppOpen _ model =
    ( model, focus model )


onAppClose : App.Event Editor.Types.UiId -> Model -> ( Model, OutMsg )
onAppClose _ model =
    ( { model | list = Nothing, question = Nothing, deleting = Nothing }, NoOutMsg )


{-| It makes no sound.
-}
audio : App.AppAudio Model
audio =
    App.NoAppAudio


boxText : App.Event Editor.Types.UiId -> String
boxText event =
    (Ui.getTextInputMultiline inputId event).input.current.text


typedName : App.Event Editor.Types.UiId -> String
typedName event =
    String.trim (Ui.getTextInput nameId event).current.text


onClick : App.Event Editor.Types.UiId -> Editor.Types.UiId -> Model -> ( Model, OutMsg )
onClick event id modelBefore =
    let
        -- A click on anything else takes back the first press of a Delete button.
        model : Model
        model =
            if Maybe.map Editor.Types.DeleteButton modelBefore.deleting == Just id then
                modelBefore

            else
                { modelBefore | deleting = Nothing }
    in
    case id of
        Editor.Types.Input ->
            -- Writing on is an answer to the question too.
            ( { model | question = Nothing }, NoOutMsg )

        Editor.Types.AroundText ->
            -- A click on the window around the text still types into it.
            ( model, focus model )

        Editor.Types.FormattingButton formatting ->
            let
                model2 : Model
                model2 =
                    { model | formatting = formatting, preview = model.preview && formatting == Editor.Types.Rich }
            in
            ( model2, focus model2 )

        Editor.Types.PreviewButton ->
            showPreview (not model.preview) model

        Editor.Types.Preview ->
            ( model, NoOutMsg )

        Editor.Types.PreviewText ->
            ( model, NoOutMsg )

        Editor.Types.NameInput ->
            ( model, NoOutMsg )

        Editor.Types.SaveButton ->
            save event model

        Editor.Types.LoadButton ->
            toggleList model

        Editor.Types.NewButton ->
            request EmptyText (boxText event) model

        Editor.Types.FilesViewport ->
            ( model, NoOutMsg )

        Editor.Types.FileButton name ->
            request (SavedText name) (boxText event) model

        Editor.Types.DeleteButton name ->
            ( delete name model, NoOutMsg )

        Editor.Types.SaveChangesButton ->
            save event model

        Editor.Types.DiscardButton ->
            case model.question of
                Just (SaveChanges next) ->
                    replace next model

                Just (ReplaceFile _ _) ->
                    ( model, NoOutMsg )

                Just (NameWanted _) ->
                    ( model, NoOutMsg )

                Nothing ->
                    ( model, NoOutMsg )

        Editor.Types.ReplaceButton ->
            case model.question of
                Just (ReplaceFile name next) ->
                    store name (boxText event) next model

                Just (SaveChanges _) ->
                    ( model, NoOutMsg )

                Just (NameWanted _) ->
                    ( model, NoOutMsg )

                Nothing ->
                    ( model, NoOutMsg )

        Editor.Types.CancelButton ->
            cancel model


cancel : Model -> ( Model, OutMsg )
cancel model =
    let
        model2 : Model
        model2 =
            { model | question = Nothing }
    in
    ( model2, focus model2 )


showPreview : Bool -> Model -> ( Model, OutMsg )
showPreview preview model =
    let
        model2 : Model
        model2 =
            { model | preview = preview, list = Nothing, question = Nothing }
    in
    ( model2, focus model2 )


{-| What the question asked to do once the text is saved.
-}
afterSaving : Model -> Maybe Replacement
afterSaving model =
    case model.question of
        Just (SaveChanges next) ->
            Just next

        Just (ReplaceFile _ next) ->
            next

        Just (NameWanted next) ->
            next

        Nothing ->
            Nothing


{-| Save: under the name in the name box, asking first if another file has it. With no name,
the name box asks for one, and Enter there with it still empty saves as "Text 1" or so.
-}
save : App.Event Editor.Types.UiId -> Model -> ( Model, OutMsg )
save event model =
    let
        typed : String
        typed =
            typedName event
    in
    if typed == "" then
        if event.focus == Just Editor.Types.NameInput then
            store (nextName model.files) (boxText event) (afterSaving model) model

        else
            askName model

    else
        let
            name : Editor.Types.FileName
            name =
                Editor.Types.FileName typed
        in
        if model.file /= Just name && List.any (\file -> file.name == name) model.files then
            ( { model | question = Just (ReplaceFile name (afterSaving model)), list = Nothing }
            , Focus Window
            )

        else
            store name (boxText event) (afterSaving model) model


askName : Model -> ( Model, OutMsg )
askName model =
    ( { model | question = Just (NameWanted (afterSaving model)), list = Nothing }, FocusName )


store : Editor.Types.FileName -> String -> Maybe Replacement -> Model -> ( Model, OutMsg )
store name text next model =
    let
        model2 : Model
        model2 =
            { model
                | files = { name = name, text = text } :: List.filter (\file -> file.name /= name) model.files
                , file = Just name
                , savedText = text
                , list = Nothing
                , question = Nothing
                , deleting = Nothing
            }

        (Editor.Types.FileName label) =
            name
    in
    case next of
        Just replacement ->
            replace replacement model2

        Nothing ->
            ( model2, Show { name = label, text = Nothing, focus = textFocus model2 } )


{-| The name for a text saved with none typed: "Text 1", or the first number not taken.
-}
nextName : List Editor.Types.TextFile -> Editor.Types.FileName
nextName files =
    let
        taken : List Editor.Types.FileName
        taken =
            List.map .name files

        find : Int -> Editor.Types.FileName
        find n =
            let
                name : Editor.Types.FileName
                name =
                    Editor.Types.FileName ("Text " ++ String.fromInt n)
            in
            if n <= List.length taken && List.member name taken then
                find (n + 1)

            else
                name
    in
    find 1


{-| Puts something else in the text box, asking first if what is in it (`current`) has changes
that aren't saved.
-}
request : Replacement -> String -> Model -> ( Model, OutMsg )
request next current model =
    if current /= model.savedText then
        ( { model | question = Just (SaveChanges next), list = Nothing, preview = False }
        , Focus Window
        )

    else
        replace next model


{-| Puts something else in the text box, losing what is in it.
-}
replace : Replacement -> Model -> ( Model, OutMsg )
replace replacement model =
    case replacement of
        EmptyText ->
            show Nothing "" "" { model | preview = False }

        SavedText name ->
            case List.filter (\file -> file.name == name) model.files of
                file :: _ ->
                    let
                        (Editor.Types.FileName label) =
                            name
                    in
                    show (Just name) label file.text model

                [] ->
                    cancel model

        OtherText other ->
            show Nothing other.name other.text model


show : Maybe Editor.Types.FileName -> String -> String -> Model -> ( Model, OutMsg )
show file name text model =
    let
        model2 : Model
        model2 =
            { model | file = file, savedText = text, list = Nothing, question = Nothing, deleting = Nothing }
    in
    ( model2, Show { name = name, text = Just text, focus = textFocus model2 } )


{-| A text file from somewhere else (Syncthing), to show in place of `current`.
-}
openText : { name : String, text : String } -> String -> Model -> ( Model, OutMsg )
openText other current model =
    request (OtherText other) current model


{-| A press of a file's Delete button: the first asks, the second deletes. If the text is that
file's, it stays in the box, no longer saved.
-}
delete : Editor.Types.FileName -> Model -> Model
delete name model =
    if model.deleting == Just name then
        let
            files : List Editor.Types.TextFile
            files =
                List.filter (\file -> file.name /= name) model.files

            wasOpen : Bool
            wasOpen =
                model.file == Just name
        in
        { model
            | files = files
            , file =
                if wasOpen then
                    Nothing

                else
                    model.file
            , savedText =
                if wasOpen then
                    ""

                else
                    model.savedText
            , list = Maybe.map (\row -> max 0 (min row (List.length files - 1))) model.list
            , deleting = Nothing
        }

    else
        { model | deleting = Just name }


{-| Shows the saved files, with the open one highlighted, or goes back to the text.
-}
toggleList : Model -> ( Model, OutMsg )
toggleList model =
    let
        model2 : Model
        model2 =
            { model
                | list =
                    case model.list of
                        Just _ ->
                            Nothing

                        Nothing ->
                            Just
                                (List.indexedMap Tuple.pair model.files
                                    |> List.filter (\( _, file ) -> Just file.name == model.file)
                                    |> List.head
                                    |> Maybe.map Tuple.first
                                    |> Maybe.withDefault 0
                                )
                , question = Nothing
                , deleting = Nothing
            }
    in
    ( model2, focus model2 )


{-| Ctrl+S, Ctrl+Shift+S, Ctrl+L and Ctrl+N anywhere in the window. Enter and Escape answer the
question, and in the list of files the arrows move, Enter loads and Delete deletes. Escape also
leaves the preview. Other keys go to the text box or the name box.
-}
onKey : App.Event Editor.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
onKey event press model =
    if event.ctrl then
        shortcut event press model

    else if event.focus == Just Editor.Types.NameInput then
        case press.key of
            Keyboard.Enter ->
                save event model

            Keyboard.Escape ->
                cancel model

            _ ->
                ( model, NoOutMsg )

    else
        case model.question of
            Just question ->
                questionKey question event press model

            Nothing ->
                case model.list of
                    Just highlighted ->
                        listKey highlighted event press model

                    Nothing ->
                        if press.key == Keyboard.Escape && showsPreview model then
                            showPreview False model

                        else
                            ( model, NoOutMsg )


shortcut : App.Event Editor.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
shortcut event press model =
    case press.key of
        Keyboard.Character character ->
            case String.toLower character of
                "s" ->
                    if press.repeat then
                        ( model, KeyUsed )

                    else if event.shift then
                        askName model

                    else
                        save event model

                "l" ->
                    if press.repeat then
                        ( model, KeyUsed )

                    else
                        toggleList model

                "n" ->
                    if press.repeat then
                        ( model, KeyUsed )

                    else
                        request EmptyText (boxText event) model

                _ ->
                    ( model, NoOutMsg )

        _ ->
            ( model, NoOutMsg )


questionKey : Question -> App.Event Editor.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
questionKey question event press model =
    case press.key of
        Keyboard.Escape ->
            cancel model

        Keyboard.Enter ->
            if event.focus == Just Editor.Types.Input then
                ( model, NoOutMsg )

            else
                case question of
                    SaveChanges _ ->
                        save event model

                    ReplaceFile name next ->
                        store name (boxText event) next model

                    NameWanted _ ->
                        askName model

        _ ->
            ( model, NoOutMsg )


listKey : Int -> App.Event Editor.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
listKey highlighted event press model =
    let
        chosen : Maybe Editor.Types.TextFile
        chosen =
            List.head (List.drop highlighted model.files)
    in
    case press.key of
        Keyboard.Escape ->
            toggleList model

        Keyboard.ArrowUp ->
            highlight (highlighted - 1) event model

        Keyboard.ArrowDown ->
            highlight (highlighted + 1) event model

        Keyboard.Enter ->
            case chosen of
                Just file ->
                    request (SavedText file.name) (boxText event) model

                Nothing ->
                    ( model, KeyUsed )

        Keyboard.Delete ->
            case chosen of
                Just file ->
                    if press.repeat then
                        ( model, KeyUsed )

                    else
                        ( delete file.name model, KeyUsed )

                Nothing ->
                    ( model, KeyUsed )

        _ ->
            ( model, NoOutMsg )


highlight : Int -> App.Event Editor.Types.UiId -> Model -> ( Model, OutMsg )
highlight row event model =
    let
        row2 : Int
        row2 =
            max 0 (min row (List.length model.files - 1))

        rowHeight : Int
        rowHeight =
            Coord.yRaw (Ui.size (deleteButton False (Editor.Types.FileName "")))

        top : Int
        top =
            row2 * (rowHeight + rowGap)
    in
    ( { model | list = Just row2, deleting = Nothing }
    , ShowRow
        { top = top
        , bottom = top + rowHeight
        , height = Coord.yRaw (Ui.size (Ui.richTextInput (input event.size 0 Editor.Types.Plain "")))
        }
    )


{-| There are no sliders to move.
-}
onSlide : App.Event Editor.Types.UiId -> Editor.Types.UiId -> Float -> Model -> ( Model, OutMsg )
onSlide _ _ _ model =
    ( model, NoOutMsg )


{-| Typing in the text is an answer to the question. Typing another name takes back asking to
replace the file that had the one before.
-}
onTextInput : App.Event Editor.Types.UiId -> Editor.Types.UiId -> String -> Model -> ( Model, OutMsg )
onTextInput _ id _ model =
    if id == Editor.Types.Input then
        ( { model | question = Nothing, deleting = Nothing }, NoOutMsg )

    else
        case model.question of
            Just (ReplaceFile _ next) ->
                ( { model | question = Just (NameWanted next) }, NoOutMsg )

            Just (SaveChanges _) ->
                ( model, NoOutMsg )

            Just (NameWanted _) ->
                ( model, NoOutMsg )

            Nothing ->
                ( model, NoOutMsg )
