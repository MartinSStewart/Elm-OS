module TextCursor exposing
    ( Cursor
    , Mark
    , Placed
    , Position
    , Viewport
    , copied
    , inScope
    , marks
    , move
    , placeAt
    , selectAll
    , selectTo
    , shownLine
    )

{-| A cursor in the texts of the UI that aren't text boxes: Ctrl+click puts it in one, the arrow
keys or Ctrl+Shift+click move it and select what is between where it started and where it is, and
Ctrl+C copies that and takes the cursor away.

It stays in its scope, the viewport it was put in, or else the app (see `Ui.textCursorAt`).
Everything here works on the texts of the scope, which `Ui.placedTexts` finds in the order they
come in the tree. That is the order the text is selected in.

-}

import Array exposing (Array)
import Bounds exposing (Bounds)
import Color
import Coord exposing (Coord)
import Emoji
import Keyboard
import Quantity
import Sprite
import TextInput
import Units


{-| `start` is where it was put, and `current` where it is now. `column` is how far across the
display Up and Down aim for, so that going past a short line doesn't lose the place.
-}
type alias Cursor id =
    { scope : Maybe id, start : Position, current : Position, column : Maybe Int }


{-| A place in the scope's texts: which text, and how far into it (as String.length counts). The
text itself is kept to find it again when others come or go before it.
-}
type alias Position =
    { index : Int, offset : Int, string : String }


{-| A text of the UI and where it is on the display. `written` is the text before it was wrapped:
offsets count in it, and it is what is copied. `clip` is the part of the display it can show in.
-}
type alias Placed id =
    { position : Coord Units.UiPixels
    , size : Coord Units.UiPixels
    , clip : Bounds Units.UiPixels
    , fontSize : Sprite.FontSize
    , shown : List Sprite.Segment
    , written : List Sprite.Segment
    , viewport : Maybe (Viewport id)

    -- The outermost element with an id that it is in.
    , outermost : Maybe id
    }


{-| The innermost viewport a text is in: where the top of its content is on the display (above the
viewport, once scrolled), and the viewport's height.
-}
type alias Viewport id =
    { id : id, contentTop : Int, height : Int }


{-| What to draw on the scope's text at `index`, from the text's top left.
-}
type alias Mark =
    { index : Int, selected : List (Bounds Units.UiPixels), caret : Maybe (Bounds Units.UiPixels) }


{-| A line of a text as it is shown: the part of the written text from `start` to `end`. A line
that a long line in the pixel font wraps onto starts with `Sprite.wrapMarker`, which isn't part of
the text.
-}
type alias Line =
    { row : Int, start : Int, end : Int, hasMarker : Bool, segments : List Sprite.Segment }


{-| The cursor in the text at `index`, at the character boundary nearest to a point of the display.
-}
placeAt : Coord Units.UiPixels -> Maybe id -> Int -> Placed id -> Cursor id
placeAt point scope index placed =
    let
        row : Int
        row =
            (Coord.yRaw point - Coord.yRaw placed.position) // lineHeight placed

        position : Position
        position =
            { index = index, offset = offsetInRow (Coord.xRaw point) row placed, string = written placed }
    in
    { scope = scope, start = position, current = position, column = Nothing }


{-| The cursor moved to a point of the text at `index`, with what is between there and where it
started selected.
-}
selectTo : Coord Units.UiPixels -> Int -> Placed id -> Array (Placed id) -> Cursor id -> Cursor id
selectTo point index placed texts cursor =
    { scope = cursor.scope
    , start = find texts cursor.start
    , current = (placeAt point cursor.scope index placed).current
    , column = Nothing
    }


{-| The same start in the texts of another scope, or Nothing if the text it is in isn't one of them.
Nothing is selected then.
-}
inScope : Maybe id -> Array (Placed id) -> Array (Placed id) -> Cursor id -> Maybe (Cursor id)
inScope scope wider texts cursor =
    let
        start : Position
        start =
            find texts cursor.start
    in
    case Array.get start.index texts of
        Just from ->
            Array.toIndexedList wider
                |> List.filter (\( _, placed ) -> placed.position == from.position && written placed == start.string)
                |> List.head
                |> Maybe.map
                    (\( index, _ ) ->
                        let
                            moved : Position
                            moved =
                                { start | index = index }
                        in
                        { scope = scope, start = moved, current = moved, column = Nothing }
                    )

        Nothing ->
            Nothing


