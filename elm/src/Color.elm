module Color exposing
    ( Color
    , asciiCollabIconGreen
    , asciiCollabIconPurple
    , asciiCollabIconRed
    , asciiCollabLinkColor
    , asciiCollabShade
    , atChatBadgeColor
    , atChatHighlightColor
    , atChatIconColor
    , atChatMentionColor
    , black
    , chartBarColor
    , checkerColor
    , chessBlackPieceColor
    , chessCheckColor
    , chessDarkCheckColor
    , chessDarkColor
    , chessDarkMarkedColor
    , chessDarkPremoveColor
    , chessFadeColor
    , chessLightCheckColor
    , chessLightColor
    , chessLightMarkedColor
    , chessLightPremoveColor
    , chessTargetColor
    , chessWhitePieceColor
    , codeCommentColor
    , codeExposedColor
    , codeExposedVariantsColor
    , codeKeywordColor
    , codeNumberColor
    , codeOperatorColor
    , codeStringColor
    , codeTypeColor
    , copyOffsetColor
    , dangerColor
    , dimTextColor
    , dotGridColor
    , errorColor
    , faintNodeColor
    , faintSelectedNodeColor
    , fillColor
    , fillColor2
    , fillColor3
    , findMatchColor
    , focusedInputColor
    , focusedUiColor
    , focusedWindowColor
    , fromInt
    , gameBoyShade
    , gitLaneColor
    , gitRunningRowColor
    , gitSelectedRowColor
    , goBlackStoneColor
    , goBlackStoneEdgeColor
    , goBlackStoneShineColor
    , goBoardColor
    , goHintColor
    , goLineColor
    , goMarkColor
    , goWhiteStoneColor
    , goWhiteStoneEdgeColor
    , goWhiteStoneShineColor
    , highlightColor
    , inputCodeColor
    , inputMentionColor
    , inputSpoilerColor
    , lineNumberColor
    , linkColor
    , microphoneLevelColor
    , midiChannelColor
    , midiKeyColor
    , midiKeyNameColor
    , midiLitNoteBorderColor
    , midiLitNoteColor
    , midiNoteBorderColor
    , midiPressedKeyColor
    , midiRollColor
    , midiStartPointColor
    , midiUserKeyColor
    , mirrorLineColor
    , multiply
    , nodeHighlightColor
    , outlineColor
    , paintPalette
    , pressColor
    , radioSelectedColor
    , recordingBackgroundColor
    , recordingColor
    , rgb
    , rgb255
    , rgba255
    , sameNameColor
    , scrollbarChangedMarkColor
    , scrollbarColor
    , scrollbarErrorMarkColor
    , scrollbarMarkColor
    , selectionColor
    , sliderColor
    , successColor
    , textColor
    , toInt
    , transparent
    , unusedNameColor
    , white
    , whiteWithAlpha
    , wrapMarkerColor
    )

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


