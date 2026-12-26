module TextInputMultiline exposing
    ( Content(..)
    , Model
    , Segment
    , Style
    , init
    , keyMsg
    , lineAndColumn
    , mouseDown
    , mouseDownMove
    , mouseUp
    , overScrollbar
    , paste
    , replaceText
    , rich
    , scroll
    , size
    , view
    , withState
    , withText
    )

{-| A text box with many lines, for the text editor: TextInput's model (text, cursor,
selection, undo and redo) with keys that move between lines, a scroll position, and a view
that draws only the lines that fit.

Enter starts a new line, Tab types four spaces, Up and Down keep the cursor near the same
column (in pixels, since Noto Sans is proportional), Home and End go to the ends of the
line (with Ctrl, of the text), Page Up and Page Down move a box at a time, and Ctrl with
Left, Right, Backspace or Delete works a word at a time. Shift with any move selects.
Everything else (typing, Ctrl+A, C, X, Z, Y, Backspace, Delete, Left, Right) is
TextInput's.

In the pixel font (`Sprite.Mono`) long lines wrap at the box's edge, wherever a row is
full (not between words, as viewports wrap the pixel font too), and every row a line wraps
onto starts with a faint `Sprite.wrapMarker`. The marker is only drawn: it isn't in the text, and the cursor and
selection go straight past it. In Noto Sans long lines wrap between words, with no marker.
Up, Down, Page Up and Page Down move by rows on screen; Home and End still go to the ends
of the whole line.

A box can also show its text styled (`Rich`, for Ui.richTextInput): the app gives the text
again in segments, each with its own font, colours and lines across it, worked out from the
text each time the box is drawn. The text itself stays a plain String.

-}

import Bounds exposing (Bounds)
import Color exposing (Color)
import Coord exposing (Coord)
import Emoji
import Keyboard
import Quantity exposing (Quantity)
import Scroll
import Scrollbar
import Sprite
import TextInput
import Time
import Units


{-| The text and its history, how far it is scrolled (Scroll.elm, as viewports scroll),
and while Up, Down, Page Up and Page Down are moving the cursor, how far along the line (in
UI pixels) it was before the first of them, so passing through a shorter line doesn't lose
the column.
-}
type alias Model =
    { input : TextInput.Model
    , offset : Quantity Float Units.UiPixels
    , target : Quantity Float Units.UiPixels
    , momentum : Float
    , bottom : Quantity Float Units.UiPixels
    , goalX : Maybe Int

    -- The overlay scroll bar (Scrollbar.elm), as viewports have.
    , grab : Maybe Int
    , scrollbarShown : Float
    , scrollbarWidened : Float
    }


{-| How the box looks: how its text is shown and its size, its width, and how many lines tall
it is (a `Rich` one at most: it is as tall as its text).
-}
type alias Style =
    { content : Content
    , fontSize : Sprite.FontSize
    , width : Quantity Int Units.UiPixels
    , lines : Int
    }


{-| How the text is shown: all in one font, or in segments, with `placeholder` while there is no
text (made with `rich`). `rowCount` is how many rows the segments take: working it out measures them
all, and laying out a window asks for the box's size many times.
-}
type Content
    = Plain Sprite.Font
    | Rich { segments : List Segment, placeholder : String, rowCount : Int }


{-| The style of a box that shows its text in segments, as tall as they are, `maxLines` at most.
-}
rich :
    { a
        | segments : List Segment
        , placeholder : String
        , fontSize : Sprite.FontSize
        , width : Quantity Int Units.UiPixels
        , maxLines : Int
    }
    -> Style
rich data =
    let
        style : Int -> Style
        style rowCount =
            { content = Rich { segments = data.segments, placeholder = data.placeholder, rowCount = rowCount }
            , fontSize = data.fontSize
            , width = data.width
            , lines = data.maxLines
            }
    in
    style (List.length (rows (style 1) (segmentsText data.segments)))


{-| A run of the text in one look. Every character of the text belongs in a segment, markup
too. With `shown`, that is drawn in place of `text`, and the cursor and Backspace go over it
whole, as over a character.
-}
type alias Segment =
    { text : String
    , shown : Maybe String
    , font : Sprite.Font
    , color : Color
    , background : Maybe Color
    , decorations : List Sprite.Decoration
    }


init : Model
init =
    { input = TextInput.init
    , offset = Scroll.init.offset
    , target = Scroll.init.target
    , momentum = Scroll.init.momentum
    , bottom = Scroll.init.bottom
    , goalX = Nothing
    , grab = Nothing
    , scrollbarShown = 0
    , scrollbarWidened = 0
    }


{-| A box holding `text`, the cursor at its start.
-}
withText : String -> Model
withText text =
    { init | input = { current = { cursorPosition = 0, cursorSize = 0, text = text }, undoHistory = [], redoHistory = [], lastClick = Nothing } }


