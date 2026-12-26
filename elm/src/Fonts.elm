module Fonts exposing (File(..), Glyph, Sized, advances, ascent, asciiKerning, descent, firstEmojiCode, glyph, has, pixels, sized, strikethrough, underline)

{-| The fonts that text is drawn with (the files in elm/assets/Fonts), and drawing their glyphs.

Noto Sans has the Latin, Greek and Cyrillic letters, in four styles. For characters it doesn't have there
are a font with Chinese and Japanese and one with Korean, in one style, which every style uses.

Sprite lays text out with `glyph`, which says how wide a character is and what box it's drawn in, for
which nothing is drawn yet. The first time a glyph is on the screen ImageCache draws it (`pixels`) and puts it
in the texture atlas.

All widths are in 1/1000 em, whatever the font's own units.

-}

import Array exposing (Array)
import Assets.Fonts
import Bytes exposing (Bytes)
import FlatArray exposing (FlatArray)
import GlyphDraw
import LargeData exposing (LargeData)
import TrueType


type File
    = Regular
    | Bold
    | Italic
    | BoldItalic
    | Chinese
    | Korean


{-| A character as text shows it: how far it moves the pen, and the box it is in, from the pen on the baseline
in pixels (0 wide for one that shows nothing). `key` says which pixels go there, for `pixels`: the glyph
is drawn at each of `copies` places within a pixel, whose keys follow each other.
-}
type alias Glyph =
    { key : Int, left : Int, top : Int, width : Int, height : Int, advance : Int, copies : Int }


{-| How many times a glyph of Noto Sans is drawn, each time shifted 1/copies of a pixel more to the right, so
that letters are as far apart as the font says, not a whole number of pixels. Chinese, Japanese and Korean
ones are drawn once: they are all as wide as the text's size, so they start at whole pixels anyway.
-}
copies : Int
copies =
    4



-- FILES


{-| A font read from its file. `boxes` is empty for the big ones, which would take long to read: all their
glyphs are taken to fill the square they are designed in.
-}
type alias Loaded =
    { font : TrueType.Font, boxes : FlatArray (Maybe TrueType.Bounds) }


loadSmall : LargeData Bytes -> Maybe Loaded
loadSmall file =
    TrueType.fromFile file |> Maybe.map (\font -> { font = font, boxes = TrueType.allBounds font })


loadBig : LargeData Bytes -> Maybe Loaded
loadBig file =
    TrueType.fromFile file |> Maybe.map (\font -> { font = font, boxes = FlatArray.empty })


regular : Maybe Loaded
regular =
    loadSmall Assets.Fonts.noto_sans_regular_ttf


bold : Maybe Loaded
bold =
    loadSmall Assets.Fonts.noto_sans_bold_ttf


italic : Maybe Loaded
italic =
    loadSmall Assets.Fonts.noto_sans_italic_ttf


boldItalic : Maybe Loaded
boldItalic =
    loadSmall Assets.Fonts.noto_sans_bold_italic_ttf


chinese : Maybe Loaded
chinese =
    loadBig Assets.Fonts.noto_sans_chinese_ttf


korean : Maybe Loaded
korean =
    loadBig Assets.Fonts.noto_sans_korean_ttf


loaded : File -> Maybe Loaded
loaded file =
    case file of
        Regular ->
            regular

        Bold ->
            bold

        Italic ->
            italic

        BoldItalic ->
            boldItalic

        Chinese ->
            chinese

        Korean ->
            korean


{-| Each file's number in keys.
-}
fileNumber : File -> Int
fileNumber file =
    case file of
        Regular ->
            0

        Bold ->
            1

        Italic ->
            2

        BoldItalic ->
            3

        Chinese ->
            4

        Korean ->
            5


fileFromNumber : Int -> File
fileFromNumber number =
    case number of
        1 ->
            Bold

        2 ->
            Italic

        3 ->
            BoldItalic

        4 ->
            Chinese

        5 ->
            Korean

        _ ->
            Regular



-- CHARACTERS


{-| A glyph of one of the files, as one number: the file's number \* 65536 + the glyph's.
-}
type alias FileGlyph =
    Int


{-| The glyph for a character: from the file, or else from the ones every style uses.
-}
find : File -> Int -> Maybe FileGlyph
find file code =
    case findIn file code of
        Just found ->
            Just found

        Nothing ->
            case findIn Chinese code of
                Just found ->
                    Just found

                Nothing ->
                    findIn Korean code


findIn : File -> Int -> Maybe FileGlyph
findIn file code =
    loaded file
        |> Maybe.andThen (\{ font } -> TrueType.glyphOf (Char.fromCode code) font)
        |> Maybe.map (\glyph_ -> fileNumber file * 65536 + glyph_)


{-| `find` for the characters below 2^16, -1 for one there is no glyph for: looking one up in the fonts'
own tables takes many times longer, and laying text out does it for every character.
-}
type alias Found =
    FlatArray Int