{-| Everything in the scope selected.
-}
selectAll : Array (Placed id) -> Cursor id -> Cursor id
selectAll texts cursor =
    let
        last : Int
        last =
            Array.length texts - 1
    in
    case ( Array.get 0 texts, Array.get last texts ) of
        ( Just firstText, Just lastText ) ->
            { scope = cursor.scope
            , start = { index = 0, offset = 0, string = written firstText }
            , current = endOf last lastText
            , column = Nothing
            }

        _ ->
            cursor


{-| The cursor after a key, if it is one that moves it: the arrow keys, Home and End, and with Ctrl
by words and to the ends of the scope.
-}
move : { ctrl : Bool } -> Keyboard.Key -> Array (Placed id) -> Cursor id -> Maybe (Cursor id)
move { ctrl } key texts cursor =
    let
        current : Position
        current =
            find texts cursor.current

        to : Position -> Maybe (Cursor id)
        to position =
            Just { cursor | start = find texts cursor.start, current = position, column = Nothing }

        upOrDown : Direction -> Maybe (Cursor id)
        upOrDown direction =
            let
                column : Int
                column =
                    case cursor.column of
                        Just kept ->
                            kept

                        Nothing ->
                            Array.get current.index texts
                                |> Maybe.map (\placed -> Coord.xRaw placed.position + caretX current.offset placed)
                                |> Maybe.withDefault 0
            in
            Just
                { cursor
                    | start = find texts cursor.start
                    , current = nextRow direction column texts current
                    , column = Just column
                }
    in
    case key of
        Keyboard.ArrowLeft ->
            to (stepLeft ctrl texts current)

        Keyboard.ArrowRight ->
            to (stepRight ctrl texts current)

        Keyboard.ArrowUp ->
            upOrDown Up

        Keyboard.ArrowDown ->
            upOrDown Down

        Keyboard.Home ->
            if ctrl then
                to (selectAll texts cursor).start

            else
                to { current | offset = lineIn texts current |> Maybe.map .start |> Maybe.withDefault current.offset }

        Keyboard.End ->
            if ctrl then
                to (selectAll texts cursor).current

            else
                to
                    { current
                        | offset =
                            lineIn texts current
                                |> Maybe.map (lineEnd current)
                                |> Maybe.withDefault current.offset
                    }

        _ ->
            Nothing


{-| Where End goes on a line. The end of a line that a long word was broken after is the start of
the next line too, and shows there, so it goes before the last character of such a line.
-}
lineEnd : Position -> Line -> Int
lineEnd current line =
    let
        next : String
        next =
            String.slice line.end (line.end + 1) current.string
    in
    if next == "" || next == "\n" || next == " " then
        line.end

    else
        max line.start (Emoji.stepBack current.string line.end)


stepLeft : Bool -> Array (Placed id) -> Position -> Position
stepLeft byWord texts position =
    if position.offset > 0 then
        { position
            | offset =
                if byWord then
                    TextInput.wordStart position.string position.offset

                else
                    Emoji.stepBack position.string position.offset
        }

    else
        case Array.get (position.index - 1) texts of
            Just before ->
                endOf (position.index - 1) before

            Nothing ->
                position


stepRight : Bool -> Array (Placed id) -> Position -> Position
stepRight byWord texts position =
    if position.offset < String.length position.string then
        { position
            | offset =
                if byWord then
                    TextInput.wordEnd position.string position.offset

                else
                    Emoji.stepForward position.string position.offset
        }

    else
        case Array.get (position.index + 1) texts of
            Just after ->
                { index = position.index + 1, offset = 0, string = written after }

            Nothing ->
                position


type Direction
    = Up
    | Down