{-| Each part of one colour times the same part of the other, with 255 as 1: white changes nothing,
and black gives black.
-}
multiply : Color -> Color -> Color
multiply (Color a) (Color b) =
    let
        part unit =
            modBy 256 (a // unit) * modBy 256 (b // unit) // 255
    in
    rgba255 (part 16777216) (part 65536) (part 256) (part 1)


rgb255 : Int -> Int -> Int -> Color
rgb255 r g b =
    rgba255 r g b 255


{-| From 0 to 1.
-}
rgb : Float -> Float -> Float -> Color
rgb r g b =
    rgb255 (round (r * 255)) (round (g * 255)) (round (b * 255))


toInt : Color -> Int
toInt (Color c) =
    c


{-| From a pixel, 0xRRGGBBAA: undoes `toInt`.
-}
fromInt : Int -> Color
fromInt =
    Color


black : Color
black =
    rgb255 0 0 0


white : Color
white =
    rgb255 255 255 255


{-| White, this opaque: 0 is see-through, 1 is solid.
-}
whiteWithAlpha : Float -> Color
whiteWithAlpha alpha =
    rgba255 255 255 255 (round (alpha * 255))


{-| Nothing at all, which the paint program can paint with too.
-}
transparent : Color
transparent =
    rgba255 0 0 0 0


{-| The two greys of the squares that show through where a picture is transparent.
-}
checkerColor : Bool -> Color
checkerColor light =
    if light then
        rgb255 153 153 153

    else
        rgb255 102 102 102



-- The palette. Everything outside this module picks its colours from here, so
-- that the whole OS changes theme in one place. It is a dark theme.


{-| A bar in a chart.
-}
chartBarColor : Color
chartBarColor =
    rgb255 100 150 230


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


microphoneLevelColor : Color
microphoneLevelColor =
    rgb255 90 190 100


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


{-| A slider's line (Ui.slider): the part up to the mark, and the rest.
-}
sliderColor : Bool -> Color
sliderColor isBeforeMark =
    if isBeforeMark then
        highlightColor

    else
        fillColor2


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


{-| The border of the window with the focus: fainter than `focusedUiColor`, but not to be mistaken
for `outlineColor`, the border of the others.
-}
focusedWindowColor : Color
focusedWindowColor =
    rgb255 82 113 180


{-| Selected and hovered buttons, and the border of focused text inputs.
-}
highlightColor : Color
highlightColor =
    rgb255 88 81 76


{-| The chosen option of a radio button (Ui.radioRow).
-}
radioSelectedColor : Color
radioSelectedColor =
    rgb255 71 114 179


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


{-| Scroll bar thumbs and tracks, drawn over content with this alpha.
-}
scrollbarColor : Int -> Color
scrollbarColor alpha =
    rgba255 232 226 220 alpha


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


{-| The ripple a pressed button draws, with this alpha.
-}
pressColor : Int -> Color
pressColor alpha =
    rgba255 232 226 220 alpha


{-| The Vector editor's points that the shape leaves out (on the far side of a mirror).
-}
faintNodeColor : Color
faintNodeColor =
    rgba255 232 226 220 80


faintSelectedNodeColor : Color
faintSelectedNodeColor =
    rgba255 0 204 26 90


{-| The point under the mouse in the Vector editor, which a press would grab.
-}
nodeHighlightColor : Color
nodeHighlightColor =
    rgb255 90 140 255


{-| A Mirror modifier's line and point.
-}
mirrorLineColor : Color
mirrorLineColor =
    rgb255 245 150 40


{-| A Copy modifier's offset and point.
-}
copyOffsetColor : Color
copyOffsetColor =
    rgb255 40 190 215


{-| The paint program's colours, in the order its palette shows them. The canvas starts
white (the second).
-}
paintPalette : List Color
paintPalette =
    [ black
    , white
    , wrapMarkerColor
    , rgb255 128 128 128
    , rgb255 200 30 40
    , rgb255 245 130 30
    , rgb255 250 215 40
    , rgb255 60 170 70
    , rgb255 40 170 200
    , rgb255 40 80 200
    , rgb255 130 60 170
    , rgb255 240 130 180
    , rgb255 120 75 40
    ]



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


{-| The Git app's lines and tags: lane `n` of the commit graph, going round a few
colours so neighbouring lanes differ.
-}
gitLaneColor : Int -> Color
gitLaneColor n =
    case modBy 6 n of
        0 ->
            rgb255 90 175 235

        1 ->
            rgb255 235 150 70

        2 ->
            rgb255 100 205 130

        3 ->
            rgb255 225 115 195

        4 ->
            rgb255 225 200 85

        _ ->
            rgb255 165 135 240


{-| The row of the commit Elm OS is running, in the Git app.
-}
gitRunningRowColor : Color
gitRunningRowColor =
    rgb255 52 66 86


{-| The row clicked in the Git app, whose changes show under the graph.
-}
gitSelectedRowColor : Color
gitSelectedRowColor =
    rgb255 66 84 110


{-| The MIDI app's notes and pressed keys: a colour per MIDI channel (0 to 15), the
palette of github.com/MartinSStewart/midi-viewer. Notes on black keys are a little
darker, and soft notes more see-through (`velocity` 0 to 127), as there.
-}
midiChannelColor : { channel : Int, blackKey : Bool, velocity : Int } -> Color
midiChannelColor { channel, blackKey, velocity } =
    let
        ( r, g, b ) =
            case modBy 16 channel of
                0 ->
                    ( 0x42, 0x69, 0xD0 )

                1 ->
                    ( 0xEF, 0xB1, 0x18 )

                2 ->
                    ( 0xFF, 0x72, 0x5C )

                3 ->
                    ( 0x6C, 0xC5, 0xB0 )

                4 ->
                    ( 0x3C, 0xA9, 0x51 )

                5 ->
                    ( 0xFF, 0x8A, 0xB7 )

                6 ->
                    ( 0xA4, 0x63, 0xF2 )

                7 ->
                    ( 0x97, 0xBB, 0xF5 )

                8 ->
                    ( 0x9C, 0x6B, 0x4E )

                9 ->
                    ( 0x94, 0x98, 0xA0 )

                10 ->
                    ( 0xE0, 0x4F, 0x60 )

                11 ->
                    ( 0x83, 0xB5, 0x52 )

                12 ->
                    ( 0xC2, 0x6F, 0xBD )

                13 ->
                    ( 0xF2, 0x8E, 0x2C )

                14 ->
                    ( 0x5C, 0x7A, 0x8A )

                _ ->
                    ( 0xBC, 0xBD, 0x22 )

        darken c =
            if blackKey then
                round (toFloat c * 0.8)

            else
                c
    in
    rgba255 (darken r) (darken g) (darken b) (round (255 * (0.45 + 0.55 * toFloat (clamp 0 127 velocity) / 127)))


{-| The same hue as `midiChannelColor`, scaled by `factor`, not see-through.
-}
midiChannelShade : Float -> Int -> Color
midiChannelShade factor channel =
    let
        ( r, g, b ) =
            midiChannelRgb channel
    in
    rgb255 (round (toFloat r * factor)) (round (toFloat g * factor)) (round (toFloat b * factor))


midiChannelRgb : Int -> ( Int, Int, Int )
midiChannelRgb channel =
    let
        packed =
            toInt (midiChannelColor { channel = channel, blackKey = False, velocity = 127 })
    in
    ( packed // 16777216, modBy 256 (packed // 65536), modBy 256 (packed // 256) )


{-| A pressed piano key: its channel's colour, and a black key's a good deal darker so it
doesn't stand out more than a white one.
-}
midiPressedKeyColor : { channel : Int, blackKey : Bool } -> Color
midiPressedKeyColor { channel, blackKey } =
    midiChannelShade
        (if blackKey then
            0.55

         else
            1
        )
        channel


{-| The outline of a note in the roll: its colour, darker.
-}
midiNoteBorderColor : Int -> Color
midiNoteBorderColor channel =
    midiChannelShade 0.45 channel


{-| A note in the lane of a pressed key: its channel's colour at full strength, brighter.
-}
midiLitNoteColor : Int -> Color
midiLitNoteColor channel =
    midiChannelShade 1.2 channel


{-| The outline of a note that is lit up: lighter still.
-}
midiLitNoteBorderColor : Int -> Color
midiLitNoteBorderColor channel =
    midiChannelShade 1.7 channel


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


{-| The MIDI app's piano keys, white (True) or black, when not pressed.
-}
midiKeyColor : Bool -> Color
midiKeyColor white_ =
    if white_ then
        rgb255 226 222 216

    else
        rgb255 24 22 21


{-| The MIDI app's piano roll behind the notes: the lanes of the white keys, of the black
keys (a little darker), and the lines between octaves and each second.
-}
midiRollColor : { blackLane : Bool, line : Bool } -> Color
midiRollColor { blackLane, line } =
    if line then
        rgb255 62 58 55

    else if blackLane then
        rgb255 26 24 23

    else
        rgb255 34 32 30


{-| The MIDI app's start point (where Space goes back to), a line across the roll.
-}
midiStartPointColor : Color
midiStartPointColor =
    rgb255 240 190 60


{-| The Chess app's board: its dark and light squares.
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


{-| The Go app's board: its wood.
-}
goBoardColor : Color
goBoardColor =
    rgb255 196 160 104


{-| The board's grid and marked points.
-}
goLineColor : Color
goLineColor =
    rgb255 76 58 36


{-| A black stone.
-}
goBlackStoneColor : Color
goBlackStoneColor =
    rgb255 42 42 46


{-| The rim of a black stone.
-}
goBlackStoneEdgeColor : Color
goBlackStoneEdgeColor =
    rgb255 16 16 18


{-| The light on a black stone.
-}
goBlackStoneShineColor : Color
goBlackStoneShineColor =
    rgb255 82 82 90


{-| A white stone.
-}
goWhiteStoneColor : Color
goWhiteStoneColor =
    rgb255 232 229 220


{-| The rim of a white stone.
-}
goWhiteStoneEdgeColor : Color
goWhiteStoneEdgeColor =
    rgb255 130 122 108


{-| The light on a white stone.
-}
goWhiteStoneShineColor : Color
goWhiteStoneShineColor =
    rgb255 255 255 252


{-| The dot on the last stone played.
-}
goMarkColor : Color
goMarkColor =
    rgb255 210 70 50


{-| The dot on the point of a hint.
-}
goHintColor : Color
goHintColor =
    rgba255 60 130 220 220


{-| The Game Boy app's screen: its four shades, from 0, the lightest, to 3. The brightness and
the contrast are 0 to 1, and at 0.5 the shades are as they are here.
-}
gameBoyShade : { a | brightness : Float, contrast : Float } -> Int -> Color
gameBoyShade { brightness, contrast } shade =
    let
        adjust : Int -> Int
        adjust channel =
            -- From a third to three times as far from the middle, then up or down by up to half.
            round (127.5 + (toFloat channel - 127.5) * 3 ^ (2 * contrast - 1) + (brightness - 0.5) * 255)

        adjusted : Int -> Int -> Int -> Color
        adjusted r g b =
            rgb255 (adjust r) (adjust g) (adjust b)
    in
    case shade of
        0 ->
            adjusted 224 232 200

        1 ->
            adjusted 154 172 122

        2 ->
            adjusted 84 104 76

        _ ->
            adjusted 24 32 28


{-| ascii-collab's icon for its highlight tool: three pieces of writing by three users.
-}
asciiCollabIconRed : Color
asciiCollabIconRed =
    rgb255 0xFE 0x55 0x55


asciiCollabIconPurple : Color
asciiCollabIconPurple =
    rgb255 0x73 0x44 0x9E


asciiCollabIconGreen : Color
asciiCollabIconGreen =
    rgb255 0x09 0xDC 0x95


{-| A link on ascii-collab's grid, while the mouse is over it.
-}
asciiCollabLinkColor : Color
asciiCollabLinkColor =
    rgb255 0 0 255


{-| Over ascii-collab's grid while its form for email notifications is in front of it.
-}
asciiCollabShade : Color
asciiCollabShade =
    rgba255 0 0 0 128


{-| Behind the at-chat message a reply is being written to, or that was jumped to.
-}
atChatHighlightColor : Color
atChatHighlightColor =
    rgb255 58 70 92


{-| Behind code, spoilers and mentions while a message is typed in at-chat.
-}
inputCodeColor : Color
inputCodeColor =
    rgb255 44 42 50


inputSpoilerColor : Color
inputSpoilerColor =
    rgb255 72 67 62


inputMentionColor : Color
inputMentionColor =
    rgb255 38 46 92


{-| Behind an at-chat message that mentions this user.
-}
atChatMentionColor : Color
atChatMentionColor =
    rgb255 74 62 34


{-| at-chat's count of unread mentions and direct messages, and the line over new messages.
-}
atChatBadgeColor : Color
atChatBadgeColor =
    rgb255 214 64 58


{-| Behind the initials of an at-chat guild or person without a picture (at-chat's
secondary gray).
-}
atChatIconColor : Color
atChatIconColor =
    rgb255 72 68 64
