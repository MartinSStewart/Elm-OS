module Emoji exposing (Part, Piece(..), charLength, chunks, mayHaveEmoji, pieces, snap, stepBack, stepForward)

{-| Emoji in text: finding them (`pieces`) and their pictures (`chunks`).

The pictures are Twemoji's, as in at-chat. They are colour pictures, so they are drawn from
the atlas in chunks, as pictures do, rather than on the glyphs' shelves: Sprite lays them out in text, and
ImageCache asks for the ones on screen that aren't in the texture yet.

An emoji is often several characters: a flag is two letters, a family is people held
together by joiners (U+200D), and many are a character followed by a skin tone, or by
U+FE0F, which asks for the picture rather than a plain symbol.

tools/make-emoji.py writes Generated/EmojiList.elm (which emoji there are) and
elm/assets/Emoji: 256 pictures to a file, which starts with where each picture ends (256
big-endian 32-bit numbers, counted from the end of these numbers), then the pictures, each
a 64 x 64 lossless WebP.

-}

import Array exposing (Array)
import Assets.Emoji
import Bitwise
import Bytes exposing (Bytes)
import Bytes.Decode
import Dict exposing (Dict)
import Generated.EmojiList
import Image
import LargeData exposing (LargeData)
import WebP


{-| Text cut up at its emoji. `Emoji` has the emoji's number (its place in EmojiList) and the
characters it is.
-}
type Piece
    = Plain String
    | Emoji Int String


{-| An image chunk's worth of an emoji's picture: the emoji's number, how many pixels
across and down the whole picture is, and which chunk of it (from the top left, row by row).
-}
type alias Part =
    { emoji : Int, size : Int, chunk : Int }



-- FINDING EMOJI


{-| The emoji that can follow from here: the one spelled by the characters so far, if they
are one, and where each next character leads. U+FE0F is left out: `match` skips it.
-}
type Trie
    = Trie (Maybe Int) (Dict Int Trie)


trie : Trie
trie =
    let
        end :
            { codes : List Int, code : Int, index : Int, found : Trie }
            -> { codes : List Int, code : Int, index : Int, found : Trie }
        end state =
            { codes = []
            , code = 0
            , index = state.index + 1
            , found = insert (List.reverse (state.code :: state.codes)) state.index state.found
            }

        step :
            Char
            -> { codes : List Int, code : Int, index : Int, found : Trie }
            -> { codes : List Int, code : Int, index : Int, found : Trie }
        step char state =
            if char == '-' then
                { state | codes = state.code :: state.codes, code = 0 }

            else if char == ' ' || char == '\n' then
                end state

            else
                { state
                    | code =
                        state.code
                            * 16
                            + (if Char.isDigit char then
                                Char.toCode char - 48

                               else
                                Char.toCode char - 87
                              )
                }
    in
    (end
        (String.foldl step { codes = [], code = 0, index = 0, found = Trie Nothing Dict.empty } Generated.EmojiList.all)
    ).found


insert : List Int -> Int -> Trie -> Trie
insert codes emoji (Trie here next) =
    case codes of
        code :: rest ->
            if code == variationSelector then
                insert rest emoji (Trie here next)

            else
                Trie here
                    (Dict.insert code
                        (insert rest emoji (Dict.get code next |> Maybe.withDefault (Trie Nothing Dict.empty)))
                        next
                    )

        [] ->
            Trie (Just emoji) next


{-| U+FE0F, which asks for the character before it to be a picture.
-}
variationSelector : Int
variationSelector =
    0xFE0F


joiner : Int
joiner =
    0x200D


{-| Every emoji has a character from here on (©, ® and the digits are only emoji with one
after them), and few other characters are.
-}
firstEmojiCode : Int
firstEmojiCode =
    0x203C


{-| Quick to ask, for leaving most text alone: False if there is no emoji in it. Not
String.any, which never ends in JavaScript when the text starts with the second half of a
character (as a slice of a text can).
-}
mayHaveEmoji : String -> Bool
mayHaveEmoji string =
    String.foldl (\char found -> found || Char.toCode char >= firstEmojiCode) False string


{-| String.toList, which has the same trouble as String.any.
-}
toChars : String -> List Char
toChars string =
    String.foldl (::) [] string |> List.reverse


{-| Cuts text up at its emoji. A single character that `hasGlyph` says the font can draw
is left as text unless U+FE0F follows it.
-}
pieces : (Char -> Bool) -> String -> List Piece
pieces hasGlyph string =
    if mayHaveEmoji string then
        let
            chars : List Char
            chars =
                toChars string
        in
        piecesHelper (List.length chars) hasGlyph chars [] []

    else
        [ Plain string ]


