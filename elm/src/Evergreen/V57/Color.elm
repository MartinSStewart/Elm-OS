module Evergreen.V57.Color exposing (..)

{-| Colours, packed as 0xRRGGBBAA, which is how the render port carries them.
The palette started as town-collab's and is now a dark theme.
-}


type Color
    = Color Int


{-| Plain arithmetic rather than Bitwise, whose operations are 32-bit signed and
would turn red values over 127 negative.
-}
rgba255 : Int -> Int -> Int -> Int -> Color
rgba255 r g b a =
    Color (clamp 0 255 r * 16777216 + clamp 0 255 g * 65536 + clamp 0 255 b * 256 + clamp 0 255 a)


rgb255 : Int -> Int -> Int -> Color
rgb255 r g b =
    rgba255 r g b 255


toInt : Color -> Int
toInt (Color c) =
    c


black : Color
black =
    rgb255 0 0 0


white : Color
white =
    rgb255 255 255 255


{-| Nothing at all, which the paint program can paint with too.
-}
transparent : Color
transparent =
    rgba255 0 0 0 0



-- The palette. Everything outside this module picks its colours from here, so
-- that the whole OS changes theme in one place. It is a dark theme.


{-| Normal text.
-}
textColor : Color
textColor =
    rgb255 232 226 220


{-| Secondary text, such as comment counts and hints.
-}
dimTextColor : Color
dimTextColor =
    rgb255 160 152 146


{-| Links in text (underlined too).
-}
linkColor : Color
linkColor =
    rgb255 120 170 255


errorColor : Color
errorColor =
    rgb255 255 105 95


{-| The recording icon in the corner of a display being recorded, and its text.
-}
recordingColor : Color
recordingColor =
    rgb255 255 70 60


recordingBackgroundColor : Color
recordingBackgroundColor =
    rgba255 0 0 0 170


{-| Text that says something worked, such as "Connected".
-}
successColor : Color
successColor =
    rgb255 100 205 130


outlineColor : Color
outlineColor =
    rgb255 108 99 93


{-| Windows.
-}
fillColor : Color
fillColor =
    rgb255 44 41 39


{-| The faint dots over windows (Ui.windowBorderAndFill), a little lighter than `fillColor`.
-}
dotGridColor : Color
dotGridColor =
    rgb255 78 73 69


{-| Buttons.
-}
fillColor2 : Color
fillColor2 =
    rgb255 64 59 56


{-| Text inputs.
-}
fillColor3 : Color
fillColor3 =
    rgb255 30 28 27


{-| A text input that has the keyboard, and the Code app's line with the cursor.
-}
focusedInputColor : Color
focusedInputColor =
    rgb255 20 19 18


focusedUiColor : Color
focusedUiColor =
    rgb255 90 140 255


{-| Selected and hovered buttons, and the border of focused text inputs.
-}
highlightColor : Color
highlightColor =
    rgb255 88 81 76


{-| The marker (Sprite.wrapMarker) at the start of each row a long line in the pixel font
wraps onto, in viewports and the code editor: faint, so it doesn't read as part of the text.
-}
wrapMarkerColor : Color
wrapMarkerColor =
    rgb255 92 85 80


{-| The line numbers in the margin of the code editor: faint, like the wrap marker.
-}
lineNumberColor : Color
lineNumberColor =
    rgb255 112 105 100


{-| Behind selected text.
-}
selectionColor : Color
selectionColor =
    rgb255 40 75 140


{-| Behind each match of a search in the code editor: a faint yellow, which the text keeps
its own colour on.
-}
findMatchColor : Color
findMatchColor =
    rgba255 255 214 60 90


{-| Behind the other places the name under the code editor's cursor is written: fainter
than a search's matches.
-}
sameNameColor : Color
sameNameColor =
    rgba255 232 226 220 28


{-| A name in the code editor that is defined but never used: darker than code.
-}
unusedNameColor : Color
unusedNameColor =
    rgb255 118 112 106


{-| A button that does something that can't be undone, such as powering off.
-}
dangerColor : Color
dangerColor =
    rgb255 140 50 45


