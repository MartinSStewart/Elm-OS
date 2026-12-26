module Editor exposing (Model, OutMsg(..), audio, init, onAppClose, onAppOpen, onClick, onKey, onSlide, onTextInput, view, windowSizes)

{-| The text editor: a title, the text (or a preview of it, formatted), and where the cursor is. The
text stays when the window closes and when Elm OS restarts.
-}

import App
import AtChat
import Color
import Coord exposing (Coord)
import Editor.Types
import Keyboard
import Layout
import Nonempty exposing (Nonempty(..))
import Quantity
import Sprite
import TextInputMultiline
import Ui
import UiId exposing (UiId)
import Units


{-| The text itself lives in its text box's state (Ui).
-}
type alias Model =
    { preview : Bool }


init : Model
init =
    { preview = False }


windowSizes : Nonempty Layout.Size
windowSizes =
    Nonempty Layout.HalfScreen [ Layout.QuarterScreen ]


{-| The text box: as big as the editor's window lets it be. Bold, headings, code and so on show
as they are typed, written as in at-chat.
-}
input : Coord Units.UiPixels -> String -> Ui.RichTextInput UiId
input windowSize text =
    let
        ( windowWidth, windowHeight ) =
            Coord.toTuple windowSize

        lines : Int
        lines =
            max 1 ((windowHeight - chrome) // Quantity.unwrap (Sprite.lineHeight App.bodySize))
    in
    { id = UiId.Editor Editor.Types.Input
    , width = Units.ui (windowWidth - 16)
    , fontSize = App.bodySize
    , minLines = lines
    , maxLines = lines
    , placeholder = "# Heading, *bold*, _italic_, __underline__, ~~crossed out~~, `code`, > quote"
    , segments = AtChat.documentSegments text
    }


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


{-| The window, in a window this big, with the text box's state.
-}
view : Coord Units.UiPixels -> TextInputMultiline.Model -> Model -> Ui.Element UiId
view windowSize textInput model =
    let
        state =
            textInput.input.current

        box : Ui.RichTextInput UiId
        box =
            input windowSize state.text

        ( line, column ) =
            TextInputMultiline.lineAndColumn state.text state.cursorPosition

        lineCount =
            List.length (String.split "\n" state.text)

        status =
            "Line "
                ++ String.fromInt (line + 1)
                ++ " of "
                ++ String.fromInt lineCount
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
    Ui.elWithId
        (UiId.Editor Editor.Types.AppFrame)
        { pad = Ui.padXY 8 8, style = Ui.windowBorderAndFill }
        (Ui.columnFromTop
            6
            [ \_ ->
                Ui.leftAndRight box.width
                    (App.heading "Text editor")
                    (Ui.checkbox
                        { id = UiId.Editor Editor.Types.PreviewButton, pad = Ui.padXY 6 0, isChecked = model.preview }
                        (Ui.text "Preview")
                    )
            , \_ ->
                if model.preview then
                    previewView (Ui.size (Ui.richTextInput box)) state.text

                else
                    Ui.richTextInput box
            , -- The window is seldom a whole number of lines tall: what's left over goes here.
              Ui.el2 { pad = Ui.noPadding, style = Ui.NoBorderOrFill }
                (\_ ->
                    Ui.leftAndRight box.width
                        (Ui.text status)
                        (Ui.customText App.bodySize
                            [ { text = "Ctrl+Z"
                              , color = Color.outlineColor
                              , font = Sprite.Sans Sprite.Bold
                              , decorations = []
                              , link = Nothing
                              }
                            , { text = " undo, "
                              , color = Color.outlineColor
                              , font = App.sans
                              , decorations = []
                              , link = Nothing
                              }
                            , { text = "Ctrl+Y"
                              , color = Color.outlineColor
                              , font = Sprite.Sans Sprite.Bold
                              , decorations = []
                              , link = Nothing
                              }
                            , { text = " redo", color = Color.outlineColor, font = App.sans, decorations = [], link = Nothing }
                            ]
                        )
                )
            ]
            { width = Just (Quantity.unwrap box.width), height = Just (Coord.yRaw windowSize - 2 * 8) }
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
                Ui.customTextWrapped App.bodySize (Units.ui (width - 2 * 6)) (AtChat.documentPreview text)
                    |> Ui.links (UiId.Editor Editor.Types.PreviewText)
            )
        )
        { width = Just width, height = Just height }


type OutMsg
    = NoOutMsg
    | -- Keys go to the text box.
      FocusText


{-| It opens ready to type in.
-}
onAppOpen : App.Event Editor.Types.UiId -> Model -> ( Model, OutMsg )
onAppOpen _ model =
    ( model, focusText model )


{-| While the preview shows, there is no box to type in.
-}
focusText : Model -> OutMsg
focusText model =
    if model.preview then
        NoOutMsg

    else
        FocusText


onAppClose : App.Event Editor.Types.UiId -> Model -> ( Model, OutMsg )
onAppClose _ model =
    ( model, NoOutMsg )


{-| It makes no sound.
-}
audio : App.AppAudio Model
audio =
    App.NoAppAudio


onClick : App.Event Editor.Types.UiId -> Editor.Types.UiId -> Model -> ( Model, OutMsg )
onClick _ id model =
    case id of
        Editor.Types.Input ->
            ( model, NoOutMsg )

        Editor.Types.AppFrame ->
            -- A click on the window around the text still types into it.
            ( model, focusText model )

        Editor.Types.PreviewButton ->
            showPreview (not model.preview) model

        Editor.Types.Preview ->
            ( model, NoOutMsg )

        Editor.Types.PreviewText ->
            ( model, NoOutMsg )


showPreview : Bool -> Model -> ( Model, OutMsg )
showPreview preview model =
    let
        model2 : Model
        model2 =
            { model | preview = preview }
    in
    ( model2, focusText model2 )


{-| Keys go to the text box. Escape leaves the preview.
-}
onKey : App.Event Editor.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
onKey _ press model =
    if model.preview && press.key == Keyboard.Escape then
        showPreview False model

    else
        ( model, NoOutMsg )


{-| There are no sliders to move.
-}
onSlide : App.Event Editor.Types.UiId -> Editor.Types.UiId -> Float -> Model -> ( Model, OutMsg )
onSlide _ _ _ model =
    ( model, NoOutMsg )


onTextInput : App.Event Editor.Types.UiId -> Editor.Types.UiId -> String -> Model -> ( Model, OutMsg )
onTextInput _ _ _ model =
    ( model, NoOutMsg )