{-| A box holding this text, cursor and selection, scrolled to show the cursor.
-}
withState : Style -> TextInput.State -> Model
withState style state =
    { init | input = { current = state, undoHistory = [], redoHistory = [], lastClick = Nothing } }
        |> scrollToCursor style


{-| The box with `text` in it instead, the cursor at its start. Undo brings back what was there.
-}
replaceText : String -> Model -> Model
replaceText text model =
    { init
        | input =
            limitHistory
                { current = { cursorPosition = 0, cursorSize = 0, text = text }
                , undoHistory = model.input.current :: model.input.undoHistory
                , redoHistory = []
                , lastClick = Nothing
                }
    }


{-| How many undo steps are kept. Every key that changes the text is one, and each holds
a copy of the text.
-}
historyLimit : Int
historyLimit =
    500


limitHistory : TextInput.Model -> TextInput.Model
limitHistory input =
    { input | undoHistory = List.take historyLimit input.undoHistory }



-- LINES


lines : String -> List String
lines text =
    String.split "\n" text


{-| The line (from 0) and column (in characters, from 0) of a position in the text.
-}
lineAndColumn : String -> Int -> ( Int, Int )
lineAndColumn text index =
    let
        before =
            String.split "\n" (String.left index text)
    in
    ( List.length before - 1
    , List.reverse before |> List.head |> Maybe.withDefault "" |> String.length
    )


{-| Where each line starts in the text.
-}
lineStarts : List String -> List Int
lineStarts ls =
    List.foldl (\l ( at, acc ) -> ( at + String.length l + 1, at :: acc )) ( 0, [] ) ls
        |> Tuple.second
        |> List.reverse


lineStart : List String -> Int -> Int
lineStart ls line =
    List.take line ls |> List.map (\l -> String.length l + 1) |> List.sum


lineAt : List String -> Int -> String
lineAt ls line =
    List.drop line ls |> List.head |> Maybe.withDefault ""



-- ROWS


