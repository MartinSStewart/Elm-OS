module Editor exposing (OutMsg(..), audio, onAppClose, onAppOpen, onClick, onKey, onSlide, onTextInput, view, windowSizes)

{-| The text editor: a title, the text, and where the cursor is. The
text stays when the window closes and when Elm OS restarts.
-}

import App
import AtChat
import Color
import Coord exposing (Coord)
import Editor.Types
import Layout
import Nonempty exposing (Nonempty(..))
import Quantity
import Sprite
import TextInputMultiline
import Ui
import UiId exposing (UiId)
import Units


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
view : Coord Units.UiPixels -> TextInputMultiline.Model -> Ui.Element UiId
view windowSize textInput =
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
                App.heading "Text editor"
            , \_ ->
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


{-| The text lives in its text box's state (Ui), so the app's own Model is `()`.
-}
type OutMsg
    = NoOutMsg
    | -- Keys go to the text box.
      FocusText


{-| It opens ready to type in.
-}
onAppOpen : App.Event Editor.Types.UiId -> () -> ( (), OutMsg )
onAppOpen _ model =
    ( model, FocusText )


onAppClose : App.Event Editor.Types.UiId -> () -> ( (), OutMsg )
onAppClose _ model =
    ( model, NoOutMsg )


{-| It makes no sound.
-}
audio : App.AppAudio ()
audio =
    App.NoAppAudio


onClick : App.Event Editor.Types.UiId -> Editor.Types.UiId -> () -> ( (), OutMsg )
onClick _ id model =
    case id of
        Editor.Types.Input ->
            ( model, NoOutMsg )

        Editor.Types.AppFrame ->
            -- A click on the window around the text still types into it.
            ( model, FocusText )


{-| Keys go to the text box.
-}
onKey : App.Event Editor.Types.UiId -> App.KeyPress -> () -> ( (), OutMsg )
onKey _ _ model =
    ( model, NoOutMsg )


{-| There are no sliders to move.
-}
onSlide : App.Event Editor.Types.UiId -> Editor.Types.UiId -> Float -> () -> ( (), OutMsg )
onSlide _ _ _ model =
    ( model, NoOutMsg )


onTextInput : App.Event Editor.Types.UiId -> Editor.Types.UiId -> String -> () -> ( (), OutMsg )
onTextInput _ _ _ model =
    ( model, NoOutMsg )