{-| `plain` is the text since the last emoji, last character first.
-}
piecesHelper : Int -> (Char -> Bool) -> List Char -> List Char -> List Piece -> List Piece
piecesHelper stepsLeft hasGlyph chars plain done =
    if stepsLeft <= 0 then
        List.reverse (addPlain plain done)

    else
        case chars of
            first :: rest ->
                case match hasGlyph chars of
                    Just found ->
                        piecesHelper (stepsLeft - 1)
                            hasGlyph
                            found.rest
                            []
                            (Emoji found.emoji (String.fromList (List.reverse found.taken)) :: addPlain plain done)

                    Nothing ->
                        piecesHelper (stepsLeft - 1) hasGlyph rest (first :: plain) done

            [] ->
                List.reverse (addPlain plain done)


addPlain : List Char -> List Piece -> List Piece
addPlain plain done =
    if List.isEmpty plain then
        done

    else
        Plain (String.fromList (List.reverse plain)) :: done


{-| An emoji at the start of some text: its characters (last first) and the text after it.
-}
type alias Match =
    { emoji : Int, taken : List Char, rest : List Char }


{-| The longest emoji the characters start with.
-}
match : (Char -> Bool) -> List Char -> Maybe Match
match hasGlyph chars =
    case matchHelper trie chars [] Nothing of
        Just found ->
            case found.taken of
                [ only ] ->
                    if hasGlyph only then
                        Nothing

                    else
                        Just found

                _ ->
                    Just found

        Nothing ->
            Nothing


matchHelper : Trie -> List Char -> List Char -> Maybe Match -> Maybe Match
matchHelper (Trie here next) chars taken best =
    let
        best2 : Maybe Match
        best2 =
            case here of
                Just emoji ->
                    Just { emoji = emoji, taken = taken, rest = chars }

                Nothing ->
                    best
    in
    case chars of
        char :: rest ->
            case Dict.get (Char.toCode char) next of
                Just after ->
                    matchHelper after rest (char :: taken) best2

                Nothing ->
                    if List.isEmpty taken then
                        Nothing

                    else if Char.toCode char == variationSelector then
                        matchHelper (Trie here next) rest (char :: taken) best2

                    else if Char.toCode char == joiner && here /= Nothing then
                        -- Joined to something there is no picture of the two of together: the
                        -- joiner goes with this emoji and what follows is drawn next to it.
                        Just { emoji = Maybe.withDefault 0 here, taken = char :: taken, rest = rest }

                    else
                        best2

        [] ->
            best2



-- MOVING THROUGH TEXT


{-| How long a character is in a String (UTF-16), as String.length counts.
-}
charLength : Char -> Int
charLength char =
    if Char.toCode char > 0xFFFF then
        2

    else
        1


{-| Where the caret goes back to from `index`: before a whole emoji, or a character. 0 at
the start.
-}
stepBack : String -> Int -> Int
stepBack string index =
    boundaries string index
        |> List.filter (\at -> at < index)
        |> List.maximum
        |> Maybe.withDefault 0


{-| Where the caret goes on to from `index`: past a whole emoji, or a character. The end of
the text at the end.
-}
stepForward : String -> Int -> Int
stepForward string index =
    boundaries string index
        |> List.filter (\at -> at > index)
        |> List.minimum
        |> Maybe.withDefault (String.length string)


{-| The last place at or before `index` that isn't inside an emoji (or a character).
-}
snap : String -> Int -> Int
snap string index =
    boundaries string index
        |> List.filter (\at -> at <= index)
        |> List.maximum
        |> Maybe.withDefault 0


{-| The places near `index` that aren't inside an emoji. Only the text around it is looked
at, so a long text costs no more than a short one.
-}
boundaries : String -> Int -> List Int
boundaries string index =
    let
        from : Int
        from =
            max 0 (index - 64)

        near : List Char
        near =
            String.slice from (index + 32) string |> toChars

        -- Unless it's the start of the text, the first character may be half of one.
        ( start, whole ) =
            if from == 0 then
                ( 0, near )

            else
                ( from + 1, List.drop 1 near )
    in
    pieces (\_ -> False) (String.fromList whole)
        |> List.foldl
            (\piece state ->
                case piece of
                    Plain plain ->
                        String.foldl (\char ( at, done ) -> ( at + charLength char, at :: done )) state plain

                    Emoji _ emoji ->
                        Tuple.mapFirst ((+) (String.length emoji)) (Tuple.mapSecond ((::) (Tuple.first state)) state)
            )
            ( start, [] )
        |> (\( end, done ) -> end :: done)



-- PICTURES


{-| How many pixels across and down the pictures are.
-}
pictureSize : Int
pictureSize =
    64


picturesPerPage : Int
picturesPerPage =
    256


pages : Array (LargeData Bytes)
pages =
    Array.fromList
        [ Assets.Emoji.page_00_bin
        , Assets.Emoji.page_01_bin
        , Assets.Emoji.page_02_bin
        , Assets.Emoji.page_03_bin
        , Assets.Emoji.page_04_bin
        , Assets.Emoji.page_05_bin
        , Assets.Emoji.page_06_bin
        , Assets.Emoji.page_07_bin
        , Assets.Emoji.page_08_bin
        , Assets.Emoji.page_09_bin
        , Assets.Emoji.page_10_bin
        , Assets.Emoji.page_11_bin
        , Assets.Emoji.page_12_bin
        , Assets.Emoji.page_13_bin
        , Assets.Emoji.page_14_bin
        , Assets.Emoji.page_15_bin
        ]