{-| The bars on a scroll bar's track that show which lines differ from the last commit, faint so the other marks read over them.
-}
scrollbarChangedMarkColor : Color
scrollbarChangedMarkColor =
    rgba255 92 170 255 90


{-| The bars on a scroll bar's track that show where the problems of a check are.
-}
scrollbarErrorMarkColor : Color
scrollbarErrorMarkColor =
    rgb255 255 105 95


{-| The bars on a scroll bar's track that show where the matches of a search are.
-}
scrollbarMarkColor : Color
scrollbarMarkColor =
    rgb255 255 214 60



-- Elm code in the Code app (ElmSyntax.elm), on fillColor3 or focusedInputColor (the cursor's line). Names
-- and everything else are textColor.


codeKeywordColor : Color
codeKeywordColor =
    rgb255 230 140 200


{-| Capitalised names: types, constructors and modules.
-}
codeTypeColor : Color
codeTypeColor =
    rgb255 120 200 230


codeStringColor : Color
codeStringColor =
    rgb255 160 210 120


codeNumberColor : Color
codeNumberColor =
    rgb255 240 180 100


codeCommentColor : Color
codeCommentColor =
    rgb255 140 132 126


codeOperatorColor : Color
codeOperatorColor =
    rgb255 220 200 150


{-| The name of a top level declaration the module exposes, where it is declared.
-}
codeExposedColor : Color
codeExposedColor =
    rgb255 255 225 70


{-| The name of a custom type the module exposes with its variants (`Type(..)`), where it
is declared.
-}
codeExposedVariantsColor : Color
codeExposedVariantsColor =
    rgb255 255 120 80


{-| The row of the commit Elm OS is running, in the History app.
-}
historyRunningRowColor : Color
historyRunningRowColor =
    rgb255 52 66 86


{-| The row clicked in the History app, whose changes show under the graph.
-}
historySelectedRowColor : Color
historySelectedRowColor =
    rgb255 66 84 110


{-| The bottom of a piano key the user is holding, which shows apart from a song's note.
-}
midiUserKeyColor : Color
midiUserKeyColor =
    rgb255 0xFF 0xFF 0xFF


{-| The names on the MIDI app's white piano keys.
-}
midiKeyNameColor : Color
midiKeyNameColor =
    rgb255 110 104 99


{-| The MIDI app's start point (where Space goes back to), a line across the roll.
-}
midiStartPointColor : Color
midiStartPointColor =
    rgb255 240 190 60


{-| The Lichess app's board: its dark and light squares.
-}
chessDarkColor : Color
chessDarkColor =
    rgb255 119 98 84


chessLightColor : Color
chessLightColor =
    rgb255 190 172 150


{-| The squares of the last move and of the piece picked up, dark and light.
-}
chessDarkMarkedColor : Color
chessDarkMarkedColor =
    rgb255 140 135 60


chessLightMarkedColor : Color
chessLightMarkedColor =
    rgb255 200 195 105


{-| The two squares of a move chosen before it is the player's turn.
-}
chessDarkPremoveColor : Color
chessDarkPremoveColor =
    rgb255 75 105 140


chessLightPremoveColor : Color
chessLightPremoveColor =
    rgb255 130 160 190


{-| The squares of a king in check and of the pieces attacking it.
-}
chessDarkCheckColor : Color
chessDarkCheckColor =
    rgb255 165 60 50


chessLightCheckColor : Color
chessLightCheckColor =
    rgb255 215 110 95


{-| Over the copies of the board beside it, on one whose sides wrap round: the window's
`fillColor`, mostly.
-}
chessFadeColor : Color
chessFadeColor =
    rgba255 44 41 39 165


{-| The dots along the way from a piece giving check to the king.
-}
chessCheckColor : Color
chessCheckColor =
    rgb255 200 50 40


chessWhitePieceColor : Color
chessWhitePieceColor =
    rgb255 244 242 236


chessBlackPieceColor : Color
chessBlackPieceColor =
    rgb255 62 64 72


{-| The dot on a square the piece picked up may move to.
-}
chessTargetColor : Color
chessTargetColor =
    rgb255 60 120 200