{-| A row of text on screen: a whole line, or the part of one that fits on a row. `start` is where it starts in the text and `column` where in its line;
`indent` is how far in from the left its text is drawn (past the wrap marker, on rows
after a line's first in the pixel font); `last` is whether it is its line's last row.
-}
type alias Row =
    { line : Int
    , start : Int
    , column : Int
    , text : String
    , segments : List Segment
    , indent : Int
    , last : Bool
    }


emptyRow : Row
emptyRow =
    { line = 0, start = 0, column = 0, text = "", segments = [], indent = 0, last = True }


{-| Every row of the text, from the top.
-}
rows : Style -> String -> List Row
rows style text =
    let
        plain : Sprite.Font -> String -> List Segment
        plain font l =
            [ { text = l, shown = Nothing, font = font, color = Color.textColor, background = Nothing, decorations = [] } ]

        whole : Int -> Int -> List Segment -> String -> List Row
        whole n start segments l =
            [ { line = n, start = start, column = 0, text = l, segments = segments, indent = 0, last = True } ]

        betweenWords : Int -> Int -> List Segment -> String -> List Row
        betweenWords n start segments l =
            Sprite.wrapWords style.fontSize (innerWidth style) (List.map editedPart segments)
                |> List.map
                    (\( from, to ) ->
                        { line = n
                        , start = start + from
                        , column = from
                        , text = String.slice from to l
                        , segments = sliceSegments from to segments
                        , indent = 0
                        , last = to == String.length l
                        }
                    )

        perLine : (Int -> Int -> String -> List Row) -> List Row
        perLine toRows =
            let
                ls : List String
                ls =
                    lines text
            in
            List.map2 Tuple.pair (lineStarts ls) ls
                |> List.indexedMap (\n ( start, l ) -> toRows n start l)
                |> List.concat
    in
    case style.content of
        Plain Sprite.Mono ->
            let
                markerWidth : Int
                markerWidth =
                    Coord.xRaw (Sprite.textSize style.fontSize Sprite.Mono Sprite.wrapMarker)

                columns : Int
                columns =
                    max 2 (innerWidth style // max 1 markerWidth)
            in
            perLine
                (\n start l ->
                    let
                        length : Int
                        length =
                            String.length l
                    in
                    if length <= columns then
                        whole n start (plain Sprite.Mono l) l

                    else
                        wrapColumns columns l
                            |> List.indexedMap
                                (\index ( from, to ) ->
                                    let
                                        rowText : String
                                        rowText =
                                            String.slice from to l
                                    in
                                    { line = n
                                    , start = start + from
                                    , column = from
                                    , text = rowText
                                    , segments = plain Sprite.Mono rowText
                                    , indent =
                                        if index == 0 then
                                            0

                                        else
                                            markerWidth
                                    , last = to == length
                                    }
                                )
                )

        Plain (Sprite.Sans sansStyle) ->
            perLine
                (\n start l ->
                    let
                        segments : List Segment
                        segments =
                            plain (Sprite.Sans sansStyle) l
                    in
                    -- No character is wider than a line is tall, so most lines needn't be
                    -- measured.
                    if String.length l * lineHeight style <= innerWidth style then
                        whole n start segments l

                    else
                        betweenWords n start segments l
                )

        Rich { segments } ->
            segmentLines (fitSegments text segments)
                |> List.foldl
                    (\line ( n, start, done ) ->
                        let
                            l : String
                            l =
                                segmentsText line
                        in
                        ( n + 1, start + String.length l + 1, betweenWords n start line l :: done )
                    )
                    ( 0, 0, [] )
                |> (\( _, _, done ) -> List.concat (List.reverse done))


{-| How many lines tall the box is with these rows in it.
-}
shownLines : Style -> List Row -> Int
shownLines style rs =
    case style.content of
        Plain _ ->
            style.lines

        Rich _ ->
            richLines style (List.length rs)


richLines : Style -> Int -> Int
richLines style rowCount =
    clamp 1 (max 1 style.lines) rowCount



-- SEGMENTS


editedPart : Segment -> Sprite.EditedPart
editedPart segment =
    { text = segment.text, shown = segment.shown, font = segment.font }


segmentsText : List Segment -> String
segmentsText segments =
    String.concat (List.map .text segments)


{-| The segments of a line from `from` to `to`. A segment cut in two shows its text.
-}
sliceSegments : Int -> Int -> List Segment -> List Segment
sliceSegments from to segments =
    List.foldl
        (\segment ( start, done ) ->
            let
                length : Int
                length =
                    String.length segment.text

                end : Int
                end =
                    start + length
            in
            ( end
            , if end <= from || start >= to then
                done

              else if start >= from && end <= to then
                segment :: done

              else
                { segment | text = String.slice (max 0 (from - start)) (min length (to - start)) segment.text, shown = Nothing } :: done
            )
        )
        ( 0, [] )
        segments
        |> Tuple.second
        |> List.reverse


{-| Segments broken into lines at each '\\n'.
-}
segmentLines : List Segment -> List (List Segment)
segmentLines segments =
    let
        ( current, done ) =
            List.foldl
                (\segment state ->
                    case String.split "\n" segment.text of
                        [ _ ] ->
                            Tuple.mapFirst ((::) segment) state

                        first :: rest ->
                            List.foldl
                                (\part ( line, finished ) ->
                                    ( [ { segment | text = part, shown = Nothing } ], List.reverse line :: finished )
                                )
                                (Tuple.mapFirst ((::) { segment | text = first, shown = Nothing }) state)
                                rest

                        [] ->
                            state
                )
                ( [], [] )
                segments
    in
    List.reverse (List.reverse current :: done)


{-| The segments for `text`. The app made them from the text the box had when it was drawn, and
a key may have changed it since: then what changed looks as what it is next to, until the app
gives segments for the new text.
-}
fitSegments : String -> List Segment -> List Segment
fitSegments text segments =
    let
        before : String
        before =
            segmentsText segments
    in
    if before == text then
        segments

    else
        let
            chars : List Char
            chars =
                String.toList text

            charsBefore : List Char
            charsBefore =
                String.toList before

            sameStart : Int
            sameStart =
                commonLength (min (String.length text) (String.length before)) chars charsBefore 0

            sameEnd : Int
            sameEnd =
                commonLength
                    (min (String.length text) (String.length before) - sameStart)
                    (List.reverse chars)
                    (List.reverse charsBefore)
                    0

            start : List Segment
            start =
                sliceSegments 0 sameStart segments

            end : List Segment
            end =
                sliceSegments (String.length before - sameEnd) (String.length before) segments

            changed : String
            changed =
                String.slice sameStart (String.length text - sameEnd) text

            look : Segment
            look =
                (List.reverse start ++ end)
                    |> List.filter (\segment -> segment.shown == Nothing)
                    |> List.head
                    |> Maybe.withDefault
                        { text = ""
                        , shown = Nothing
                        , font = Sprite.Sans Sprite.Regular
                        , color = Color.textColor
                        , background = Nothing
                        , decorations = []
                        }
        in
        start ++ { look | text = changed } :: end


{-| How long the start that two texts share is, `most` at most.
-}
commonLength : Int -> List Char -> List Char -> Int -> Int
commonLength most listA listB length =
    case listA of
        a :: restA ->
            case listB of
                b :: restB ->
                    if a == b && length + Emoji.charLength a <= most then
                        commonLength most restA restB (length + Emoji.charLength a)

                    else
                        length

                [] ->
                    length

        [] ->
            length


{-| The caret at or before `index` (or after it) that isn't inside a segment with `shown`.
-}
snap : Style -> String -> { forward : Bool } -> Int -> Int
snap style text { forward } index =
    case style.content of
        Plain _ ->
            index

        Rich { segments } ->
            List.foldl
                (\segment ( start, snapped ) ->
                    let
                        end : Int
                        end =
                            start + String.length segment.text
                    in
                    ( end
                    , if segment.shown /= Nothing && start < index && index < end then
                        if forward then
                            end

                        else
                            start

                      else
                        snapped
                    )
                )
                ( 0, index )
                (fitSegments text segments)
                |> Tuple.second


{-| Where (start, end) a line `columns` characters wide wraps: wherever a row is full,
with no regard for words, as Sprite.wrapLines wraps the pixel font. The rows after the
first hold one character less, for the wrap marker.
-}
wrapColumns : Int -> String -> List ( Int, Int )
wrapColumns columns line =
    let
        length : Int
        length =
            String.length line

        go : Int -> Int -> List ( Int, Int ) -> List ( Int, Int )
        go start fits done =
            if start >= length || length - start <= fits then
                List.reverse (( start, length ) :: done)

            else
                go (start + max 1 fits) (columns - 1) (( start, start + max 1 fits ) :: done)
    in
    go 0 columns []


rowEnd : Row -> Int
rowEnd row =
    row.start + String.length row.text


{-| Which row caret `index` is on (from 0) and that row. A caret where a line wraps is at
the start of the next row, so the end of a row is in it only if it ends its line.
-}
rowOf : List Row -> Int -> ( Int, Row )
rowOf rs index =
    rowOfHelper index 0 rs


rowOfHelper : Int -> Int -> List Row -> ( Int, Row )
rowOfHelper index n rs =
    case rs of
        row :: rest ->
            if index < rowEnd row || (row.last && index == rowEnd row) || List.isEmpty rest then
                ( n, row )

            else
                rowOfHelper index (n + 1) rest

        [] ->
            ( n, emptyRow )


rowAt : List Row -> Int -> Row
rowAt rs n =
    List.drop n rs |> List.head |> Maybe.withDefault emptyRow


{-| How far caret `index` (on `row`) is from the left of the text, in UI pixels.
-}
rowX : Style -> Row -> Int -> Int
rowX style row index =
    row.indent + caretX (carets style row) (index - row.start)


{-| The caret on `row` nearest `x` UI pixels from the left of the text. Not the end of a
row that wraps on, which is where the next row starts.
-}
indexAtX : Style -> Row -> Int -> Int
indexAtX style row x =
    let
        positions : List Int
        positions =
            if row.last then
                carets style row

            else
                carets style row |> List.take (String.length row.text)
    in
    row.start + nearestCaret positions (x - row.indent)


{-| Where the cursor goes before each character of a row and after the last, in UI pixels
from where its text starts.
-}
carets : Style -> Row -> List Int
carets style row =
    Sprite.caretPositionsInParts style.fontSize (List.map editedPart row.segments) |> List.map Quantity.unwrap


caretX : List Int -> Int -> Int
caretX positions index =
    List.drop index positions |> List.head |> Maybe.withDefault 0


{-| The caret nearest `x` UI pixels from the start of the line.
-}
nearestCaret : List Int -> Int -> Int
nearestCaret positions x =
    positions
        |> List.indexedMap Tuple.pair
        |> List.foldl
            (\( index, at ) ( best, bestDistance ) ->
                if abs (at - x) < bestDistance then
                    ( index, abs (at - x) )

                else
                    ( best, bestDistance )
            )
            ( 0, 1000000 )
        |> Tuple.first



-- LINES


{-| The start and end of the line holding caret `index`, without its newline.
-}
lineRange : String -> Int -> ( Int, Int )
lineRange text index =
    ( String.left index text |> String.indexes "\n" |> List.reverse |> List.head |> Maybe.map ((+) 1) |> Maybe.withDefault 0
    , String.dropLeft index text |> String.indexes "\n" |> List.head |> Maybe.map ((+) index) |> Maybe.withDefault (String.length text)
    )



-- EDITING


{-| Move the cursor, keeping the other end of the selection where it is if `extend`.
-}
moveTo : Bool -> Int -> TextInput.State -> TextInput.State
moveTo extend position state =
    if extend then
        { state | cursorPosition = position, cursorSize = state.cursorPosition + state.cursorSize - position }

    else
        { state | cursorPosition = position, cursorSize = 0 }


deleteRange : Int -> Int -> TextInput.State -> TextInput.State
deleteRange from to state =
    { state
        | text = String.left from state.text ++ String.dropLeft to state.text
        , cursorPosition = from
        , cursorSize = 0
    }


{-| Join Lines (Ctrl+Shift+J): the line break after the cursor's line goes, and so does the
next line's indentation, leaving one space between the two (none if either side is empty
or the first ends in a space). With a selection, every line it touches is joined into one
(a selection inside a single line still joins that line with the next). The cursor ends
where the first join happened.
-}
joinLines : TextInput.State -> TextInput.State
joinLines state =
    let
        ls =
            lines state.text

        first =
            Tuple.first (lineAndColumn state.text (TextInput.selectionMin state))

        last =
            Tuple.first (lineAndColumn state.text (TextInput.selectionMax state))

        group =
            List.drop first ls |> List.take (max 1 (last - first) + 1)

        joinTwo next acc =
            let
                trimmed =
                    String.trimLeft next
            in
            if acc == "" || trimmed == "" || String.endsWith " " acc || String.endsWith "\t" acc then
                acc ++ trimmed

            else
                acc ++ " " ++ trimmed
    in
    case group of
        headLine :: others ->
            if List.isEmpty others then
                state

            else
                { state
                    | text =
                        String.join "\n"
                            (List.take first ls
                                ++ [ List.foldl joinTwo headLine others ]
                                ++ List.drop (first + List.length group) ls
                            )
                    , cursorPosition = lineStart ls first + String.length headLine
                    , cursorSize = 0
                }

        [] ->
            state


keyMsg : Style -> Bool -> Bool -> Keyboard.Key -> Model -> ( Model, TextInput.OutMsg )
keyMsg style ctrl shift key model =
    let
        state =
            model.input.current

        ls =
            lines state.text

        rs =
            rows style state.text

        lastRow =
            List.length rs - 1

        ( line, _ ) =
            lineAndColumn state.text state.cursorPosition

        ( cursorRow, row ) =
            rowOf rs state.cursorPosition

        x =
            Maybe.withDefault (rowX style row state.cursorPosition) model.goalX

        move position =
            ( { model | input = TextInput.replaceState (moveTo shift position) model.input }, TextInput.NoOutMsg )

        edit change =
            ( { model | input = TextInput.pushState change model.input |> limitHistory }, TextInput.NoOutMsg )

        toRow target =
            if target < 0 then
                0

            else if target > lastRow then
                String.length state.text

            else
                indexAtX style (rowAt rs target) x

        -- Up and Down keep aiming for the same column; every other key forgets it.
        moveVertically position =
            move position |> Tuple.mapFirst (\moved -> { moved | goalX = Just x })

        page =
            max 1 (shownLines style rs - 1)

        -- Where a step to the left or right of the cursor ends.
        left : (String -> Int -> Int) -> Int
        left step =
            step state.text state.cursorPosition |> snap style state.text { forward = False }

        right : (String -> Int -> Int) -> Int
        right step =
            step state.text state.cursorPosition |> min (String.length state.text) |> snap style state.text { forward = True }

        deleteTo to =
            if state.cursorSize /= 0 then
                edit TextInput.deleteSelection

            else
                edit (deleteRange (min to state.cursorPosition) (max to state.cursorPosition))
    in
    (case ( ctrl, key ) of
        ( True, Keyboard.Character "J" ) ->
            if shift then
                edit joinLines

            else
                let
                    ( input, outMsg ) =
                        TextInput.keyMsg ctrl shift key model.input
                in
                ( { model | input = limitHistory input }, outMsg )

        ( False, Keyboard.Enter ) ->
            edit (TextInput.insertText "\n")

        ( False, Keyboard.Tab ) ->
            edit (TextInput.insertText "    ")

        ( False, Keyboard.ArrowUp ) ->
            moveVertically (toRow (cursorRow - 1))

        ( False, Keyboard.ArrowDown ) ->
            moveVertically (toRow (cursorRow + 1))

        ( False, Keyboard.PageUp ) ->
            moveVertically (toRow (cursorRow - page))

        ( False, Keyboard.PageDown ) ->
            moveVertically (toRow (cursorRow + page))

        ( False, Keyboard.Home ) ->
            move (lineStart ls line)

        ( False, Keyboard.End ) ->
            move (lineStart ls line + String.length (lineAt ls line))

        ( True, Keyboard.Home ) ->
            move 0

        ( True, Keyboard.End ) ->
            move (String.length state.text)

        ( True, Keyboard.ArrowLeft ) ->
            move (left TextInput.wordStart)

        ( True, Keyboard.ArrowRight ) ->
            move (right TextInput.wordEnd)

        ( True, Keyboard.Backspace ) ->
            deleteTo (left TextInput.wordStart)

        ( True, Keyboard.Delete ) ->
            deleteTo (right TextInput.wordEnd)

        ( False, Keyboard.ArrowLeft ) ->
            if state.cursorSize /= 0 && not shift then
                move (TextInput.selectionMin state)

            else
                move (left Emoji.stepBack)

        ( False, Keyboard.ArrowRight ) ->
            if state.cursorSize /= 0 && not shift then
                move (TextInput.selectionMax state)

            else
                move (right Emoji.stepForward)

        ( False, Keyboard.Backspace ) ->
            deleteTo (left Emoji.stepBack)

        ( False, Keyboard.Delete ) ->
            deleteTo (right Emoji.stepForward)

        _ ->
            let
                ( input, outMsg ) =
                    TextInput.keyMsg ctrl shift key model.input
            in
            ( { model | input = limitHistory input }, outMsg )
    )
        |> Tuple.mapFirst (scrollToCursor style)
        |> Tuple.mapFirst
            (\next ->
                if isVertical key && not ctrl then
                    next

                else
                    { next | goalX = Nothing }
            )


isVertical : Keyboard.Key -> Bool
isVertical key =
    case key of
        Keyboard.ArrowUp ->
            True

        Keyboard.ArrowDown ->
            True

        Keyboard.PageUp ->
            True

        Keyboard.PageDown ->
            True

        _ ->
            False


paste : Style -> String -> Model -> Model
paste style text model =
    { model | input = TextInput.paste text model.input |> limitHistory, goalX = Nothing } |> scrollToCursor style


{-| Scroll the smallest amount that shows the cursor's row, at once.
-}
scrollToCursor : Style -> Model -> Model
scrollToCursor style model =
    let
        state =
            model.input.current

        rs =
            rows style state.text

        ( row, _ ) =
            rowOf rs state.cursorPosition

        boxHeight =
            height * toFloat (shownLines style rs)

        height =
            toFloat (lineHeight style)

        top =
            toFloat row * height

        shown =
            negate (Quantity.unwrap model.target)
    in
    if top < shown then
        scrollToPixels style top model

    else if top + height > shown + boxHeight then
        scrollToPixels style (top + height - boxHeight) model

    else
        model


{-| How far the text can scroll, in UI pixels.
-}
maxScroll : Style -> List Row -> Quantity Float Units.UiPixels
maxScroll style rs =
    Units.ui (toFloat (lineHeight style * (List.length rs - shownLines style rs)))


{-| The mouse wheel or a touchpad scrolled the text, as a viewport scrolls.
-}
scroll : Style -> Scroll.By -> Model -> Model
scroll style scrollBy model =
    Scroll.by scrollBy (maxScroll style (rows style model.input.current.text)) model



-- MOUSE


{-| The position in the text under the mouse, with the box at `position`.
-}
indexAt : Style -> Coord Units.UiPixels -> Coord Units.UiPixels -> Model -> Int
indexAt style mousePosition position model =
    let
        state =
            model.input.current

        rs =
            rows style state.text

        ( mx, my ) =
            Coord.toTuple (Coord.minus position mousePosition)

        relativeY =
            my - pad

        row =
            -- rounded down, so above the box is the row before the first in view
            floor ((toFloat relativeY + scrolledPixels style rs model) / toFloat (lineHeight style))
    in
    if row < 0 then
        0

    else if row >= List.length rs then
        String.length state.text

    else
        indexAtX style (rowAt rs row) (mx - pad - caretWidth style)


{-| The mouse went down at `mousePosition`, with the box at `position`: on the scroll bar
it grabs it, else it moves the cursor there (two clicks in a row select the word there,
three select the line; with Shift it extends the selection: see TextInput.mouseDown).
-}
mouseDown : Time.Posix -> Bool -> Style -> Coord Units.UiPixels -> Coord Units.UiPixels -> Model -> Model
mouseDown time shift style mousePosition position model =
    let
        onTrack : Coord Units.UiPixels
        onTrack =
            Coord.minus (Coord.plus (scrollbarPosition style) position) mousePosition

        geometry : Scrollbar.Geometry
        geometry =
            scrollbarGeometry style (rows style model.input.current.text)
    in
    if Scrollbar.isOver geometry onTrack then
        case Scrollbar.press geometry (scrolledPixels style (rows style model.input.current.text) model) (Coord.yRaw onTrack) of
            Just { grab, scrolled } ->
                scrollToPixels style scrolled { model | grab = Just grab }

            Nothing ->
                model

    else
        let
            index : Int
            index =
                indexAt style mousePosition position model

            ( clicks, input ) =
                TextInput.registerClick time index model.input
        in
        { model
            | input =
                TextInput.replaceState
                    (\state ->
                        if shift then
                            TextInput.extendTo index state

                        else if clicks >= 3 then
                            let
                                ( start, end ) =
                                    lineRange state.text index
                            in
                            { state | cursorPosition = end, cursorSize = start - end }

                        else
                            TextInput.selectClicks clicks index state
                    )
                    (if shift then
                        TextInput.forgetClicks input

                     else
                        input
                    )
            , goalX = Nothing
        }


{-| The mouse moved with its button down: drag the scroll bar if it went down on it, else
select from where it went down to here, scrolling if it is above or below the box.
-}
mouseDownMove : Style -> Coord Units.UiPixels -> Coord Units.UiPixels -> Model -> Model
mouseDownMove style mousePosition position model =
    case model.grab of
        Just grab ->
            scrollToPixels
                style
                (Scrollbar.drag
                    (scrollbarGeometry style (rows style model.input.current.text))
                    grab
                    (Coord.yRaw mousePosition - Coord.yRaw position - pad)
                )
                model

        Nothing ->
            { model
                | input = TextInput.replaceState (moveTo True (indexAt style mousePosition position model)) model.input
                , goalX = Nothing
            }
                |> scrollToCursor style


{-| The mouse button went up: let go of the scroll bar.
-}
mouseUp : { a | grab : Maybe Int } -> { a | grab : Maybe Int }
mouseUp model =
    { model | grab = Nothing }


{-| Whether a point (from the box's top left) is on the scroll bar.
-}
overScrollbar : Style -> Coord Units.UiPixels -> Model -> Bool
overScrollbar style point model =
    Scrollbar.isOver (scrollbarGeometry style (rows style model.input.current.text)) (Coord.minus (scrollbarPosition style) point)


{-| The scroll bar's track is the text area, a line for each row of text.
-}
scrollbarGeometry : Style -> List Row -> Scrollbar.Geometry
scrollbarGeometry style rs =
    { track = lineHeight style * shownLines style rs
    , content = lineHeight style * List.length rs
    }


{-| Where the scroll bar's track is, from the box's top left: down the right of the text
area, over the text.
-}
scrollbarPosition : Style -> Coord Units.UiPixels
scrollbarPosition style =
    Coord.xy (width style - pad - Scrollbar.width) pad


{-| How far the text, which has these rows, is scrolled down, in UI pixels.
-}
scrolledPixels : Style -> List Row -> Model -> Float
scrolledPixels style rs model =
    Scroll.shown (maxScroll style rs) model


{-| Scroll to the line nearest `pixels` down (the box moves a line at a time).
-}
scrollToPixels : Style -> Float -> Model -> Model
scrollToPixels style pixels model =
    Scroll.jumpTo (maxScroll style (rows style model.input.current.text)) pixels model



-- VIEW


{-| Between the border and the text, on every side, in UI pixels.
-}
pad : Int
pad =
    4


lineHeight : Style -> Int
lineHeight style =
    Sprite.lineHeight style.fontSize |> Quantity.unwrap


caretWidth : Style -> Int
caretWidth style =
    max 1 (lineHeight style // 20)


width : Style -> Int
width style =
    Quantity.unwrap style.width


size : Style -> Coord Units.UiPixels
size style =
    case style.content of
        Plain _ ->
            sizeWithLines style style.lines

        Rich { rowCount } ->
            sizeWithLines style (richLines style rowCount)


sizeWithLines : Style -> Int -> Coord Units.UiPixels
sizeWithLines style count =
    Coord.xy (width style) (lineHeight style * count + pad * 2)


{-| The pixels between the box's pad that text shows in (the scroll bar lies over it).
-}
innerWidth : Style -> Int
innerWidth style =
    width style - 2 * pad - 2 * caretWidth style


view : Units.UiScale -> Bounds Units.UiPixels -> Style -> Coord Units.UiPixels -> Bool -> Model -> List (Sprite.Triangle Units.DevicePixels)
view scale viewport style offset hasFocus model =
    let
        state =
            model.input.current

        rs =
            rows style state.text

        shownCount : Int
        shownCount =
            shownLines style rs

        boxSize : Coord Units.UiPixels
        boxSize =
            sizeWithLines style shownCount

        scrolled : Float
        scrolled =
            scrolledPixels style rs model

        -- The first row (even partly) in view.
        first =
            floor (scrolled / toFloat (lineHeight style))

        ( x, y ) =
            Coord.toTuple offset

        height =
            lineHeight style

        textLeft =
            x + pad + caretWidth style

        clip =
            { left = x + pad, right = x + width style - pad }

        -- The text area, where lines partly scrolled out of it are cut off.
        textArea : Bounds Units.UiPixels
        textArea =
            Bounds.fromTopLeftAndSize
                (Coord.xy (x + pad) (y + pad))
                (Coord.xy (width style - 2 * pad) (height * shownCount))
                |> Bounds.intersection viewport
                |> Maybe.withDefault (Bounds.fromTopLeftAndSize offset Coord.origin)

        selectionStart =
            TextInput.selectionMin state

        selectionEnd =
            TextInput.selectionMax state

        -- With where the carets of each go.
        visible : List ( Int, Row, List Int )
        visible =
            List.drop first rs
                |> List.take (shownCount + 1)
                |> List.indexedMap (\n row -> ( first + n, row, carets style row ))

        top n =
            y + pad + n * height - round scrolled

        ( boxWidth, boxHeight ) =
            Coord.toTuple boxSize

        box =
            Sprite.rectangle
                (if hasFocus then
                    Color.highlightColor

                 else
                    Color.outlineColor
                )
                viewport
                offset
                boxSize
                ++ Sprite.rectangle
                    (if hasFocus then
                        Color.focusedInputColor

                     else
                        Color.fillColor3
                    )
                    viewport
                    (Coord.xy (x + pad) (y + pad))
                    (Coord.xy (boxWidth - 2 * pad) (boxHeight - 2 * pad))

        -- From `from` to `to` on a row, cut off at the sides of the text area.
        band : Color -> ( Int, Row, List Int ) -> Int -> Int -> Int -> List (Sprite.Triangle Units.UiPixels)
        band color ( n, row, positions ) from to extra =
            let
                left =
                    textLeft + row.indent + caretX positions (from - row.start)

                right =
                    textLeft + row.indent + caretX positions (to - row.start) + extra
            in
            Sprite.rectangle
                color
                textArea
                (Coord.xy (max clip.left left) (top n))
                (Coord.xy (max 0 (min clip.right right - max clip.left left)) height)

        -- Behind the segments that have one, and behind the selection.
        backgrounds =
            visible
                |> List.concatMap
                    (\(( _, row, _ ) as line) ->
                        List.foldl
                            (\segment ( from, done ) ->
                                let
                                    to =
                                        from + String.length segment.text
                                in
                                ( to
                                , case segment.background of
                                    Just color ->
                                        band color line from to 0 :: done

                                    Nothing ->
                                        done
                                )
                            )
                            ( row.start, [] )
                            row.segments
                            |> Tuple.second
                            |> List.concat
                    )

        -- Each row's part of the selection, with a bit more past the end of a line when
        -- the selection goes on to the next line, so a selected empty line shows.
        selection =
            if state.cursorSize == 0 then
                []

            else
                visible
                    |> List.concatMap
                        (\(( _, row, _ ) as line) ->
                            let
                                end =
                                    rowEnd row

                                from =
                                    max selectionStart row.start

                                to =
                                    min selectionEnd end
                            in
                            if from > to || (from == to && (selectionEnd <= end || not row.last)) then
                                []

                            else
                                band
                                    Color.selectionColor
                                    line
                                    from
                                    to
                                    (if row.last && selectionEnd > end then
                                        height // 3

                                     else
                                        0
                                    )
                        )

        ( cursorRow, cursorRowText ) =
            rowOf rs state.cursorPosition

        caret =
            if hasFocus && cursorRow >= first && cursorRow <= first + shownCount then
                Sprite.rectangle
                    Color.textColor
                    textArea
                    (Coord.xy
                        -- Spaces a row ends with can go past its edge.
                        (textLeft + min (innerWidth style) (rowX style cursorRowText state.cursorPosition) - caretWidth style)
                        (top cursorRow)
                    )
                    (Coord.xy (caretWidth style) height)

            else
                []

        marker =
            { text = Sprite.wrapMarker, color = Color.wrapMarkerColor, font = Sprite.Mono, decorations = [], link = Nothing }

        -- The type is needed: without it the native build crashes here (an eco bug).
        rowSegments : Row -> List Sprite.Segment
        rowSegments row =
            let
                segments : List Sprite.Segment
                segments =
                    List.map
                        (\segment ->
                            { text = Maybe.withDefault segment.text segment.shown
                            , color = segment.color
                            , font = segment.font
                            , decorations = segment.decorations
                            , link = Nothing
                            }
                        )
                        row.segments
            in
            if row.indent > 0 then
                marker :: segments

            else
                segments

        placeholderText =
            case style.content of
                Plain _ ->
                    []

                Rich { placeholder } ->
                    if state.text == "" then
                        let
                            font =
                                Sprite.Sans Sprite.Regular
                        in
                        Sprite.text
                            scale
                            Color.dimTextColor
                            style.fontSize
                            font
                            textArea
                            (Sprite.ellipsis style.fontSize font (Units.ui (innerWidth style)) placeholder)
                            (Coord.xy textLeft (top 0))

                    else
                        []

        scrollBar =
            Scrollbar.view
                viewport
                (Coord.plus (scrollbarPosition style) offset)
                (scrollbarGeometry style rs)
                scrolled
                model
    in
    Sprite.toDevice scale (box ++ backgrounds ++ selection)
        ++ placeholderText
        ++ List.concatMap
            (\( n, row, _ ) ->
                Sprite.customText
                    scale
                    style.fontSize
                    textArea
                    (rowSegments row)
                    (Coord.xy textLeft (top n))
            )
            visible
        ++ Sprite.toDevice scale (caret ++ scrollBar)