{-| The place nearest to `column` on the next line up or down on the display, in whichever text
that is. The same place if there is none.
-}
nextRow : Direction -> Int -> Array (Placed id) -> Position -> Position
nextRow direction column texts position =
    case Array.get position.index texts of
        Just from ->
            let
                fromTop : Int
                fromTop =
                    Coord.yRaw from.position + rowAt position.offset from * lineHeight from

                -- The line of a text nearest to the cursor's, of those above (or below) it.
                candidate : Int -> Placed id -> Maybe Candidate
                candidate index placed =
                    let
                        height : Int
                        height =
                            lineHeight placed

                        top : Int
                        top =
                            Coord.yRaw placed.position

                        -- The middle of the line on this row is `top + row * height + height // 2`.
                        row : Int
                        row =
                            case direction of
                                Up ->
                                    min
                                        (rowCount placed - 1)
                                        (floor (toFloat (fromTop - 1 - top - height // 2) / toFloat height))

                                Down ->
                                    max
                                        0
                                        (ceiling
                                            (toFloat (fromTop + lineHeight from - top - height // 2) / toFloat height)
                                        )
                    in
                    if row < 0 || row >= rowCount placed then
                        Nothing

                    else
                        Just
                            { index = index
                            , row = row
                            , away = abs (top + row * height + height // 2 - (fromTop + lineHeight from // 2))
                            , aside =
                                max
                                    (Coord.xRaw placed.position - column)
                                    (column - Coord.xRaw placed.position - Coord.xRaw placed.size)
                                    |> max 0
                            }

                candidates : List Candidate
                candidates =
                    Array.toIndexedList texts |> List.filterMap (\( index, placed ) -> candidate index placed)

                nearest : Int
                nearest =
                    List.map .away candidates |> List.minimum |> Maybe.withDefault 0
            in
            -- Lines beside each other aren't always at quite the same height.
            case
                List.filter (\line -> line.away <= nearest + lineHeight from // 2) candidates
                    |> List.sortBy .aside
                    |> List.head
            of
                Just line ->
                    case Array.get line.index texts of
                        Just placed ->
                            { index = line.index
                            , offset = offsetInRow column line.row placed
                            , string = written placed
                            }

                        Nothing ->
                            position

                Nothing ->
                    position

        Nothing ->
            position


{-| A line the cursor could go to: how far up or down it is, and how far to the side of the column.
-}
type alias Candidate =
    { index : Int, row : Int, away : Int, aside : Int }


{-| The selected text, or Nothing if none is. Texts beside each other have a space between them,
unless they touch, and others are on lines of their own.
-}
copied : Array (Placed id) -> Cursor id -> Maybe String
copied texts cursor =
    let
        ( first, last ) =
            ends texts cursor

        parts : List ( Placed id, String )
        parts =
            Array.toIndexedList texts
                |> List.filterMap
                    (\( index, placed ) ->
                        let
                            ( from, to ) =
                                selectedIn first last index placed
                        in
                        if from < to then
                            Just ( placed, String.slice from to (written placed) )

                        else
                            Nothing
                    )
    in
    case parts of
        ( firstPlaced, firstString ) :: rest ->
            List.foldl
                (\( placed, string ) ( before, done ) -> ( placed, string :: between before placed :: done ))
                ( firstPlaced, [ firstString ] )
                rest
                |> Tuple.second
                |> List.reverse
                |> String.concat
                |> Just

        [] ->
            Nothing


between : Placed id -> Placed id -> String
between before after =
    let
        lastTop : Int
        lastTop =
            Coord.yRaw before.position + (rowCount before - 1) * lineHeight before

        middlesApart : Int
        middlesApart =
            abs (lastTop + lineHeight before // 2 - (Coord.yRaw after.position + lineHeight after // 2))

        gap : Int
        gap =
            Coord.xRaw after.position - Coord.xRaw before.position - Coord.xRaw before.size
    in
    if middlesApart >= lineHeight before // 2 || gap < -1 then
        "\n"

    else if gap <= 1 then
        ""

    else
        " "


{-| What to draw for the cursor, in the order of the texts: only on lines that can be seen.
-}
marks : Array (Placed id) -> Cursor id -> List Mark
marks texts cursor =
    let
        ( first, last ) =
            ends texts cursor

        current : Position
        current =
            find texts cursor.current
    in
    Array.toIndexedList texts
        |> List.filterMap
            (\( index, placed ) ->
                if
                    (index < first.index || index > last.index)
                        || (Bounds.intersection placed.clip (Bounds.fromTopLeftAndSize placed.position placed.size)
                                == Nothing
                           )
                then
                    Nothing

                else
                    let
                        ( from, to ) =
                            selectedIn first last index placed
                    in
                    Just
                        { index = index
                        , selected = List.filterMap (selectedOnLine from to placed) (lines placed)
                        , caret =
                            if index == current.index then
                                Just (caretBounds current.offset placed)

                            else
                                Nothing
                        }
            )


selectedOnLine : Int -> Int -> Placed id -> Line -> Maybe (Bounds Units.UiPixels)
selectedOnLine from to placed line =
    let
        top : Int
        top =
            line.row * lineHeight placed

        onDisplay : Int
        onDisplay =
            Coord.yRaw placed.position + top
    in
    if
        (max from line.start >= min to line.end)
            || (onDisplay >= Coord.yRaw placed.clip.bottomRight)
            || (onDisplay + lineHeight placed <= Coord.yRaw placed.clip.topLeft)
    then
        Nothing

    else
        let
            positions : List Int
            positions =
                caretPositions placed line

            at : Int -> Int
            at offset =
                positionOf (offset - line.start) positions
        in
        Just
            { topLeft = Coord.xy (at (max from line.start)) top
            , bottomRight = Coord.xy (at (min to line.end)) (top + lineHeight placed)
            }


caretBounds : Int -> Placed id -> Bounds Units.UiPixels
caretBounds offset placed =
    let
        -- As in the text boxes.
        width : Int
        width =
            max 1 (lineHeight placed // 20)

        left : Int
        left =
            max 0 (caretX offset placed - width)

        top : Int
        top =
            rowAt offset placed * lineHeight placed
    in
    { topLeft = Coord.xy left top, bottomRight = Coord.xy (left + width) (top + lineHeight placed) }


{-| The viewport the cursor is in, and where its line is in the viewport's content: what
`Ui.scrollToShow` takes to bring it into view.
-}
shownLine : Array (Placed id) -> Cursor id -> Maybe { id : id, line : { top : Int, bottom : Int, height : Int } }
shownLine texts cursor =
    let
        current : Position
        current =
            find texts cursor.current
    in
    case Array.get current.index texts of
        Just placed ->
            case placed.viewport of
                Just viewport ->
                    let
                        top : Int
                        top =
                            Coord.yRaw placed.position
                                + rowAt current.offset placed
                                * lineHeight placed
                                - viewport.contentTop
                    in
                    Just
                        { id = viewport.id
                        , line = { top = top, bottom = top + lineHeight placed, height = viewport.height }
                        }

                Nothing ->
                    Nothing

        Nothing ->
            Nothing



-- WHERE THE SELECTION IS


{-| The start and the current place, whichever comes first in the texts first.
-}
ends : Array (Placed id) -> Cursor id -> ( Position, Position )
ends texts cursor =
    let
        start : Position
        start =
            find texts cursor.start

        current : Position
        current =
            find texts cursor.current
    in
    if ( start.index, start.offset ) <= ( current.index, current.offset ) then
        ( start, current )

    else
        ( current, start )


{-| From where to where the text at `index` is selected.
-}
selectedIn : Position -> Position -> Int -> Placed id -> ( Int, Int )
selectedIn first last index placed =
    if index < first.index || index > last.index then
        ( 0, 0 )

    else
        ( if index == first.index then
            first.offset

          else
            0
        , if index == last.index then
            last.offset

          else
            String.length (written placed)
        )


{-| A position in the texts as they are now: in the text it was in, which may have moved (the
nearest with the same words), or if that is gone, in the one there now.
-}
find : Array (Placed id) -> Position -> Position
find texts position =
    let
        index : Int
        index =
            clamp 0 (Array.length texts - 1) position.index

        now : String
        now =
            Array.get index texts |> Maybe.map written |> Maybe.withDefault ""
    in
    if now == position.string then
        { index = index, offset = position.offset, string = now }

    else
        case
            Array.toIndexedList texts
                |> List.filter (\( _, placed ) -> written placed == position.string)
                |> List.map Tuple.first
                |> List.sortBy (\other -> abs (other - index))
                |> List.head
        of
            Just moved ->
                { index = moved, offset = position.offset, string = position.string }

            Nothing ->
                { index = index, offset = Emoji.snap now (min (String.length now) position.offset), string = now }


endOf : Int -> Placed id -> Position
endOf index placed =
    let
        string : String
        string =
            written placed
    in
    { index = index, offset = String.length string, string = string }



-- LINES


written : Placed id -> String
written placed =
    List.map .text placed.written |> String.concat


lineHeight : Placed id -> Int
lineHeight placed =
    Units.inUi (Sprite.lineHeight placed.fontSize)


rowCount : Placed id -> Int
rowCount placed =
    max 1 (Coord.yRaw placed.size // lineHeight placed)


{-| The lines the text is shown as, each matched with its part of the written text. Wrapping leaves
out the space a line is broken at, and nothing when it breaks a long word.
-}
lines : Placed id -> List Line
lines placed =
    let
        string : String
        string =
            written placed

        addLine :
            List Sprite.Segment
            -> { row : Int, end : Int, done : List Line }
            -> { row : Int, end : Int, done : List Line }
        addLine withEmpty { row, end, done } =
            let
                segments : List Sprite.Segment
                segments =
                    List.filter (\segment -> segment.text /= "") withEmpty

                hasMarker : Bool
                hasMarker =
                    case segments of
                        first :: _ ->
                            row > 0 && first.text == Sprite.wrapMarker && first.color == Color.wrapMarkerColor

                        [] ->
                            False

                ownSegments : List Sprite.Segment
                ownSegments =
                    if hasMarker then
                        List.drop 1 segments

                    else
                        segments

                line : String
                line =
                    List.map .text ownSegments |> String.concat

                start : Int
                start =
                    if row == 0 then
                        0

                    else if
                        (String.slice end (end + 1) string /= "\n")
                            && (String.slice end (end + String.length line) string == line)
                    then
                        end

                    else
                        end + 1

                newEnd : Int
                newEnd =
                    start + String.length line
            in
            { row = row + 1
            , end = newEnd
            , done = { row = row, start = start, end = newEnd, hasMarker = hasMarker, segments = ownSegments } :: done
            }
    in
    Sprite.segmentLines placed.shown
        |> List.foldl addLine { row = 0, end = 0, done = [] }
        |> .done
        |> List.reverse


{-| The line an offset is on. Where a word is broken over two lines, that is the second.
-}
lineOf : Int -> Placed id -> Maybe Line
lineOf offset placed =
    lines placed
        |> List.filter (\line -> line.start <= offset)
        |> List.reverse
        |> List.head


lineIn : Array (Placed id) -> Position -> Maybe Line
lineIn texts position =
    Array.get position.index texts |> Maybe.andThen (lineOf position.offset)


rowAt : Int -> Placed id -> Int
rowAt offset placed =
    lineOf offset placed |> Maybe.map .row |> Maybe.withDefault 0


{-| How far from the left of the text the caret is.
-}
caretX : Int -> Placed id -> Int
caretX offset placed =
    case lineOf offset placed of
        Just line ->
            caretPositions placed line |> positionOf (offset - line.start)

        Nothing ->
            0


{-| Where the caret goes before each character of a line and after the last.
-}
caretPositions : Placed id -> Line -> List Int
caretPositions placed line =
    let
        marker : List Sprite.EditedPart
        marker =
            if line.hasMarker then
                [ { text = "", shown = Just Sprite.wrapMarker, font = Sprite.Mono } ]

            else
                []
    in
    marker
        ++ List.map (\segment -> { text = segment.text, shown = Nothing, font = segment.font }) line.segments
        |> Sprite.caretPositionsInParts placed.fontSize
        |> List.map Quantity.unwrap


positionOf : Int -> List Int -> Int
positionOf index positions =
    List.drop index positions |> List.head |> Maybe.withDefault 0


{-| The offset on a row of the text whose caret is nearest to `x` on the display.
-}
offsetInRow : Int -> Int -> Placed id -> Int
offsetInRow x row placed =
    let
        all : List Line
        all =
            lines placed
    in
    case List.drop (clamp 0 (List.length all - 1) row) all |> List.head of
        Just line ->
            let
                inText : Int
                inText =
                    x - Coord.xRaw placed.position
            in
            caretPositions placed line
                |> List.indexedMap (\index at -> ( abs (at - inText), index ))
                |> List.minimum
                |> Maybe.map (\( _, index ) -> line.start + index)
                |> Maybe.withDefault line.start

        Nothing ->
            0
