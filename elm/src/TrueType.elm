module TrueType exposing (Bounds, Cmap, Font, Line, Outline, Point, Range, Table, advance, allBounds, bounds, fromFile, glyphOf, isEmpty, kerning, outline, strikethrough, underline)

{-| Reads TrueType font files (elm/assets/Fonts): which glyph a character is, how far it moves
the pen, and its outline. GlyphDraw turns an outline into pixels.

Only what drawing text needs is read, as it's needed: the file stays on the disk
(LargeData), as a font with Chinese in it is 10 MB. The font's own hinting programs, which
bend outlines to fit the pixels, are left alone: GlyphDraw does its own, simpler, fitting.

Everything is in font units, up the page from the baseline.

-}

import Bitwise
import ByteWords
import Bytes exposing (Bytes)
import FlatArray exposing (FlatArray)
import LargeData exposing (LargeData)


{-| A font whose tables of characters, places and widths have been read. `ascent` and `descent` are how far
lines reach above and below the baseline (both positive).
-}
type alias Font =
    { file : LargeData Bytes
    , unitsPerEm : Int
    , glyphCount : Int
    , cmap : Cmap
    , longOffsets : Bool
    , loca : FlatArray Int
    , glyf : Table
    , hmtx : FlatArray Int
    , wideCount : Int
    , ascent : Int
    , descent : Int
    }


type alias Table =
    { at : Int, length : Int }


{-| The table from characters to glyphs, as its ranges of character codes in order.
-}
type alias Cmap =
    FlatArray Range


{-| The characters `first` to `last`. Their glyphs are `listed`, if that isn't empty, and otherwise count
up from `firstGlyph` (modulo 2^16).
-}
type alias Range =
    { first : Int, last : Int, firstGlyph : Int, listed : FlatArray Int }


type alias Point =
    { x : Float, y : Float, onCurve : Bool }


{-| A glyph's closed curves, each its points in order. Two points off the curve next to each other
have one on it halfway between them.
-}
type alias Outline =
    List (List Point)


type alias Bounds =
    { left : Int, bottom : Int, right : Int, top : Int }



-- THE FILE


{-| The font in a file, if it is one that can be read: TrueType outlines and a Unicode table.
-}
fromFile : LargeData Bytes -> Maybe Font
fromFile file =
    let
        words : String -> Maybe (FlatArray Int)
        words name =
            Maybe.map (readTable file) (findTable name file)
    in
    Maybe.map5
        (\head hhea maxp cmap loca ->
            Maybe.map3
                (\hmtx glyf ranges ->
                    { file = file
                    , unitsPerEm = max 1 (u16 18 head)
                    , glyphCount = u16 4 maxp
                    , cmap = ranges
                    , longOffsets = u16 50 head /= 0
                    , loca = loca
                    , glyf = glyf
                    , hmtx = hmtx
                    , wideCount = max 1 (u16 34 hhea)
                    , ascent = i16 4 hhea
                    , descent = negate (i16 6 hhea)
                    }
                )
                (words "hmtx")
                (findTable "glyf" file)
                (cmapRanges cmap)
        )
        (words "head")
        (words "hhea")
        (words "maxp")
        (words "cmap")
        (words "loca")
        |> Maybe.andThen identity


{-| Where one of the file's tables is. It starts with a list of them, each named by four letters.
-}
findTable : String -> LargeData Bytes -> Maybe Table
findTable name file =
    let
        count : Int
        count =
            u16 4 (ByteWords.fromBytes (LargeData.slice 0 12 file))

        list : FlatArray Int
        list =
            ByteWords.fromBytes (LargeData.slice 12 (12 + 16 * count) file)

        code : Int
        code =
            String.foldl (\char sum -> sum * 256 + Char.toCode char) 0 name
    in
    List.range 0 (count - 1)
        |> List.filter (\i -> u32 (16 * i) list == code)
        |> List.head
        |> Maybe.map (\i -> { at = u32 (16 * i + 8) list, length = u32 (16 * i + 12) list })


readTable : LargeData Bytes -> Table -> FlatArray Int
readTable file table =
    ByteWords.fromBytes (LargeData.slice table.at (table.at + table.length) file)