makeFound : File -> Found
makeFound file =
    FlatArray.initialize 65536 (\code -> find file code |> Maybe.withDefault -1)


regularFound : Found
regularFound =
    makeFound Regular


boldFound : Found
boldFound =
    makeFound Bold


italicFound : Found
italicFound =
    makeFound Italic


boldItalicFound : Found
boldItalicFound =
    makeFound BoldItalic


foundIn : File -> Found
foundIn file =
    case file of
        Regular ->
            regularFound

        Bold ->
            boldFound

        Italic ->
            italicFound

        BoldItalic ->
            boldItalicFound

        Chinese ->
            regularFound

        Korean ->
            regularFound


{-| The glyph for a character, the question mark's if there is none.
-}
fileGlyph : File -> Int -> FileGlyph
fileGlyph file code =
    case FlatArray.get code (foundIn file) of
        Just glyph_ ->
            if glyph_ < 0 then
                missing file

            else
                glyph_

        Nothing ->
            find file code |> Maybe.withDefault (missing file)


missing : File -> FileGlyph
missing file =
    FlatArray.get (Char.toCode '?') (foundIn file) |> Maybe.withDefault 0


{-| How far each character below 2^16 moves the pen, whatever the size.
-}
advances : File -> FlatArray Int
advances file =
    FlatArray.map
        (\glyph_ ->
            advance
                (if glyph_ < 0 then
                    missing file

                 else
                    glyph_
                )
        )
        (foundIn file)