{-| An emoji's picture as it is in elm/assets/Emoji.
-}
picture : Int -> Maybe WebP.Image
picture emoji =
    let
        index : Int
        index =
            modBy picturesPerPage emoji

        u32 : Bytes.Decode.Decoder Int
        u32 =
            Bytes.Decode.unsignedInt32 Bytes.BE

        -- The end of the picture before it, and its own.
        bounds : Bytes.Decode.Decoder ( Int, Int )
        bounds =
            if index == 0 then
                Bytes.Decode.map (Tuple.pair 0) u32

            else
                Bytes.Decode.map3 (\_ start end -> ( start, end )) (Bytes.Decode.bytes (4 * (index - 1))) u32 u32
    in
    Array.get (emoji // picturesPerPage) pages
        |> Maybe.andThen
            (\page ->
                Bytes.Decode.decode
                    (bounds
                        |> Bytes.Decode.andThen
                            (\( start, end ) ->
                                Bytes.Decode.map2 (\_ file -> file)
                                    (Bytes.Decode.bytes (4 * (picturesPerPage - index - 1) + start))
                                    (Bytes.Decode.bytes (end - start))
                            )
                    )
                    (LargeData.get page)
            )
        |> Maybe.andThen WebP.decode


{-| An emoji's whole picture `size` pixels across and down, as the
image chunks for the atlas.
-}
chunks : Int -> Int -> List ( Part, Bytes )
chunks emoji size =
    let
        across : Int
        across =
            (size + Image.chunkSize - 1) // Image.chunkSize

        pixels : Array Int
        pixels =
            case picture emoji of
                Just image ->
                    shrink size image

                Nothing ->
                    Array.empty

        chunkPixel : Int -> Int -> Int
        chunkPixel chunk i =
            let
                x : Int
                x =
                    modBy across chunk * Image.chunkSize + modBy Image.chunkSize i

                y : Int
                y =
                    chunk // across * Image.chunkSize + i // Image.chunkSize
            in
            if x < size && y < size then
                Array.get (y * size + x) pixels |> Maybe.withDefault 0

            else
                0
    in
    List.range 0 (across * across - 1)
        |> List.map
            (\chunk ->
                ( { emoji = emoji, size = size, chunk = chunk }
                , (Image.chunkFromPixels
                    (Array.initialize (Image.chunkSize * Image.chunkSize) (chunkPixel chunk))
                  ).pixels
                )
            )


{-| The picture at `size` pixels across and down, row by row, each 0xRRGGBBAA: every pixel is
the average of the part of the picture it covers.
-}
shrink : Int -> WebP.Image -> Array Int
shrink size image =
    let
        -- The picture's pixels that pixel `n` of the small one covers, across or down, each
        -- with how much of it (out of `size`).
        covered : Array (List ( Int, Int ))
        covered =
            Array.initialize size
                (\n ->
                    List.range (n * pictureSize // size) (((n + 1) * pictureSize - 1) // size)
                        |> List.map
                            (\p ->
                                ( p
                                , min ((p + 1) * size) ((n + 1) * pictureSize) - max (p * size) (n * pictureSize)
                                )
                            )
                )

        coveredBy : Int -> List ( Int, Int )
        coveredBy n =
            Array.get n covered |> Maybe.withDefault []

        -- Colours count as much as they are opaque.
        add : Int -> Int -> { r : Int, g : Int, b : Int, a : Int } -> { r : Int, g : Int, b : Int, a : Int }
        add weight argb sum =
            let
                a : Int
                a =
                    weight * Bitwise.and 255 (Bitwise.shiftRightZfBy 24 argb)
            in
            { r = sum.r + a * Bitwise.and 255 (Bitwise.shiftRightZfBy 16 argb)
            , g = sum.g + a * Bitwise.and 255 (Bitwise.shiftRightZfBy 8 argb)
            , b = sum.b + a * Bitwise.and 255 argb
            , a = sum.a + a
            }

        smallPixel : Int -> Int
        smallPixel i =
            let
                xs : List ( Int, Int )
                xs =
                    coveredBy (modBy size i)

                sum : { r : Int, g : Int, b : Int, a : Int }
                sum =
                    List.foldl
                        (\( y, down ) acc ->
                            List.foldl
                                (\( x, wide ) ->
                                    add
                                        (down * wide)
                                        (Array.get (y * image.width + x) image.argb |> Maybe.withDefault 0)
                                )
                                acc
                                xs
                        )
                        { r = 0, g = 0, b = 0, a = 0 }
                        (coveredBy (i // size))

                average : Int -> Int
                average total =
                    (total + sum.a // 2) // sum.a

                area : Int
                area =
                    pictureSize * pictureSize
            in
            if sum.a == 0 then
                0

            else
                average sum.r * 16777216 + average sum.g * 65536 + average sum.b * 256 + (sum.a + area // 2) // area
    in
    Array.initialize (size * size) smallPixel