u8 : Int -> FlatArray Int -> Int
u8 =
    ByteWords.byteAt


u16 : Int -> FlatArray Int -> Int
u16 at words =
    u8 at words * 256 + u8 (at + 1) words


i16 : Int -> FlatArray Int -> Int
i16 at words =
    let
        value : Int
        value =
            u16 at words
    in
    if value >= 32768 then
        value - 65536

    else
        value


u32 : Int -> FlatArray Int -> Int
u32 at words =
    u16 at words * 65536 + u16 (at + 2) words



-- CHARACTERS


{-| The biggest Unicode table's ranges: format 12 has every character, format 4 those below 2^16.
-}
cmapRanges : FlatArray Int -> Maybe Cmap
cmapRanges words =
    let
        tables : List ( Int, Int )
        tables =
            List.range 0 (u16 2 words - 1)
                |> List.map
                    (\i ->
                        let
                            at : Int
                            at =
                                u32 (4 + 8 * i + 4) words
                        in
                        ( u16 at words, at )
                    )

        first : Int -> Maybe Int
        first format =
            List.filter (\( format_, _ ) -> format_ == format) tables |> List.head |> Maybe.map Tuple.second
    in
    case first 12 of
        Just at ->
            Just (FlatArray.initialize (u32 (at + 12) words) (groupRange words at))

        Nothing ->
            Maybe.map (\at -> FlatArray.initialize (u16 (at + 6) words // 2) (segmentRange words at)) (first 4)


groupRange : FlatArray Int -> Int -> Int -> Range
groupRange words at i =
    let
        group : Int
        group =
            at + 16 + 12 * i
    in
    { first = u32 group words
    , last = u32 (group + 4) words
    , firstGlyph = u32 (group + 8) words
    , listed = FlatArray.empty
    }


segmentRange : FlatArray Int -> Int -> Int -> Range
segmentRange words at i =
    let
        -- Four lists one after another, with two bytes of padding after the first.
        size : Int
        size =
            u16 (at + 6) words

        entry : Int -> Int
        entry list =
            at + 14 + list * size + 2 * i + min 1 list * 2

        first : Int
        first =
            u16 (entry 1) words

        last : Int
        last =
            u16 (entry 0) words

        delta : Int
        delta =
            u16 (entry 2) words

        -- Counted from where it is itself.
        offset : Int
        offset =
            u16 (entry 3) words
    in
    if offset == 0 then
        { first = first, last = last, firstGlyph = first + delta, listed = FlatArray.empty }

    else
        { first = first
        , last = last
        , firstGlyph = 0
        , listed =
            FlatArray.initialize (last - first + 1)
                (\n ->
                    case u16 (entry 3 + offset + 2 * n) words of
                        0 ->
                            0

                        glyph ->
                            modBy 65536 (glyph + delta)
                )
        }


{-| The glyph for a character, if the font has one.
-}
glyphOf : Char -> Font -> Maybe Int
glyphOf char font =
    let
        code : Int
        code =
            Char.toCode char

        lastOf : Int -> Int
        lastOf i =
            FlatArray.get i font.cmap |> Maybe.map .last |> Maybe.withDefault 0
    in
    case
        firstWhere (\i -> lastOf i >= code) (FlatArray.length font.cmap)
            |> Maybe.andThen (\i -> FlatArray.get i font.cmap)
    of
        Just found ->
            if code < found.first then
                Nothing

            else
                let
                    glyph : Int
                    glyph =
                        if FlatArray.isEmpty found.listed then
                            modBy 65536 (found.firstGlyph + code - found.first)

                        else
                            FlatArray.get (code - found.first) found.listed |> Maybe.withDefault 0
                in
                if glyph == 0 then
                    Nothing

                else
                    Just glyph

        Nothing ->
            Nothing



-- GLYPHS


{-| How far a glyph moves the pen.
-}
advance : Int -> Font -> Int
advance glyph font =
    -- The glyphs after the last one listed are all as wide as it.
    u16 (4 * min glyph (font.wideCount - 1)) font.hmtx


{-| Where a glyph's outline is in the `glyf` table: Nothing for one that shows nothing, such as a space.
-}
glyphPlace : Int -> Font -> Maybe { start : Int, end : Int }
glyphPlace glyph font =
    let
        offset : Int -> Int
        offset i =
            if font.longOffsets then
                u32 (4 * i) font.loca

            else
                2 * u16 (2 * i) font.loca

        start : Int
        start =
            offset glyph

        end : Int
        end =
            offset (glyph + 1)
    in
    if glyph < 0 || glyph >= font.glyphCount || end <= start then
        Nothing

    else
        Just { start = start, end = end }


{-| Whether a glyph shows nothing, such as a space.
-}
isEmpty : Int -> Font -> Bool
isEmpty glyph font =
    glyphPlace glyph font == Nothing


glyphBytes : Int -> Font -> Maybe (FlatArray Int)
glyphBytes glyph font =
    glyphPlace glyph font
        |> Maybe.map
            (\{ start, end } ->
                ByteWords.fromBytes (LargeData.slice (font.glyf.at + start) (font.glyf.at + end) font.file)
            )


{-| The box a glyph's outline is in.
-}
bounds : Int -> Font -> Maybe Bounds
bounds glyph font =
    Maybe.map (boundsAt 0) (glyphBytes glyph font)


{-| Every glyph's `bounds`, by its number. This reads all the outlines, so it's only for small fonts.
-}
allBounds : Font -> FlatArray (Maybe Bounds)
allBounds font =
    let
        words : FlatArray Int
        words =
            readTable font.file font.glyf
    in
    FlatArray.initialize font.glyphCount
        (\glyph -> Maybe.map (\{ start } -> boundsAt start words) (glyphPlace glyph font))


boundsAt : Int -> FlatArray Int -> Bounds
boundsAt at words =
    { left = i16 (at + 2) words, bottom = i16 (at + 4) words, right = i16 (at + 6) words, top = i16 (at + 8) words }


{-| A glyph's outline.
-}
outline : Int -> Font -> Outline
outline glyph font =
    outlineHelper 6 glyph font


{-| `depth` is how much deeper glyphs may be made of other glyphs.
-}
outlineHelper : Int -> Int -> Font -> Outline
outlineHelper depth glyph font =
    case glyphBytes glyph font of
        Just words ->
            let
                curves : Int
                curves =
                    i16 0 words
            in
            if curves >= 0 then
                simpleOutline curves words

            else if depth <= 0 then
                []

            else
                parts 64 10 words []
                    |> List.concatMap
                        (\part -> List.map (List.map (place part)) (outlineHelper (depth - 1) part.glyph font))

        Nothing ->
            []


{-| Another glyph that a glyph shows, such as the letter or the accent of "é", how its points are turned
and stretched, and how far they are moved after that.

The numbers rather than a function from point to point: one made in `parts`, a loop once compiled to
JavaScript, would use the last part's numbers for them all.

-}
type alias Part =
    { glyph : Int, xx : Float, xy : Float, yx : Float, yy : Float, dx : Float, dy : Float }


place : Part -> Point -> Point
place part p =
    { p | x = p.x * part.xx + p.y * part.yx + part.dx, y = p.x * part.xy + p.y * part.yy + part.dy }


parts : Int -> Int -> FlatArray Int -> List Part -> List Part
parts partsLeft at words done =
    if partsLeft <= 0 then
        List.reverse done

    else
        let
            flags : Int
            flags =
                u16 at words

            has : Int -> Bool
            has bit =
                Bitwise.and bit flags /= 0

            i8 : Int -> Int
            i8 i =
                let
                    value : Int
                    value =
                        u8 i words
                in
                if value >= 128 then
                    value - 256

                else
                    value

            ( x, y, scaleAt ) =
                if has 1 then
                    ( i16 (at + 4) words, i16 (at + 6) words, at + 8 )

                else
                    ( i8 (at + 4), i8 (at + 5), at + 6 )

            -- Without this bit they are which points to put on top of each other, which the fonts here
            -- don't use.
            offset : Int -> Float
            offset value =
                if has 2 then
                    toFloat value

                else
                    0

            fraction : Int -> Float
            fraction index =
                toFloat (i16 (scaleAt + 2 * index) words) / 16384

            ( scale, next ) =
                if has 8 then
                    ( { xx = fraction 0, xy = 0, yx = 0, yy = fraction 0 }, scaleAt + 2 )

                else if has 64 then
                    ( { xx = fraction 0, xy = 0, yx = 0, yy = fraction 1 }, scaleAt + 4 )

                else if has 128 then
                    ( { xx = fraction 0, xy = fraction 1, yx = fraction 2, yy = fraction 3 }, scaleAt + 8 )

                else
                    ( { xx = 1, xy = 0, yx = 0, yy = 1 }, scaleAt )

            part : Part
            part =
                { glyph = u16 (at + 2) words
                , xx = scale.xx
                , xy = scale.xy
                , yx = scale.yx
                , yy = scale.yy
                , dx = offset x
                , dy = offset y
                }
        in
        if has 32 then
            parts (partsLeft - 1) next words (part :: done)

        else
            List.reverse (part :: done)


simpleOutline : Int -> FlatArray Int -> Outline
simpleOutline curves words =
    let
        ends : List Int
        ends =
            List.map (\i -> u16 (10 + 2 * i) words) (List.range 0 (curves - 1))

        count : Int
        count =
            1 + (List.maximum ends |> Maybe.withDefault -1)

        flagsAt : Int
        flagsAt =
            12 + 2 * curves + u16 (10 + 2 * curves) words

        ( flags, xAt ) =
            readFlags count flagsAt words []

        ( xs, yAt ) =
            readCoordinates 2 16 xAt words flags

        ( ys, _ ) =
            readCoordinates 4 32 yAt words flags

        points : List Point
        points =
            List.map3 (\flag x y -> { x = toFloat x, y = toFloat y, onCurve = Bitwise.and 1 flag == 1 }) flags xs ys
    in
    List.foldl
        (\end ( start, left, done ) ->
            ( end + 1, List.drop (end + 1 - start) left, List.take (end + 1 - start) left :: done )
        )
        ( 0, points, [] )
        ends
        |> (\( _, _, done ) -> List.reverse done)


{-| `left` more flags, one a point, last first in `done`, and where they end. A flag with bit 8 is
followed by how many more times it counts.
-}
readFlags : Int -> Int -> FlatArray Int -> List Int -> ( List Int, Int )
readFlags left at words done =
    if left <= 0 then
        ( List.reverse done, at )

    else
        let
            flag : Int
            flag =
                u8 at words
        in
        if Bitwise.and 8 flag == 0 then
            readFlags (left - 1) (at + 1) words (flag :: done)

        else
            let
                more : Int
                more =
                    min (left - 1) (u8 (at + 1) words)
            in
            readFlags (left - 1 - max 0 more) (at + 2) words (List.repeat (more + 1) flag ++ done)


{-| The points' places across or down, each saved as how far it is from the one before, and where they end.
A flag with the `short` bit has it in one byte, whose sign is the `same` bit; otherwise the `same` bit says
it's 0.
-}
readCoordinates : Int -> Int -> Int -> FlatArray Int -> List Int -> ( List Int, Int )
readCoordinates short same start words flags =
    List.foldl
        (\flag ( value, at, done ) ->
            let
                sameSet : Bool
                sameSet =
                    Bitwise.and same flag /= 0

                ( next, after ) =
                    if Bitwise.and short flag /= 0 then
                        if sameSet then
                            ( value + u8 at words, at + 1 )

                        else
                            ( value - u8 at words, at + 1 )

                    else if sameSet then
                        ( value, at )

                    else
                        ( value + i16 at words, at + 2 )
            in
            ( next, after, next :: done )
        )
        ( 0, start, [] )
        flags
        |> (\( _, at, done ) -> ( List.reverse done, at ))



-- LINES


{-| A line drawn across text: how far its middle is above the baseline (negative is below) and how thick
it is.
-}
type alias Line =
    { middle : Int, thickness : Int }


{-| Where the font puts an underline.
-}
underline : Font -> Line
underline font =
    case Maybe.map (readTable font.file) (findTable "post" font.file) of
        Just words ->
            lineBelow (i16 8 words) (i16 10 words)

        Nothing ->
            lineBelow (-font.unitsPerEm // 10) (font.unitsPerEm // 20)


{-| Where the font puts a line through text.
-}
strikethrough : Font -> Line
strikethrough font =
    case Maybe.map (readTable font.file) (findTable "OS/2" font.file) of
        Just words ->
            lineBelow (i16 28 words) (i16 26 words)

        Nothing ->
            lineBelow (font.unitsPerEm // 3) (font.unitsPerEm // 20)


{-| Fonts say where the top of a line is.
-}
lineBelow : Int -> Int -> Line
lineBelow top thickness =
    { middle = top - thickness // 2, thickness = thickness }



-- KERNING


{-| How much closer (negative) or further apart than their widths say two glyphs go, for one after
another. Give it the first, and use what it gives for every second one: finding the first is the slow part.
-}
kerning : Font -> Int -> Int -> Int
kerning font =
    case Maybe.map (readTable font.file) (findTable "GPOS" font.file) of
        Just words ->
            let
                lookups : List (List Int)
                lookups =
                    kerningLookups words
            in
            \first ->
                let
                    pairs : List (List (Int -> Maybe Int))
                    pairs =
                        List.map (List.filterMap (pairsAfter words first)) lookups
                in
                \second ->
                    -- In each lookup only the first table that knows the pair counts.
                    List.foldl
                        (\tables sum ->
                            sum + (List.filterMap (\table -> table second) tables |> List.head |> Maybe.withDefault 0)
                        )
                        0
                        pairs

        Nothing ->
            \_ _ -> 0


{-| Where the tables of pairs of each lookup are that the font uses for kerning the Latin script (its "kern"
feature).
-}
kerningLookups : FlatArray Int -> List (List Int)
kerningLookups words =
    let
        -- A list of tagged offsets: how many there are, then a four letter tag and an offset for each.
        tagged : Int -> List { tag : Int, at : Int }
        tagged at =
            List.range 0 (u16 at words - 1)
                |> List.map (\i -> { tag = u32 (at + 2 + 6 * i) words, at = u16 (at + 6 + 6 * i) words })

        numbers : Int -> List Int
        numbers at =
            List.range 1 (u16 at words) |> List.map (\i -> u16 (at + 2 * i) words)

        scriptsAt : Int
        scriptsAt =
            u16 4 words

        featuresAt : Int
        featuresAt =
            u16 6 words

        lookupsAt : Int
        lookupsAt =
            u16 8 words

        latin : List Int
        latin =
            List.filter (\script -> script.tag == 0x6C61746E) (tagged scriptsAt)
                |> List.map (\script -> scriptsAt + script.at)

        -- The script's features when the language isn't known.
        features : List Int
        features =
            List.concatMap (\script -> numbers (script + u16 script words + 4)) latin

        kern : List Int
        kern =
            tagged featuresAt
                |> List.indexedMap Tuple.pair
                |> List.filter (\( i, feature ) -> feature.tag == 0x6B65726E && List.member i features)
                |> List.concatMap (\( _, feature ) -> numbers (featuresAt + feature.at + 2))

        tables : Int -> List Int
        tables index =
            let
                lookup : Int
                lookup =
                    lookupsAt + u16 (lookupsAt + 2 + 2 * index) words

                each : List Int
                each =
                    List.map ((+) lookup) (numbers (lookup + 4))
            in
            case u16 lookup words of
                2 ->
                    each

                9 ->
                    -- The same, somewhere further than an offset reaches.
                    List.filter (\at -> u16 (at + 2) words == 2) each |> List.map (\at -> at + u32 (at + 4) words)

                _ ->
                    []
    in
    List.map tables (List.sort kern)


{-| What a table of pairs says about the glyphs after `first`, if it's about `first` at all.
-}
pairsAfter : FlatArray Int -> Int -> Int -> Maybe (Int -> Maybe Int)
pairsAfter words first at =
    let
        -- How many bytes there are of what's changed for one glyph: two for each bit.
        size : Int -> Int
        size format =
            2 * List.sum (List.map (\bit -> modBy 2 (format // bit)) [ 1, 2, 4, 8, 16, 32, 64, 128 ])

        firstFormat : Int
        firstFormat =
            u16 (at + 4) words

        -- The first glyph's advance, after the changes to where it is.
        value : Int -> Int
        value from =
            if modBy 2 (firstFormat // 4) == 1 then
                i16 (from + size (modBy 4 firstFormat)) words

            else
                0

        both : Int
        both =
            size firstFormat + size (u16 (at + 6) words)
    in
    coverageIndex words first (at + u16 (at + 2) words)
        |> Maybe.map
            (\index ->
                if u16 at words == 1 then
                    let
                        set : Int
                        set =
                            at + u16 (at + 10 + 2 * index) words
                    in
                    \second ->
                        firstWhere (\i -> u16 (set + 2 + i * (2 + both)) words >= second) (u16 set words)
                            |> Maybe.andThen
                                (\i ->
                                    if u16 (set + 2 + i * (2 + both)) words == second then
                                        Just (value (set + 4 + i * (2 + both)))

                                    else
                                        Nothing
                                )

                else
                    let
                        row : Int
                        row =
                            at + 16 + classOf words first (at + u16 (at + 8) words) * u16 (at + 14) words * both

                        classesAt : Int
                        classesAt =
                            at + u16 (at + 10) words
                    in
                    \second -> Just (value (row + classOf words second classesAt * both))
            )


{-| A glyph's place in a list of glyphs, saved one by one (format 1) or as ranges.
-}
coverageIndex : FlatArray Int -> Int -> Int -> Maybe Int
coverageIndex words glyph at =
    if u16 at words == 1 then
        firstWhere (\i -> u16 (at + 4 + 2 * i) words >= glyph) (u16 (at + 2) words)
            |> Maybe.andThen
                (\i ->
                    if u16 (at + 4 + 2 * i) words == glyph then
                        Just i

                    else
                        Nothing
                )

    else
        rangeOf words glyph (at + 2)
            |> Maybe.map (\range -> u16 (range + 4) words + glyph - u16 range words)


{-| A glyph's class: 0 unless the table says otherwise, for each glyph from one on (format 1) or as ranges.
-}
classOf : FlatArray Int -> Int -> Int -> Int
classOf words glyph at =
    if u16 at words == 1 then
        let
            i : Int
            i =
                glyph - u16 (at + 2) words
        in
        if i >= 0 && i < u16 (at + 4) words then
            u16 (at + 6 + 2 * i) words

        else
            0

    else
        rangeOf words glyph (at + 2)
            |> Maybe.map (\range -> u16 (range + 4) words)
            |> Maybe.withDefault 0


{-| Where the range is that a glyph is in: `at` has how many there are, and then for each its first and last
glyph and another number.
-}
rangeOf : FlatArray Int -> Int -> Int -> Maybe Int
rangeOf words glyph at =
    firstWhere (\i -> u16 (at + 4 + 6 * i) words >= glyph) (u16 at words)
        |> Maybe.map (\i -> at + 2 + 6 * i)
        |> Maybe.andThen
            (\range ->
                if u16 range words <= glyph then
                    Just range

                else
                    Nothing
            )


{-| The first of the numbers from 0 up to `count` that `isPast` holds for, when it holds for all after it.
-}
firstWhere : (Int -> Bool) -> Int -> Maybe Int
firstWhere isPast count =
    let
        found : Int
        found =
            firstWhereHelper 32 isPast 0 count
    in
    if found < count then
        Just found

    else
        Nothing


firstWhereHelper : Int -> (Int -> Bool) -> Int -> Int -> Int
firstWhereHelper stepsLeft isPast low high =
    if stepsLeft <= 0 || low >= high then
        low

    else
        let
            middle : Int
            middle =
                low + (high - low) // 2
        in
        if isPast middle then
            firstWhereHelper (stepsLeft - 1) isPast low middle

        else
            firstWhereHelper (stepsLeft - 1) isPast (middle + 1) high