advance : FileGlyph -> Int
advance both =
    case loaded (fileFromNumber (both // 65536)) of
        Just { font } ->
            if font.unitsPerEm == 1000 then
                TrueType.advance (modBy 65536 both) font

            else
                TrueType.advance (modBy 65536 both) font * 1000 // font.unitsPerEm

        Nothing ->
            0


{-| Whether there is a glyph for a character.
-}
has : Char -> Bool
has char =
    case FlatArray.get (Char.toCode char) regularFound of
        Just glyph_ ->
            glyph_ >= 0

        Nothing ->
            find Regular (Char.toCode char) /= Nothing


{-| Symbols from here on that are emoji too are shown as emoji, though the fonts have plain ones of some:
"™" for one. Before it are only "©", "®" and the digits.
-}
firstEmojiCode : Int
firstEmojiCode =
    0x2000



-- LAYING OUT


{-| A font at a size, ready to lay text out with.
-}
type alias Sized =
    { file : File
    , size : Int

    -- The glyphs of the characters from 0 on that are used most.
    , common : FlatArray Glyph
    }


{-| Up to here is Latin, Greek and Cyrillic.
-}
commonCodes : Int
commonCodes =
    0x0530


makeSized : File -> Int -> Sized
makeSized file size =
    { file = file
    , size = size
    , common = FlatArray.initialize commonCodes (\code -> makeGlyph size (fileGlyph file code))
    }


{-| A file at a size (pixels to the em). The sizes that text has are only made once.
-}
sized : File -> Int -> Sized
sized file size =
    let
        style : Int
        style =
            fileNumber file
    in
    case Array.get (style * List.length textSizes + sizeIndex size) allSized of
        Just made ->
            if made.size == size then
                made

            else
                { file = file, size = size, common = FlatArray.empty }

        Nothing ->
            { file = file, size = size, common = FlatArray.empty }


sizeIndex : Int -> Int
sizeIndex size =
    if size <= 16 then
        0

    else if size <= 24 then
        1

    else if size <= 32 then
        2

    else if size <= 48 then
        3

    else if size <= 64 then
        4

    else
        5


{-| The sizes of `Sprite.FontSize` at UI scale 1 and 2, in the order `sizeIndex` has them.
-}
textSizes : List Int
textSizes =
    [ 16, 24, 32, 48, 64, 128 ]


{-| Each style at each of the `textSizes`, in the order `sized` looks for them.
-}
allSized : Array Sized
allSized =
    List.concatMap (\file -> List.map (makeSized file) textSizes) [ Regular, Bold, Italic, BoldItalic ]
        |> Array.fromList


{-| How a character is shown.
-}
glyph : Sized -> Int -> Glyph
glyph font code =
    case FlatArray.get code font.common of
        Just made ->
            made

        Nothing ->
            makeGlyph font.size (fileGlyph font.file code)


makeGlyph : Int -> FileGlyph -> Glyph
makeGlyph size both =
    let
        file : File
        file =
            fileFromNumber (both // 65536)

        number : Int
        number =
            modBy 65536 both
    in
    case loaded file of
        Just { font, boxes } ->
            let
                { left, top, width, height } =
                    boxOf size file font boxes number
            in
            { key = (both * 256 + size) * 4
            , left = left
            , top = top
            , width = width
            , height = height
            , advance = advance both
            , copies =
                if isBig file then
                    1

                else
                    copies
            }

        Nothing ->
            { key = 0, left = 0, top = 0, width = 0, height = 0, advance = 0, copies = 1 }


isBig : File -> Bool
isBig file =
    fileNumber file >= 4


boxOf : Int -> File -> TrueType.Font -> FlatArray (Maybe TrueType.Bounds) -> Int -> GlyphDraw.Box
boxOf size file font boxes number =
    if isBig file then
        if TrueType.isEmpty number font then
            { left = 0, top = 0, width = 0, height = 0 }

        else
            GlyphDraw.box (fit file size)
                0
                { left = 0
                , right = TrueType.advance number font
                , top = font.unitsPerEm * 88 // 100
                , bottom = -font.unitsPerEm * 12 // 100
                }

    else
        case FlatArray.get number boxes of
            Just (Just bounds) ->
                GlyphDraw.box (fit file size) (toFloat (copies - 1) / toFloat copies) bounds

            _ ->
                { left = 0, top = 0, width = 0, height = 0 }


{-| How far lines reach above the baseline at a size, in whole pixels.
-}
ascent : Int -> Int
ascent size =
    lineEnd .ascent size


{-| How far lines reach below the baseline at a size, in whole pixels.
-}
descent : Int -> Int
descent size =
    lineEnd .descent size


lineEnd : (TrueType.Font -> Int) -> Int -> Int
lineEnd side size =
    case regular of
        Just { font } ->
            ceiling (toFloat (side font * size) / toFloat font.unitsPerEm)

        Nothing ->
            size


underline : TrueType.Line
underline =
    Maybe.map (\{ font } -> TrueType.underline font) regular |> Maybe.withDefault { middle = 0, thickness = 0 }


strikethrough : TrueType.Line
strikethrough =
    Maybe.map (\{ font } -> TrueType.strikethrough font) regular |> Maybe.withDefault { middle = 0, thickness = 0 }


{-| How much closer (negative) or further apart two ASCII characters go: at first \* 128 + second.
-}
asciiKerning : File -> FlatArray Int
asciiKerning file =
    case loaded file of
        Just { font } ->
            let
                kern : Int -> Int -> Int
                kern =
                    TrueType.kerning font

                -- Nothing for those that show nothing: spaces and control characters.
                glyphs : List (Maybe Int)
                glyphs =
                    List.range 0 127
                        |> List.map
                            (\code ->
                                if code > 32 && code < 127 then
                                    Just (modBy 65536 (fileGlyph file code))

                                else
                                    Nothing
                            )
            in
            List.concatMap
                (\first ->
                    case first of
                        Just firstGlyph ->
                            let
                                after : Int -> Int
                                after =
                                    kern firstGlyph
                            in
                            List.map (\second -> Maybe.map after second |> Maybe.withDefault 0) glyphs

                        Nothing ->
                            List.repeat 128 0
                )
                glyphs
                |> FlatArray.fromList

        Nothing ->
            FlatArray.repeat (128 * 128) 0



-- DRAWING


{-| How a file's glyphs are fitted to the pixels at a size.
-}
fit : File -> Int -> GlyphDraw.Fit
fit file size =
    case Array.get (fileNumber file * List.length textSizes + sizeIndex size) allFits of
        Just made ->
            if made.size == size then
                made.fit

            else
                makeFit file size

        Nothing ->
            makeFit file size


allFits : Array { size : Int, fit : GlyphDraw.Fit }
allFits =
    List.concatMap
        (\file -> List.map (\size -> { size = size, fit = makeFit file size }) textSizes)
        [ Regular, Bold, Italic, BoldItalic, Chinese, Korean ]
        |> Array.fromList


makeFit : File -> Int -> GlyphDraw.Fit
makeFit file size =
    case loaded file of
        Just { font } ->
            if isBig file then
                GlyphDraw.fitStrokes size font

            else
                GlyphDraw.fitLetters size font

        Nothing ->
            { zones = [], down = 1, across = 1 }


{-| Draws the glyph a key stands for (`Glyph.key`, plus which of its copies): its pixels, how much of each is
covered, row by row, with an empty pixel more all around its box.
-}
pixels : Int -> { width : Int, height : Int, pixels : Bytes }
pixels key =
    let
        copy : Int
        copy =
            modBy 4 key

        size : Int
        size =
            modBy 256 (key // 4)

        both : FileGlyph
        both =
            key // 1024

        file : File
        file =
            fileFromNumber (both // 65536)

        number : Int
        number =
            modBy 65536 both
    in
    case loaded file of
        Just { font, boxes } ->
            let
                box : GlyphDraw.Box
                box =
                    boxOf size file font boxes number
            in
            { width = box.width + 2
            , height = box.height + 2
            , pixels =
                GlyphDraw.draw (fit file size)
                    box
                    (toFloat copy / toFloat copies)
                    (TrueType.outline number font)
            }

        Nothing ->
            { width = 0, height = 0, pixels = LargeData.slice 0 0 Assets.Fonts.pixel_font_webp }
