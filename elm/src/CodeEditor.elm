module CodeEditor exposing
    ( Change
    , Changes
    , History
    , Model
    , Selection
    , Step
    , Style
    , Underlines
    , WithoutShared(..)
    , caretPosition
    , chunkEdit
    , completeBeforeCursor
    , cursorLineAndColumn
    , cursorLineState
    , declarations
    , declaresCustomType
    , exposed
    , forgetChanges
    , hasShared
    , headerLines
    , history
    , init
    , insertAtLines
    , isSaved
    , isSearching
    , keyMsg
    , kindColor
    , markSaved
    , matchCount
    , matchNumber
    , mouseDown
    , mouseDownMove
    , mouseUp
    , moveLines
    , nextMatch
    , noUnderlines
    , overScrollbar
    , paste
    , previousMatch
    , redo
    , replaceAll
    , replaceDifferences
    , replaceMatches
    , replaceRanges
    , replaceShared
    , sameSearch
    , scroll
    , scrollToCursor
    , search
    , select
    , selectCentered
    , selectedText
    , sharedToRedo
    , sharedToUndo
    , size
    , syncChanges
    , text
    , textBeforeCursor
    , undo
    , view
    , withDeclarations
    , withHistory
    , withText
    , withoutShared
    )

{-| The Code app's text box: Elm code in the pixel font, coloured by ElmSyntax.elm, with
each line's number in a margin, the matches of a search marked, long lines wrapping at
the box's edge (each row a line wraps onto starts with a faint `Sprite.wrapMarker`), and
smooth scrolling and a scroll bar as TextInputMultiline has.

Its text is a CodeEditor.Document, which keeps what drawing a frame needs per line (the
lexer state each line starts in, where the search's matches are) and counts per chunk of
lines, so a frame, a key or a scroll costs about the same in a file of any length. Undo
keeps the changes made, not copies of the text.

The keys are the text editor's: Enter (which also indents, a step further after a line like
`foo =`), Tab (four spaces, and Backspace takes four off a line's indentation), Up and Down
(by rows, keeping the column), Page Up and Page Down, Home and End (of the line, Home of its
code first; with Ctrl, of the text),
Ctrl with Left, Right, Backspace or Delete (a word at a time), Ctrl+Shift+J (join lines),
Ctrl+A, C, X (the whole line when nothing is selected), Z, Y and Shift+Z. Shift with any move
selects. And IntelliJ's: Ctrl+/ (make
the lines comments, or code again), Ctrl+D (the line or the selection twice), and `moveLines`,
which the Code app gives Alt+Shift+Up and Down.

-}

import Bounds exposing (Bounds)
import Code.Locals
import CodeEditor.Declarations
import CodeEditor.Document
import CodeEditor.Header
import Color exposing (Color)
import Compiler.Core.Annotation
import Coord exposing (Coord)
import Dict exposing (Dict)
import ElmSyntax
import Emoji
import Git.Diff
import Keyboard
import Quantity exposing (Quantity)
import Scroll
import Scrollbar
import Sprite
import TextInput
import TextInputMultiline
import Time
import Units


{-| The text and its cursor (`cursorPosition`, and the selection running `cursorSize` from
it, as in TextInput), the changes to undo and redo, which version of the text this is (an
edit makes a new one, undo and redo go back to the ones they were), the row in view once
the box stops scrolling and where it is on the way there, and the column Up and Down aim
for.
-}
type alias Model =
    { document : CodeEditor.Document.Document
    , cursorPosition : Int
    , cursorSize : Int
    , undoHistory : List Step
    , redoHistory : List Step
    , lastClick : Maybe TextInput.Click
    , revision : Int
    , nextRevision : Int
    , savedRevision : Int
    , offset : Quantity Float Units.UiPixels
    , target : Quantity Float Units.UiPixels
    , momentum : Float
    , bottom : Quantity Float Units.UiPixels
    , goalX : Maybe Int
    , grab : Maybe Int
    , scrollbarShown : Float
    , scrollbarWidened : Float
    , changes : Changes
    }


{-| The lines that differ from a text to compare with (`syncChanges`), as runs (first line,
last line; from 0), for the text's version `revision`. `key` says what it was compared with.
-}
type alias Changes =
    { revision : Int
    , key : String
    , ranges : List ( Int, Int )
    }


{-| Finds the lines that differ from `baseline` (when the text or `key`, which names the
baseline, is not what they were found for), to mark on the scroll bar.
-}
syncChanges : String -> String -> Model -> Model
syncChanges key baseline model =
    if model.changes.revision == model.revision && model.changes.key == key then
        model

    else
        let
            lines : List Int
            lines =
                Git.Diff.changedLines
                    (String.lines baseline)
                    -- The document's own lines: joining and splitting the text takes far longer.
                    (CodeEditor.Document.lines 0 (CodeEditor.Document.lineCount model.document) model.document
                        |> List.map (\( _, line ) -> line.text)
                    )
                    |> List.filter (\n -> n < CodeEditor.Document.lineCount model.document)
        in
        { model | changes = { revision = model.revision, key = key, ranges = toRanges lines } }


{-| So that `syncChanges` compares the text again, whatever it was last compared with.
-}
forgetChanges : Model -> Model
forgetChanges model =
    { model | changes = { revision = -1, key = "", ranges = [] } }


toRanges : List Int -> List ( Int, Int )
toRanges lines =
    List.foldr
        (\line ranges ->
            case ranges of
                ( first, last ) :: others ->
                    if first == line + 1 then
                        ( line, last ) :: others

                    else
                        ( line, line ) :: ranges

                [] ->
                    [ ( line, line ) ]
        )
        []
        lines


{-| The parts of the text to underline, where a check of the text's version `revision`
found problems: from line and column to line and column (counted from 1, the end just
past the last character). They show only while the text is that version: a change
hides them until the next check.
-}
type alias Underlines =
    { revision : Int
    , regions : List { startLine : Int, startColumn : Int, endLine : Int, endColumn : Int }
    }


{-| Nothing underlined.
-}
noUnderlines : Underlines
noUnderlines =
    { revision = -1, regions = [] }


{-| One thing to undo: its changes (made in order), the cursor before and after, and the
versions of the text before and after. `shared` is the id of the change it is a part of, if
that changed other texts too (`replaceShared`).
-}
type alias Step =
    { changes : List Change
    , before : Selection
    , after : Selection
    , revisionBefore : Int
    , revisionAfter : Int
    , time : Int
    , shared : Maybe Int
    }


{-| `removed` at `at` became `inserted`.
-}
type alias Change =
    { at : Int, removed : String, inserted : String }


type alias Selection =
    { cursorPosition : Int, cursorSize : Int }


{-| The box's font size, width, and how many rows tall it is.
-}
type alias Style =
    { fontSize : Sprite.FontSize
    , width : Quantity Int Units.UiPixels
    , lines : Int
    }


init : Model
init =
    withText ""


{-| A box holding `text`, the cursor at its start, saved (see `isSaved`).
-}
withText : String -> Model
withText string =
    let
        document : CodeEditor.Document.Document
        document =
            CodeEditor.Document.fromString string
    in
    { document = document
    , cursorPosition = shownStart document
    , cursorSize = 0
    , undoHistory = []
    , redoHistory = []
    , lastClick = Nothing
    , revision = 0
    , nextRevision = 1
    , savedRevision = 0
    , offset = Scroll.init.offset
    , target = Scroll.init.target
    , momentum = Scroll.init.momentum
    , bottom = Scroll.init.bottom
    , goalX = Nothing
    , grab = Nothing
    , scrollbarShown = 0
    , scrollbarWidened = 0
    , changes = { revision = -1, key = "", ranges = [] }
    }


text : Model -> String
text model =
    CodeEditor.Document.toString model.document


selectedText : Model -> String
selectedText model =
    CodeEditor.Document.slice (selectionMin model) (selectionMax model) model.document


{-| The text of the cursor's line up to the end of the name the cursor is in ("" when there is
a selection), as if the cursor was at its end.
-}
textBeforeCursor : Model -> String
textBeforeCursor model =
    if model.cursorSize /= 0 then
        ""

    else
        let
            ( line, column ) =
                CodeEditor.Document.position model.cursorPosition model.document
        in
        String.left (column + restOfWord model.cursorPosition model) (CodeEditor.Document.line line model.document).text


{-| What the cursor's line starts inside of: a comment or a string that goes over lines,
or neither.
-}
cursorLineState : Model -> ElmSyntax.State
cursorLineState model =
    let
        ( line, _ ) =
            CodeEditor.Document.position model.cursorPosition model.document
    in
    (CodeEditor.Document.line line model.document).start


{-| How many characters of the name the cursor is in come after it (0 if it is at the end).
-}
restOfWord : Int -> Model -> Int
restOfWord position model =
    let
        ( line, column ) =
            CodeEditor.Document.position position model.document
    in
    String.dropLeft column (CodeEditor.Document.line line model.document).text
        |> String.toList
        |> List.foldl
            (\c ( n, going ) ->
                if going && (Char.isAlphaNum c || c == '_') then
                    ( n + 1, True )

                else
                    ( n, False )
            )
            ( 0, True )
        |> Tuple.first


{-| Replaces the `length` characters before the end of the name the cursor is in with `replacement`, as one change to
undo.
-}
completeBeforeCursor : Style -> Int -> String -> Model -> Model
completeBeforeCursor style length replacement model =
    let
        end : Int
        end =
            model.cursorPosition + restOfWord model.cursorPosition model
    in
    replaceRanges style replacement [ ( end - length, end ) ] model


{-| The cursor's line and column (from 0).
-}
cursorLineAndColumn : Model -> ( Int, Int )
cursorLineAndColumn model =
    CodeEditor.Document.position model.cursorPosition model.document


{-| Whether the text is as it was when the box was made or `markSaved` was last called
(after undoing back to it, too).
-}
isSaved : Model -> Bool
isSaved model =
    model.revision == model.savedRevision


markSaved : Model -> Model
markSaved model =
    { model | savedRevision = model.revision }


{-| How many undo steps are kept.
-}
historyLimit : Int
historyLimit =
    500


selectionMin : { a | cursorPosition : Int, cursorSize : Int } -> Int
selectionMin model =
    min model.cursorPosition (model.cursorPosition + model.cursorSize)


selectionMax : { a | cursorPosition : Int, cursorSize : Int } -> Int
selectionMax model =
    max model.cursorPosition (model.cursorPosition + model.cursorSize)



-- CHANGING THE TEXT


{-| Replaces each of the ranges (start, end, in order, not overlapping, in the text as it
is) with its text, as one step to undo, leaving the cursor at `after` (in the text as it
will be).
-}
change : List ( Int, Int, String ) -> Selection -> Model -> Model
change ranges after model =
    if List.all (\( from, to, inserted ) -> from == to && inserted == "") ranges then
        { model
            | cursorPosition = clamp 0 (CodeEditor.Document.length model.document) after.cursorPosition
            , cursorSize = after.cursorSize
        }

    else
        changeHelper ranges after model


changeHelper : List ( Int, Int, String ) -> Selection -> Model -> Model
changeHelper ranges after model =
    let
        -- Made from the last range back, so each is where it says in the text as it is.
        ( document, changes ) =
            List.foldr
                (\( from, to, inserted ) ( doc, acc ) ->
                    let
                        a =
                            clamp 0 (CodeEditor.Document.length doc) (min from to)

                        b =
                            clamp 0 (CodeEditor.Document.length doc) (max from to)
                    in
                    ( CodeEditor.Document.replace a b inserted doc
                    , { at = a, removed = CodeEditor.Document.slice a b doc, inserted = inserted } :: acc
                    )
                )
                ( model.document, [] )
                ranges

        step : Step
        step =
            { changes = List.reverse changes
            , before = { cursorPosition = model.cursorPosition, cursorSize = model.cursorSize }
            , after = after
            , revisionBefore = model.revision
            , revisionAfter = model.nextRevision
            , time = 0
            , shared = Nothing
            }
    in
    { model
        | document = document
        , cursorPosition = clamp 0 (CodeEditor.Document.length document) after.cursorPosition
        , cursorSize = after.cursorSize
        , undoHistory = List.take historyLimit (step :: model.undoHistory)
        , redoHistory = []
        , revision = model.nextRevision
        , nextRevision = model.nextRevision + 1
        , goalX = Nothing
    }


{-| How long after one edit another still joins its undo step, in milliseconds.
-}
chunkGap : Int
chunkGap =
    1000


{-| Call with the model before and after a key or a paste at `time`. If that made a new undo
step and the last edit was less than `chunkGap` ago, the two become one step, so typing a
word (or a few edits close together) undoes and redoes at once. Otherwise the new step just
remembers when it was made.
-}
chunkEdit : Time.Posix -> Model -> Model -> Model
chunkEdit time before after =
    if after.nextRevision == before.nextRevision then
        after

    else
        case after.undoHistory of
            newStep :: previous :: rest ->
                let
                    now : Int
                    now =
                        Time.posixToMillis time
                in
                if
                    previous.time
                        > 0
                        && now
                        - previous.time
                        >= 0
                        && now
                        - previous.time
                        < chunkGap
                        && previous.revisionAfter
                        == newStep.revisionBefore
                then
                    { after
                        | undoHistory =
                            { changes = previous.changes ++ newStep.changes
                            , before = previous.before
                            , after = newStep.after
                            , revisionBefore = previous.revisionBefore
                            , revisionAfter = newStep.revisionAfter
                            , time = now
                            , shared = Nothing
                            }
                                :: rest
                    }

                else
                    { after | undoHistory = { newStep | time = now } :: previous :: rest }

            [ newStep ] ->
                { after | undoHistory = [ { newStep | time = Time.posixToMillis time } ] }

            [] ->
                after


{-| The changes of a step made again (`redo`), in the order they were made.
-}
apply : List Change -> CodeEditor.Document.Document -> CodeEditor.Document.Document
apply changes document =
    List.foldl
        (\c doc -> CodeEditor.Document.replace c.at (c.at + String.length c.removed) c.inserted doc)
        document
        changes


{-| The changes of a step undone, last first.
-}
unapply : List Change -> CodeEditor.Document.Document -> CodeEditor.Document.Document
unapply changes document =
    List.foldr
        (\c doc -> CodeEditor.Document.replace c.at (c.at + String.length c.inserted) c.removed doc)
        document
        changes


undo : Model -> Model
undo model =
    case model.undoHistory of
        step :: rest ->
            { model
                | document = unapply step.changes model.document
                , cursorPosition = step.before.cursorPosition
                , cursorSize = step.before.cursorSize
                , undoHistory = rest
                , redoHistory = step :: model.redoHistory
                , revision = step.revisionBefore
            }

        [] ->
            model


redo : Model -> Model
redo model =
    case model.redoHistory of
        step :: rest ->
            { model
                | document = apply step.changes model.document
                , cursorPosition = step.after.cursorPosition
                , cursorSize = step.after.cursorSize
                , redoHistory = rest
                , undoHistory = step :: model.undoHistory
                , revision = step.revisionAfter
            }

        [] ->
            model


{-| `string` typed over the selection.
-}
insert : String -> Model -> Model
insert string model =
    change
        [ ( selectionMin model, selectionMax model, string ) ]
        { cursorPosition = selectionMin model + String.length string, cursorSize = 0 }
        model


deleteRange : Int -> Int -> Model -> Model
deleteRange from to model =
    change [ ( from, to, "" ) ] { cursorPosition = from, cursorSize = 0 } model


deleteSelection : Model -> Model
deleteSelection model =
    deleteRange (selectionMin model) (selectionMax model) model


{-| Move the cursor, keeping the other end of the selection where it is if `extend`.
-}
moveTo : Bool -> Int -> Model -> Model
moveTo extend index model =
    let
        clamped : Int
        clamped =
            clamp (shownStart model.document) (CodeEditor.Document.length model.document) index
    in
    if extend then
        { model | cursorPosition = clamped, cursorSize = model.cursorPosition + model.cursorSize - clamped }

    else
        { model | cursorPosition = clamped, cursorSize = 0 }


paste : Style -> String -> Model -> Model
paste style string model =
    if string == "" then
        model

    else
        insert string model |> scrollToCursor style


{-| Selects the text from `start` to `end`, with the cursor at its end, and scrolls to show
it.
-}
select : Style -> Int -> Int -> Model -> Model
select style start end model =
    let
        length =
            CodeEditor.Document.length model.document

        a =
            clamp (shownStart model.document) length start

        b =
            clamp (shownStart model.document) length end
    in
    { model | cursorPosition = b, cursorSize = a - b, goalX = Nothing }
        |> scrollToCursor style


{-| Like `select`, but when the cursor's row is out of view it goes in the middle of the box
rather than at its edge, as it does after a jump.
-}
selectCentered : Style -> Int -> Int -> Model -> Model
selectCentered style start end model =
    let
        selected : Model
        selected =
            select style start end model

        row : Int
        row =
            cursorRow style selected

        shown : Float
        shown =
            negate (Quantity.unwrap model.target)

        top : Float
        top =
            toFloat (row * lineHeight style)
    in
    if top >= shown && top + toFloat (lineHeight style) <= shown + toFloat (style.lines * lineHeight style) then
        selected

    else
        scrollToPixels style (toFloat ((row - style.lines // 2) * lineHeight style)) selected


{-| Replaces each of the ranges (start, end; in order, not overlapping) of the text with
`replacement`, as one change to undo, and puts the cursor after the last one.
-}
replaceRanges : Style -> String -> List ( Int, Int ) -> Model -> Model
replaceRanges style replacement ranges model =
    case List.reverse ranges of
        ( _, lastEnd ) :: _ ->
            let
                grown : Int
                grown =
                    List.foldl (\( start, end ) acc -> acc + String.length replacement - (end - start)) 0 ranges
            in
            change
                (List.map (\( start, end ) -> ( start, end, replacement )) ranges)
                { cursorPosition = lastEnd + grown, cursorSize = 0 }
                model
                |> scrollToCursor style

        [] ->
            model


{-| Replaces every match of the search with `replacement`, as one change to undo.
-}
replaceMatches : Style -> String -> Model -> Model
replaceMatches style replacement model =
    let
        size_ : Int
        size_ =
            CodeEditor.Document.matchLength model.document
    in
    replaceRanges
        style
        replacement
        (List.map (\m -> ( m.index, m.index + size_ )) (CodeEditor.Document.allMatches model.document))
        model


{-| Inserts each text at the start of its line (from 0; in order), as one change to undo.
The cursor stays where it was in the text around it.
-}
insertAtLines : Style -> List ( Int, String ) -> Model -> Model
insertAtLines style insertions model =
    let
        ranges : List ( Int, Int, String )
        ranges =
            List.map
                (\( line, inserted ) ->
                    let
                        at : Int
                        at =
                            CodeEditor.Document.lineStart
                                (clamp 0 (CodeEditor.Document.lineCount model.document - 1) line)
                                model.document
                    in
                    ( at, at, inserted )
                )
                insertions

        shift : Int -> Int
        shift position =
            List.foldl
                (\( at, _, inserted ) acc ->
                    if at <= position then
                        acc + String.length inserted

                    else
                        acc
                )
                position
                ranges

        end : Int
        end =
            model.cursorPosition + model.cursorSize
    in
    change
        ranges
        { cursorPosition = shift model.cursorPosition, cursorSize = shift end - shift model.cursorPosition }
        model
        |> scrollToCursor style


{-| Replaces the whole text with `string`, as one change to undo, keeping the cursor on the
same line and column (or as near as the new text allows) and the scroll position. Nothing
changes (nothing to undo either) if the text is already that.
-}
replaceAll : Style -> String -> Model -> Model
replaceAll style string model =
    if string == text model then
        model

    else
        let
            ( line, column ) =
                cursorLineAndColumn model

            replaced : CodeEditor.Document.Document
            replaced =
                CodeEditor.Document.replace 0 (CodeEditor.Document.length model.document) string model.document

            newLine : Int
            newLine =
                min
                    (line - hiddenLines model.document + hiddenLines replaced)
                    (CodeEditor.Document.lineCount replaced - 1)

            cursor : Int
            cursor =
                CodeEditor.Document.lineStart newLine replaced
                    + min column (CodeEditor.Document.line newLine replaced).length

            changed : Model
            changed =
                change
                    [ ( 0, CodeEditor.Document.length model.document, string ) ]
                    { cursorPosition = cursor, cursorSize = 0 }
                    model
        in
        scrollToCursor style changed



-- CHANGES SHARED WITH OTHER TEXTS


{-| What a box needs to go on where it was with a text that is saved: the text, and what there
is to undo and redo.
-}
type alias History =
    { text : String, undoHistory : List Step, redoHistory : List Step, revision : Int, nextRevision : Int }


history : Model -> History
history model =
    { text = text model
    , undoHistory = model.undoHistory
    , redoHistory = model.redoHistory
    , revision = model.revision
    , nextRevision = model.nextRevision
    }


withHistory : History -> Model
withHistory saved =
    let
        model : Model
        model =
            withText saved.text
    in
    { model
        | undoHistory = saved.undoHistory
        , redoHistory = saved.redoHistory
        , revision = saved.revision
        , nextRevision = saved.nextRevision
        , savedRevision = saved.revision
    }


{-| Makes the text `string`, as this text's part of the change `id` to several texts: one step to
undo, of only the parts of lines that differ.
-}
replaceShared : Int -> String -> Model -> Model
replaceShared id string model =
    let
        changed : Model
        changed =
            replaceDifferences string model
    in
    { changed
        | undoHistory =
            case changed.undoHistory of
                step :: rest ->
                    if changed.nextRevision == model.nextRevision then
                        changed.undoHistory

                    else
                        { step | shared = Just id } :: rest

                [] ->
                    []
    }


{-| Makes the text `string` by changing only what differs, as one step to undo.
-}
replaceDifferences : String -> Model -> Model
replaceDifferences string model =
    changeAround (differences (text model) string) model


{-| The changed ranges between two texts (as `change` takes them), each within lines that differ.
-}
differences : String -> String -> List ( Int, Int, String )
differences before after =
    let
        flush :
            { at : Int, removed : List String, added : List String, found : List ( Int, Int, String ) }
            -> List ( Int, Int, String )
        flush state =
            if List.isEmpty state.removed && List.isEmpty state.added then
                state.found

            else
                let
                    removed : List String
                    removed =
                        List.reverse state.removed

                    added : List String
                    added =
                        List.reverse state.added

                    from : Int
                    from =
                        state.at - String.length (String.concat removed)
                in
                if List.length removed == List.length added then
                    -- Each line became the one in its place, as in a rename.
                    List.map2 Tuple.pair removed added
                        |> List.foldl
                            (\( old, new ) ( at, found ) ->
                                ( at + String.length old, withoutCommonEnds at old new :: found )
                            )
                            ( from, state.found )
                        |> Tuple.second

                else
                    withoutCommonEnds from (String.concat removed) (String.concat added) :: state.found
    in
    -- Every line with the line break after it, one after the last line too (`withinText`).
    Git.Diff.lineOps (String.lines before) (String.lines after)
        |> List.foldl
            (\op state ->
                case op of
                    Git.Diff.Same line ->
                        { at = state.at + String.length line + 1, removed = [], added = [], found = flush state }

                    Git.Diff.Removed line ->
                        { state | at = state.at + String.length line + 1, removed = (line ++ "\n") :: state.removed }

                    Git.Diff.Added line ->
                        { state | added = (line ++ "\n") :: state.added }

                    Git.Diff.Skipped ->
                        state
            )
            { at = 0, removed = [], added = [], found = [] }
        |> flush
        |> List.reverse
        |> List.map (withinText (String.length before))


{-| `differences` has a line break after the text's last line, which the text doesn't have: a range that
gets to it takes the line break before instead.
-}
withinText : Int -> ( Int, Int, String ) -> ( Int, Int, String )
withinText length ( from, to, inserted ) =
    if to <= length then
        ( from, to, inserted )

    else if inserted == "" then
        ( from - 1, to - 1, "" )

    else
        ( from - 1, to - 1, "\n" ++ String.dropRight 1 inserted )


{-| The range from `at` that makes `removed` into `added`, without what they start and end with in common.
-}
withoutCommonEnds : Int -> String -> String -> ( Int, Int, String )
withoutCommonEnds at removed added =
    let
        shorter : Int
        shorter =
            min (String.length removed) (String.length added)

        start : Int
        start =
            sameLength shorter (String.toList removed) (String.toList added)

        end : Int
        end =
            sameLength (shorter - start) (List.reverse (String.toList removed)) (List.reverse (String.toList added))
    in
    ( at + start, at + String.length removed - end, String.slice start (String.length added - end) added )


{-| How many of the first characters (at most `limit`) of two are the same.
-}
sameLength : Int -> List Char -> List Char -> Int
sameLength limit a b =
    sameLengthHelp 0 limit a b


sameLengthHelp : Int -> Int -> List Char -> List Char -> Int
sameLengthHelp count limit a b =
    case ( a, b ) of
        ( first :: restA, second :: restB ) ->
            if count < limit && first == second then
                sameLengthHelp (count + 1) limit restA restB

            else
                count

        _ ->
            count


{-| The change to several texts that undo would take back next, if that is one.
-}
sharedToUndo : Model -> Maybe Int
sharedToUndo model =
    List.head model.undoHistory |> Maybe.andThen .shared


sharedToRedo : Model -> Maybe Int
sharedToRedo model =
    List.head model.redoHistory |> Maybe.andThen .shared


hasShared : Int -> Model -> Bool
hasShared id model =
    List.any (\step -> step.shared == Just id) model.undoHistory


type WithoutShared
    = -- The text without that change, but with those since.
      WithoutShared Model
      -- Something since changed the same text: that part as it was before the change, right after it, and
      -- as it is now, for a merge.
    | ChangedSince { before : String, after : String }


{-| Undoes this text's part of the change `id`, keeping what changed since, which can still be undone.
-}
withoutShared : Int -> Model -> WithoutShared
withoutShared id model =
    case splitAtShared id [] model.undoHistory of
        Just ( [], _, _ ) ->
            WithoutShared (undo model)

        Just ( later, shared, older ) ->
            case List.foldl moveStep (Just ( inverse shared.changes, [], model.nextRevision )) later of
                Just ( ranges, steps, nextRevision ) ->
                    let
                        moved : Int -> Int
                        moved =
                            movedBy ranges

                        cursor : Int
                        cursor =
                            moved model.cursorPosition
                    in
                    WithoutShared
                        { model
                            | document =
                                List.foldr
                                    (\range -> CodeEditor.Document.replace range.from range.to range.text)
                                    model.document
                                    ranges
                            , cursorPosition = cursor
                            , cursorSize = moved (model.cursorPosition + model.cursorSize) - cursor
                            , undoHistory = linkRevisions shared.revisionBefore steps ++ older
                            , redoHistory = []
                            , revision = nextRevision - 1
                            , nextRevision = nextRevision
                            , goalX = Nothing
                        }

                Nothing ->
                    let
                        after : CodeEditor.Document.Document
                        after =
                            List.foldr (\step -> unapply step.changes) model.document later
                    in
                    ChangedSince
                        { before = CodeEditor.Document.toString (unapply shared.changes after)
                        , after = CodeEditor.Document.toString after
                        }

        Nothing ->
            WithoutShared model


{-| The steps since the one of the change `id`, oldest first, that one, and those before it (newest first).
-}
splitAtShared : Int -> List Step -> List Step -> Maybe ( List Step, Step, List Step )
splitAtShared id later steps =
    case steps of
        step :: rest ->
            if step.shared == Just id then
                Just ( later, step, rest )

            else
                splitAtShared id (step :: later) rest

        [] ->
            Nothing


{-| A part of a text to replace with `text`: several are in order, don't overlap, and are all
where they say in the text before any of them is replaced.
-}
type alias Range =
    { from : Int, to : Int, text : String }


{-| What undoes a step's changes, which `change` makes from the last one back.
-}
inverse : List Change -> List Range
inverse changes =
    -- Not sorted by place: two changes can be at the same one, in this order.
    changes
        |> List.foldr
            (\made ( moved, ranges ) ->
                let
                    from : Int
                    from =
                        made.at + moved
                in
                ( moved + String.length made.inserted - String.length made.removed
                , { from = from, to = from + String.length made.inserted, text = made.removed } :: ranges
                )
            )
            ( 0, [] )
        |> Tuple.second
        |> List.reverse


{-| Where a place in a text is once the ranges are replaced.
-}
movedBy : List Range -> Int -> Int
movedBy ranges index =
    List.foldl
        (\range moved ->
            if index >= range.to then
                moved + String.length range.text - (range.to - range.from)

            else
                moved - max 0 (index - range.from)
        )
        index
        ranges


{-| A step as it is made to the text with the ranges replaced, and the ranges as they are after
it. `Nothing` if it changes the same text as one of them.
-}
moveStep : Step -> Maybe ( List Range, List Step, Int ) -> Maybe ( List Range, List Step, Int )
moveStep step =
    Maybe.andThen
        (\( ranges, steps, nextRevision ) ->
            List.foldl moveChange (Just ( ranges, [] )) step.changes
                |> Maybe.map
                    (\( after, changes ) ->
                        ( after
                        , { step
                            | changes = List.reverse changes
                            , before = movedSelection ranges step.before
                            , after = movedSelection after step.after
                            , revisionAfter = nextRevision
                          }
                            :: steps
                        , nextRevision + 1
                        )
                    )
        )


movedSelection : List Range -> Selection -> Selection
movedSelection ranges selection =
    let
        cursor : Int
        cursor =
            movedBy ranges selection.cursorPosition
    in
    { cursorPosition = cursor, cursorSize = movedBy ranges (selection.cursorPosition + selection.cursorSize) - cursor }


moveChange : Change -> Maybe ( List Range, List Change ) -> Maybe ( List Range, List Change )
moveChange made =
    Maybe.andThen
        (\( ranges, changes ) ->
            let
                end : Int
                end =
                    made.at + String.length made.removed

                longer : Int
                longer =
                    String.length made.inserted - String.length made.removed
            in
            if
                List.any
                    (\range ->
                        made.at
                            < range.to
                            && end
                            > range.from
                            || (made.at == end && made.at > range.from && made.at < range.to)
                    )
                    ranges
            then
                Nothing

            else
                Just
                    ( List.map
                        (\range ->
                            if range.from >= end then
                                { range | from = range.from + longer, to = range.to + longer }

                            else
                                range
                        )
                        ranges
                    , { made
                        | at =
                            List.foldl
                                (\range at ->
                                    if range.to <= made.at && range.from < end then
                                        at + String.length range.text - (range.to - range.from)

                                    else
                                        at
                                )
                                made.at
                                ranges
                      }
                        :: changes
                    )
        )


{-| Steps (newest first) with each starting at the version the one before it left.
-}
linkRevisions : Int -> List Step -> List Step
linkRevisions first steps =
    List.foldr
        (\step ( revision, linked ) -> ( step.revisionAfter, { step | revisionBefore = revision } :: linked ))
        ( first, [] )
        steps
        |> Tuple.second



-- SEARCHING


{-| Mark where `needle` is in the text, compared as `options` say, from now on, as the text
changes too. "" marks nothing.
-}
search : CodeEditor.Document.SearchOptions -> String -> Model -> Model
search options needle model =
    { model | document = CodeEditor.Document.search options needle model.document }


{-| Whether the box searches for something (see `search`).
-}
isSearching : Model -> Bool
isSearching model =
    CodeEditor.Document.needle model.document /= ""


{-| Whether the two boxes search for the same text.
-}
sameSearch : Model -> Model -> Bool
sameSearch a b =
    (CodeEditor.Document.needle a.document == CodeEditor.Document.needle b.document)
        && (CodeEditor.Document.searchOptions a.document == CodeEditor.Document.searchOptions b.document)


matchCount : Model -> Int
matchCount model =
    CodeEditor.Document.matchCount model.document


{-| Which match (from 1) the selection is, if it is one.
-}
matchNumber : Model -> Maybe Int
matchNumber model =
    let
        start : Int
        start =
            selectionMin model
    in
    if
        selectionMax model
            - start
            == CodeEditor.Document.matchLength model.document
            && CodeEditor.Document.matchLength model.document
            > 0
            && CodeEditor.Document.matchesBefore (start + 1) model.document
            > CodeEditor.Document.matchesBefore start model.document
    then
        Just (CodeEditor.Document.matchesBefore start model.document + 1)

    else
        Nothing


{-| The start and end of the first match that starts at or after `index`, or the first of
all (searching wraps around).
-}
nextMatch : Int -> Model -> Maybe ( Int, Int )
nextMatch index model =
    let
        found : List Int
        found =
            List.map .index (CodeEditor.Document.allMatches model.document)

        shownMatches : List Int
        shownMatches =
            List.filter (\start -> start >= shownStart model.document) found

        size_ : Int
        size_ =
            CodeEditor.Document.matchLength model.document
    in
    (case List.filter (\start -> start >= index) shownMatches of
        first :: _ ->
            Just first

        [] ->
            List.head shownMatches
    )
        |> Maybe.map (\start -> ( start, start + size_ ))


{-| The last match that starts before `index`, or the last of all.
-}
previousMatch : Int -> Model -> Maybe ( Int, Int )
previousMatch index model =
    let
        found : List Int
        found =
            List.map .index (CodeEditor.Document.allMatches model.document)
                |> List.filter (\start -> start >= shownStart model.document)
                |> List.reverse

        size_ : Int
        size_ =
            CodeEditor.Document.matchLength model.document
    in
    (case List.filter (\start -> start < index) found of
        last :: _ ->
            Just last

        [] ->
            List.head found
    )
        |> Maybe.map (\start -> ( start, start + size_ ))



-- ROWS


{-| How many characters fit on a row.
-}
columns : Style -> CodeEditor.Document.Document -> Int
columns style document =
    max 2 (innerWidth style document // max 1 (markerWidth style))


markerWidth : Style -> Int
markerWidth style =
    Coord.xRaw (Sprite.textSize style.fontSize Sprite.Mono Sprite.wrapMarker)


{-| The document with its rows counted for the box and its declarations worked out (cheap
when they already are).
-}
fitted : Style -> Model -> Model
fitted style model =
    { model
        | document =
            CodeEditor.Document.withColumns (columns style model.document) model.document
                |> CodeEditor.Document.withDeclarations
    }


rowCount : Style -> Model -> Int
rowCount style model =
    CodeEditor.Document.rowCount (columns style model.document) model.document
        - hiddenRows (columns style model.document) model.document


{-| The row (from 0) caret `index` is on: where a line wraps, the start of the next row.
-}
rowOfIndex : Style -> CodeEditor.Document.Document -> Int -> Int
rowOfIndex style document index =
    let
        c : Int
        c =
            columns style document

        ( line, column ) =
            CodeEditor.Document.position index document
    in
    max 0
        (CodeEditor.Document.firstRowOf c line document
            + CodeEditor.Document.rowInLine c (CodeEditor.Document.line line document).length column
            - hiddenRows c document
        )


{-| Where the cursor shows in the box, as it is scrolled now, in UI pixels from the box's
top left: the left of the caret and the bottom of its row. For a menu by the cursor.
-}
caretPosition : Style -> Model -> Coord Units.UiPixels
caretPosition style model =
    let
        row : Int
        row =
            cursorRow style model
    in
    Coord.xy
        (pad
            + gutter style model.document
            + caretWidth style
            + rowX style (rowAt style model.document row) model.cursorPosition
        )
        (pad + (row + 1) * lineHeight style - shownPixels style model)


cursorRow : Style -> Model -> Int
cursorRow style model =
    rowOfIndex style model.document model.cursorPosition


{-| Row `n`, or an empty one if there is no such row.
-}
rowAt : Style -> CodeEditor.Document.Document -> Int -> CodeEditor.Document.Row
rowAt style document n =
    CodeEditor.Document.rows (columns style document) (n + hiddenRows (columns style document) document) 1 document
        |> List.head
        |> Maybe.withDefault
            { line = 0
            , index = 0
            , column = 0
            , text = ""
            , first = True
            , last = True
            , lineData = CodeEditor.Document.line 0 document
            }


rowEnd : CodeEditor.Document.Row -> Int
rowEnd row =
    row.index + String.length row.text



-- THE HIDDEN HEADER


{-| How many lines at the top of the text are hidden: the module's header, which is the
`module` line, the module's doc comment, the imports and the blank lines after them. The
Code app writes the header itself (the imports from the names the code uses, the exposing
list from Alt+Enter), so the box shows only the declarations. The rows, the cursor and the
selection start after it.

The last line always shows, so an empty module has a line to type on.

-}
hiddenLines : CodeEditor.Document.Document -> Int
hiddenLines document =
    min (CodeEditor.Document.lineCount document - 1) (CodeEditor.Header.length (lineOf document))


{-| Line `n` of the text, if there is one.
-}
lineOf : CodeEditor.Document.Document -> Int -> Maybe String
lineOf document n =
    if n >= 0 && n < CodeEditor.Document.lineCount document then
        Just (CodeEditor.Document.line n document).text

    else
        Nothing


{-| What the module exposes, as its `module` line says.
-}
exposed : Model -> CodeEditor.Header.Exposing
exposed model =
    CodeEditor.Header.exposing_ (lineOf model.document)


{-| The text's top-level declarations, each with its syntax tree, kept up to date as the
text changes (see CodeEditor.Declarations).
-}
declarations : Model -> List CodeEditor.Declarations.Declaration
declarations model =
    CodeEditor.Declarations.list (CodeEditor.Document.declarations model.document)


{-| The lines before the first declaration: the `module` line and the imports.
-}
headerLines : Model -> List String
headerLines model =
    let
        count : Int
        count =
            declarations model
                |> List.head
                |> Maybe.map .firstLine
                |> Maybe.withDefault (CodeEditor.Document.lineCount model.document)
    in
    List.range 0 (count - 1) |> List.filterMap (lineOf model.document)


{-| The model with its declarations worked out, or nothing when they already are. They
aren't saved with the Model, so after a restart `declarations` would parse the whole text
each time it is asked, until the text first changes.
-}
withDeclarations : Model -> Maybe Model
withDeclarations model =
    if CodeEditor.Document.builtDeclarations model.document == CodeEditor.Declarations.empty then
        Just { model | document = CodeEditor.Document.withDeclarations model.document }

    else
        Nothing


{-| Whether the text declares a custom type `name` (`type name`, not `type alias name`).
-}
declaresCustomType : String -> Model -> Bool
declaresCustomType name model =
    let
        line : String
        line =
            "type " ++ name

        find : Int -> Bool
        find n =
            if n >= CodeEditor.Document.lineCount model.document then
                False

            else
                let
                    text_ : String
                    text_ =
                        (CodeEditor.Document.line n model.document).text
                in
                if text_ == line || String.startsWith (line ++ " ") text_ then
                    True

                else
                    find (n + 1)
    in
    find (hiddenLines model.document)


{-| Where the text after the hidden header starts.
-}
shownStart : CodeEditor.Document.Document -> Int
shownStart document =
    CodeEditor.Document.lineStart (hiddenLines document) document


{-| How many rows the hidden header would take, with `c` columns.
-}
hiddenRows : Int -> CodeEditor.Document.Document -> Int
hiddenRows c document =
    CodeEditor.Document.firstRowOf c (hiddenLines document) document


indent : Style -> CodeEditor.Document.Row -> Int
indent style row =
    if row.first then
        0

    else
        markerWidth style


{-| How far caret `index` (on `row`) is from the left of the text, in UI pixels.
-}
rowX : Style -> CodeEditor.Document.Row -> Int -> Int
rowX style row index =
    indent style row + caretX (carets style row.text) (index - row.index)


{-| The caret on `row` nearest `x` UI pixels from the left of the text. Not the end of a
row that wraps on, which is where the next row starts.
-}
indexAtX : Style -> CodeEditor.Document.Row -> Int -> Int
indexAtX style row x =
    let
        positions : List Int
        positions =
            if row.last then
                carets style row.text

            else
                carets style row.text |> List.take (String.length row.text)
    in
    row.index + nearestCaret positions (x - indent style row)


carets : Style -> String -> List Int
carets style line =
    Sprite.caretPositions style.fontSize Sprite.Mono line |> List.map Quantity.unwrap


caretX : List Int -> Int -> Int
caretX positions index =
    List.drop index positions |> List.head |> Maybe.withDefault 0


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



-- WORDS


{-| Where Left goes from caret `index`: over a whole emoji, or a character. Before the start
of the text at the start.
-}
stepBack : CodeEditor.Document.Document -> Int -> Int
stepBack document index =
    let
        ( line, column ) =
            CodeEditor.Document.position index document
    in
    if column == 0 then
        index - 1

    else
        index - column + Emoji.stepBack (CodeEditor.Document.line line document).text column


{-| Where Right goes from caret `index`, the same way. Past the end of the text at the end.
-}
stepForward : CodeEditor.Document.Document -> Int -> Int
stepForward document index =
    let
        ( line, column ) =
            CodeEditor.Document.position index document

        shown : CodeEditor.Document.Line
        shown =
            CodeEditor.Document.line line document
    in
    if column >= shown.length then
        index + 1

    else
        index - column + Emoji.stepForward shown.text column


{-| Where Ctrl+Left goes from caret `index` (see `TextInput.wordStart`): within its line,
or from the start of a line back over the one line break.
-}
wordStart : CodeEditor.Document.Document -> Int -> Int
wordStart document index =
    let
        ( line, column ) =
            CodeEditor.Document.position index document
    in
    if column == 0 then
        if line > 0 then
            index - 1

        else
            index

    else
        index - column + TextInput.wordStart (CodeEditor.Document.line line document).text column


{-| Where Ctrl+Right goes from caret `index`, the same way forwards.
-}
wordEnd : CodeEditor.Document.Document -> Int -> Int
wordEnd document index =
    let
        ( line, column ) =
            CodeEditor.Document.position index document

        lineText : String
        lineText =
            (CodeEditor.Document.line line document).text
    in
    if column >= String.length lineText then
        if line < CodeEditor.Document.lineCount document - 1 then
            index + 1

        else
            index

    else
        index - column + TextInput.wordEnd lineText column


{-| Puts four spaces at the start of each line a selection spanning several lines touches
(not the last one if the selection ends at its very start), as one change to undo, keeping
the selection on the same text. `Nothing` if the selection is within one line.
-}
indentLines : Model -> Maybe Model
indentLines model =
    let
        document : CodeEditor.Document.Document
        document =
            model.document

        ( first, _ ) =
            CodeEditor.Document.position (selectionMin model) document

        ( last, lastColumn ) =
            CodeEditor.Document.position (selectionMax model) document

        lastIncluded : Int
        lastIncluded =
            if lastColumn == 0 && last > first then
                last - 1

            else
                last

        starts : List Int
        starts =
            List.range first lastIncluded
                |> List.map (\n -> CodeEditor.Document.lineStart n document)

        shiftBy : (Int -> Int -> Bool) -> Int -> Int
        shiftBy before position =
            position + 4 * List.length (List.filter (\start -> before start position) starts)

        newMin : Int
        newMin =
            shiftBy (<) (selectionMin model)

        newMax : Int
        newMax =
            shiftBy (<=) (selectionMax model)

        newCursor : Int
        newCursor =
            if model.cursorSize >= 0 then
                newMin

            else
                newMax

        newSize : Int
        newSize =
            if model.cursorSize >= 0 then
                newMax - newMin

            else
                newMin - newMax
    in
    if last == first || model.cursorSize == 0 then
        Nothing

    else
        Just
            (change
                (List.map (\start -> ( start, start, "    " )) starts)
                { cursorPosition = newCursor, cursorSize = newSize }
                model
            )


{-| Takes up to four spaces (or one tab) off the start of each line the selection touches, as
one change to undo, keeping the selection on the same text. `Nothing` if none of the lines
starts with whitespace.
-}
outdent : Model -> Maybe Model
outdent model =
    let
        document : CodeEditor.Document.Document
        document =
            model.document

        ( first, _ ) =
            CodeEditor.Document.position (selectionMin model) document

        ( last, _ ) =
            CodeEditor.Document.position (selectionMax model) document

        -- Each line's start and the whitespace to remove from it.
        removals : List ( Int, Int )
        removals =
            CodeEditor.Document.lines first (last - first + 1) document
                |> List.filterMap
                    (\( n, l ) ->
                        let
                            start : Int
                            start =
                                CodeEditor.Document.lineStart n document

                            spaces : Int
                            spaces =
                                if String.startsWith "\t" l.text then
                                    1

                                else
                                    leadingSpaces l.text
                        in
                        if spaces > 0 then
                            Just ( start, start + spaces )

                        else
                            Nothing
                    )

        -- Where a position in the text is once the whitespace is gone.
        moved : Int -> Int
        moved position =
            List.foldl
                (\( from, to ) acc -> acc - (min position to - min position from))
                position
                removals

        anchor : Int
        anchor =
            model.cursorPosition + model.cursorSize

        newCursor : Int
        newCursor =
            moved model.cursorPosition
    in
    if List.isEmpty removals then
        Nothing

    else
        Just
            (change
                (List.map (\( from, to ) -> ( from, to, "" )) removals)
                { cursorPosition = newCursor, cursorSize = moved anchor - newCursor }
                model
            )


takeWhileBlank : List Char -> List Char
takeWhileBlank chars =
    case chars of
        ch :: rest ->
            if ch == ' ' || ch == '\t' then
                ch :: takeWhileBlank rest

            else
                []

        [] ->
            []


{-| How many spaces (at most four) a line starts with.
-}
leadingSpaces : String -> Int
leadingSpaces string =
    String.left 4 string
        |> String.toList
        |> List.foldl
            (\ch ( count, going ) ->
                if going && ch == ' ' then
                    ( count + 1, True )

                else
                    ( count, False )
            )
            ( 0, True )
        |> Tuple.first


{-| The first and last of the lines the selection touches (not the last one if the selection
ends at its very start), or the cursor's line.
-}
selectedLines : Model -> ( Int, Int )
selectedLines model =
    let
        ( first, _ ) =
            CodeEditor.Document.position (selectionMin model) model.document

        ( last, lastColumn ) =
            CodeEditor.Document.position (selectionMax model) model.document
    in
    ( first
    , if lastColumn == 0 && last > first then
        last - 1

      else
        last
    )


{-| Makes changes (in order, none overlapping), as one step to undo, keeping the cursor and
the selection on the same text. Text put in where one of them is goes before it.
-}
changeAround : List ( Int, Int, String ) -> Model -> Model
changeAround ranges model =
    let
        moved : Int -> Int
        moved index =
            List.foldl
                (\( from, to, inserted ) acc ->
                    if index >= to then
                        acc + String.length inserted - (to - from)

                    else
                        acc - max 0 (index - from)
                )
                index
                ranges

        cursor : Int
        cursor =
            moved model.cursorPosition
    in
    change
        ranges
        { cursorPosition = cursor, cursorSize = moved (model.cursorPosition + model.cursorSize) - cursor }
        model


{-| Ctrl+/: makes the selected lines (or the cursor's) comments, or, if they all are
already, code again. Blank lines stay as they are.
-}
toggleComments : Model -> Model
toggleComments model =
    let
        ( first, last ) =
            selectedLines model

        -- Each line's start, its text and how many blanks it starts with.
        written : List { start : Int, text : String, blanks : Int }
        written =
            CodeEditor.Document.lines first (last - first + 1) model.document
                |> List.filterMap
                    (\( n, l ) ->
                        if String.trim l.text == "" then
                            Nothing

                        else
                            Just
                                { start = CodeEditor.Document.lineStart n model.document
                                , text = l.text
                                , blanks = List.length (takeWhileBlank (String.toList l.text))
                                }
                    )

        -- The dashes line up, at the line that is indented least.
        column : Int
        column =
            List.map .blanks written |> List.minimum |> Maybe.withDefault 0
    in
    if List.all (\l -> String.startsWith "--" (String.dropLeft l.blanks l.text)) written then
        changeAround
            (List.map
                (\l ->
                    ( l.start + l.blanks
                    , l.start
                        + l.blanks
                        + (if String.startsWith "-- " (String.dropLeft l.blanks l.text) then
                            3

                           else
                            2
                          )
                    , ""
                    )
                )
                written
            )
            model

    else
        changeAround (List.map (\l -> ( l.start + column, l.start + column, "-- " )) written) model


{-| Ctrl+D: the selection a second time after itself, selected, or without one, the cursor's
line again under it, with the cursor in the new one.
-}
duplicate : Model -> Model
duplicate model =
    if model.cursorSize == 0 then
        let
            ( line, _ ) =
                CodeEditor.Document.position model.cursorPosition model.document

            lineText : String
            lineText =
                (CodeEditor.Document.line line model.document).text

            length : Int
            length =
                String.length lineText

            end : Int
            end =
                CodeEditor.Document.lineStart line model.document + length
        in
        change
            [ ( end, end, "\n" ++ lineText ) ]
            { cursorPosition = model.cursorPosition + length + 1, cursorSize = 0 }
            model

    else
        let
            copy : String
            copy =
                selectedText model
        in
        change
            [ ( selectionMax model, selectionMax model, copy ) ]
            { cursorPosition = model.cursorPosition + String.length copy, cursorSize = model.cursorSize }
            model


{-| Swaps the selected lines (or the cursor's) with the line above them, or below, keeping
the selection on them.
-}
moveLines : Style -> { up : Bool } -> Model -> Model
moveLines style { up } model0 =
    let
        model : Model
        model =
            fitted style model0

        ( first, last ) =
            selectedLines model

        textOf : Int -> Int -> String
        textOf from to =
            CodeEditor.Document.lines from (to - from + 1) model.document
                |> List.map (\( _, l ) -> l.text)
                |> String.join "\n"

        moving : String
        moving =
            textOf first last

        -- Swaps two texts next to each other: `above` starts on line `from`.
        swap : Int -> String -> String -> Int -> Model
        swap from above below cursorMoves =
            let
                start : Int
                start =
                    CodeEditor.Document.lineStart from model.document
            in
            change
                [ ( start, start + String.length above + 1 + String.length below, below ++ "\n" ++ above ) ]
                { cursorPosition = model.cursorPosition + cursorMoves, cursorSize = model.cursorSize }
                model
    in
    scrollToCursor style
        (if up then
            if first <= hiddenLines model.document then
                model

            else
                let
                    above : String
                    above =
                        textOf (first - 1) (first - 1)
                in
                swap (first - 1) above moving (negate (String.length above) - 1)

         else if last >= CodeEditor.Document.lineCount model.document - 1 then
            model

         else
            let
                below : String
                below =
                    textOf (last + 1) (last + 1)
            in
            swap first moving below (String.length below + 1)
        )


{-| Join Lines (Ctrl+Shift+J): the line break after the cursor's line goes, and so does the
next line's indentation, leaving one space between the two (none if either side is empty
or the first ends in a space). With a selection, every line it touches is joined into one
(a selection inside a single line still joins that line with the next). The cursor ends
where the first join happened.
-}
joinLines : Model -> Model
joinLines model =
    let
        document : CodeEditor.Document.Document
        document =
            model.document

        ( first, _ ) =
            CodeEditor.Document.position (selectionMin model) document

        ( last, _ ) =
            CodeEditor.Document.position (selectionMax model) document

        group : List String
        group =
            CodeEditor.Document.lines first (max 1 (last - first) + 1) document |> List.map (\( _, l ) -> l.text)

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
                model

            else
                let
                    start : Int
                    start =
                        CodeEditor.Document.lineStart first document

                    end : Int
                    end =
                        start + String.length (String.join "\n" group)
                in
                change
                    [ ( start, end, List.foldl joinTwo headLine others ) ]
                    { cursorPosition = start + String.length headLine, cursorSize = 0 }
                    model

        [] ->
            model



-- KEYS


keyMsg : Style -> Bool -> Bool -> Keyboard.Key -> Model -> ( Model, TextInput.OutMsg )
keyMsg style ctrl shift key model0 =
    let
        model =
            fitted style model0

        document =
            model.document

        length =
            CodeEditor.Document.length document

        lastRow =
            rowCount style model - 1

        row =
            cursorRow style model

        rowData =
            rowAt style document row

        x =
            Maybe.withDefault (rowX style rowData model.cursorPosition) model.goalX

        ( line, _ ) =
            cursorLineAndColumn model

        lineStart =
            CodeEditor.Document.lineStart line document

        move index =
            ( moveTo shift index model, TextInput.NoOutMsg )

        edit changed =
            ( changed, TextInput.NoOutMsg )

        toRow target =
            if target < 0 then
                shownStart document

            else if target > lastRow then
                length

            else
                indexAtX style (rowAt style document target) x

        -- Up and Down keep aiming for the same column; every other key forgets it.
        moveVertically index =
            ( { model | goalX = Just x } |> moveTo shift index, TextInput.NoOutMsg )

        page =
            max 1 (style.lines - 1)

        byWord to =
            if model.cursorSize /= 0 then
                edit (deleteSelection model)

            else
                edit
                    (deleteRange
                        (max (shownStart document) (min to model.cursorPosition))
                        (max to model.cursorPosition)
                        model
                    )

        collapsed =
            model.cursorSize == 0
    in
    (if ctrl then
        case key of
            Keyboard.Character "c" ->
                ( model
                , TextInput.CopyText
                    (if collapsed then
                        (CodeEditor.Document.line line document).text ++ "\n"

                     else
                        selectedText model
                    )
                )

            Keyboard.Character "x" ->
                if collapsed then
                    ( deleteRange
                        lineStart
                        (min length (lineStart + (CodeEditor.Document.line line document).length + 1))
                        model
                    , TextInput.CopyText ((CodeEditor.Document.line line document).text ++ "\n")
                    )

                else
                    ( deleteSelection model, TextInput.CopyText (selectedText model) )

            Keyboard.Character "z" ->
                edit (undo model)

            Keyboard.Character "y" ->
                edit (redo model)

            Keyboard.Character "Z" ->
                edit (redo model)

            Keyboard.Character "a" ->
                ( { model | cursorPosition = length, cursorSize = shownStart document - length }, TextInput.NoOutMsg )

            Keyboard.Character "/" ->
                edit (toggleComments model)

            Keyboard.Character "d" ->
                edit (duplicate model)

            Keyboard.Character "J" ->
                if shift then
                    edit (joinLines model)

                else
                    ( model, TextInput.NoOutMsg )

            Keyboard.Home ->
                move (shownStart document)

            Keyboard.End ->
                move length

            Keyboard.ArrowLeft ->
                move (wordStart document model.cursorPosition)

            Keyboard.ArrowRight ->
                move (wordEnd document model.cursorPosition)

            Keyboard.Backspace ->
                byWord (wordStart document model.cursorPosition)

            Keyboard.Delete ->
                byWord (wordEnd document model.cursorPosition)

            _ ->
                ( model, TextInput.NoOutMsg )

     else
        case key of
            Keyboard.Character string ->
                edit (insert string model)

            Keyboard.Spacebar ->
                edit (insert " " model)

            Keyboard.Enter ->
                let
                    -- The new line starts with the indentation of this one (as much of it
                    -- as is before the cursor).
                    lineText : String
                    lineText =
                        (CodeEditor.Document.line line document).text

                    indentation : String
                    indentation =
                        String.left
                            (selectionMin model - lineStart)
                            (String.fromList (takeWhileBlank (String.toList lineText)))

                    ( minLine, minColumn ) =
                        CodeEditor.Document.position (selectionMin model) document

                    -- And one step further in after a line that something goes under.
                    step : String
                    step =
                        if opensBlock (String.left minColumn (CodeEditor.Document.line minLine document).text) then
                            "    "

                        else
                            ""
                in
                edit (insert ("\n" ++ indentation ++ step) model)

            Keyboard.Tab ->
                if shift then
                    case outdent model of
                        Just outdented ->
                            edit outdented

                        Nothing ->
                            edit (insert "    " model)

                else
                    case indentLines model of
                        Just indented ->
                            edit indented

                        Nothing ->
                            edit (insert "    " model)

            Keyboard.ArrowUp ->
                moveVertically (toRow (row - 1))

            Keyboard.ArrowDown ->
                moveVertically (toRow (row + 1))

            Keyboard.PageUp ->
                moveVertically (toRow (row - page))

            Keyboard.PageDown ->
                moveVertically (toRow (row + page))

            Keyboard.Home ->
                -- To where the code on the line starts, and from there to the line's start.
                let
                    codeStart : Int
                    codeStart =
                        lineStart
                            + List.length (takeWhileBlank (String.toList (CodeEditor.Document.line line document).text))
                in
                move
                    (if model.cursorPosition == codeStart then
                        lineStart

                     else
                        codeStart
                    )

            Keyboard.End ->
                move (lineStart + (CodeEditor.Document.line line document).length)

            Keyboard.ArrowLeft ->
                if shift then
                    move (stepBack document model.cursorPosition)

                else if collapsed then
                    move (stepBack document model.cursorPosition)

                else
                    move (selectionMin model)

            Keyboard.ArrowRight ->
                if shift then
                    move (stepForward document model.cursorPosition)

                else if collapsed then
                    move (stepForward document model.cursorPosition)

                else
                    move (selectionMax model)

            Keyboard.Backspace ->
                if not collapsed then
                    edit (deleteSelection model)

                else if model.cursorPosition > shownStart document then
                    let
                        column : Int
                        column =
                            model.cursorPosition - lineStart

                        -- In a line's indentation, back to the step of four before.
                        count : Int
                        count =
                            if
                                column
                                    > 0
                                    && String.left column (CodeEditor.Document.line line document).text
                                    == String.repeat column " "
                            then
                                modBy 4 (column - 1) + 1

                            else
                                model.cursorPosition - stepBack document model.cursorPosition
                    in
                    edit (deleteRange (model.cursorPosition - count) model.cursorPosition model)

                else
                    ( model, TextInput.NoOutMsg )

            Keyboard.Delete ->
                if shift then
                    ( model, TextInput.NoOutMsg )

                else if not collapsed then
                    edit (deleteSelection model)

                else if model.cursorPosition < length then
                    edit (deleteRange model.cursorPosition (stepForward document model.cursorPosition) model)

                else
                    ( model, TextInput.NoOutMsg )

            _ ->
                ( model, TextInput.NoOutMsg )
    )
        |> Tuple.mapFirst (scrollToCursor style)
        |> Tuple.mapFirst
            (\next ->
                if isVertical key && not ctrl then
                    next

                else
                    { next | goalX = Nothing }
            )


{-| Whether what goes on the line after this one is indented further than it, as elm-format
has it: after `=`, `->`, `of`, `let`, `then`, `else`, or the `:` of a type annotation.
-}
opensBlock : String -> Bool
opensBlock line =
    if String.startsWith "--" (String.trimLeft line) then
        False

    else
        case List.reverse (String.words line) of
            last :: _ ->
                List.member last [ "=", "->", "of", "let", "then", "else", ":" ]

            [] ->
                False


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



-- SCROLLING


{-| Scroll the smallest amount that shows the cursor's row, at once.
-}
scrollToCursor : Style -> Model -> Model
scrollToCursor style model0 =
    let
        model =
            fitted style model0

        height =
            toFloat (lineHeight style)

        top =
            toFloat (cursorRow style model) * height

        shown =
            negate (Quantity.unwrap model.target)
    in
    if top < shown then
        scrollToPixels style top model

    else if top + height > shown + height * toFloat style.lines then
        scrollToPixels style (top + height - height * toFloat style.lines) model

    else
        model


{-| How far the text can scroll, in UI pixels.
-}
maxScroll : Style -> Model -> Quantity Float Units.UiPixels
maxScroll style model =
    Units.ui (toFloat (lineHeight style * (rowCount style model - style.lines)))


{-| The mouse wheel or a touchpad scrolled the text, as a viewport scrolls (Scroll.elm).
-}
scroll : Style -> Scroll.By -> Model -> Model
scroll style scrollBy model0 =
    let
        model =
            fitted style model0
    in
    Scroll.by scrollBy (maxScroll style model) model



-- MOUSE


{-| The position in the text under the mouse, with the box at `position`.
-}
indexAt : Style -> Coord Units.UiPixels -> Coord Units.UiPixels -> Model -> Int
indexAt style mousePosition position model =
    let
        ( mx, my ) =
            Coord.toTuple (Coord.minus position mousePosition)

        row =
            -- rounded down, so above the box is the row before the first in view
            floor ((toFloat (my - pad) + scrolledPixels style model) / toFloat (lineHeight style))
    in
    if row < 0 then
        shownStart model.document

    else if row >= rowCount style model then
        CodeEditor.Document.length model.document

    else
        indexAtX style (rowAt style model.document row) (mx - pad - gutter style model.document - caretWidth style)


{-| The mouse went down at `mousePosition`, with the box at `position`: on the scroll bar
it grabs it, else it moves the cursor there (two clicks in a row select the word there,
three select the line; with Shift it extends the selection).
-}
mouseDown : Time.Posix -> Bool -> Style -> Coord Units.UiPixels -> Coord Units.UiPixels -> Model -> Model
mouseDown time shift style mousePosition position model0 =
    let
        model =
            fitted style model0

        onTrack : Coord Units.UiPixels
        onTrack =
            Coord.minus (Coord.plus (scrollbarPosition style) position) mousePosition

        geometry : Scrollbar.Geometry
        geometry =
            scrollbarGeometry style model
    in
    if Scrollbar.isOver geometry onTrack then
        case Scrollbar.press geometry (scrolledPixels style model) (Coord.yRaw onTrack) of
            Just { grab, scrolled } ->
                scrollToPixels style scrolled { model | grab = Just grab }

            Nothing ->
                model

    else
        let
            index : Int
            index =
                indexAt style mousePosition position model

            ( clicks, clicked ) =
                registerClick time index model
        in
        if shift then
            { clicked | lastClick = Nothing, goalX = Nothing } |> moveTo True index

        else
            let
                ( line, column ) =
                    CodeEditor.Document.position index model.document

                start : Int
                start =
                    CodeEditor.Document.lineStart line model.document

                lineText : String
                lineText =
                    (CodeEditor.Document.line line model.document).text
            in
            if clicks >= 3 then
                { clicked
                    | cursorPosition = start + String.length lineText
                    , cursorSize = negate (String.length lineText)
                    , goalX = Nothing
                }

            else
                let
                    picked : TextInput.State
                    picked =
                        TextInput.selectClicks
                            clicks
                            column
                            { cursorPosition = column, cursorSize = 0, text = lineText }
                in
                { clicked
                    | cursorPosition = start + picked.cursorPosition
                    , cursorSize = picked.cursorSize
                    , goalX = Nothing
                }


registerClick : Time.Posix -> Int -> Model -> ( Int, Model )
registerClick time index model =
    let
        ( clicks, input ) =
            TextInput.registerClick
                time
                index
                { current = { cursorPosition = 0, cursorSize = 0, text = "" }
                , undoHistory = []
                , redoHistory = []
                , lastClick = model.lastClick
                }
    in
    ( clicks, { model | lastClick = input.lastClick } )


{-| The mouse moved with its button down: drag the scroll bar if it went down on it, else
select from where it went down to here, scrolling if it is above or below the box.
-}
mouseDownMove : Style -> Coord Units.UiPixels -> Coord Units.UiPixels -> Model -> Model
mouseDownMove style mousePosition position model0 =
    let
        model =
            fitted style model0
    in
    case model.grab of
        Just grab ->
            scrollToPixels
                style
                (Scrollbar.drag
                    (scrollbarGeometry style model)
                    grab
                    (Coord.yRaw mousePosition - Coord.yRaw position - pad)
                )
                model

        Nothing ->
            { model | goalX = Nothing }
                |> moveTo True (indexAt style mousePosition position model)
                |> scrollToCursor style


mouseUp : Model -> Model
mouseUp =
    TextInputMultiline.mouseUp


{-| Whether a point (from the box's top left) is on the scroll bar.
-}
overScrollbar : Style -> Coord Units.UiPixels -> Model -> Bool
overScrollbar style point model =
    Scrollbar.isOver (scrollbarGeometry style model) (Coord.minus (scrollbarPosition style) point)


scrollbarGeometry : Style -> Model -> Scrollbar.Geometry
scrollbarGeometry style model =
    { track = lineHeight style * style.lines
    , content = lineHeight style * rowCount style model
    }


scrollbarPosition : Style -> Coord Units.UiPixels
scrollbarPosition style =
    Coord.xy (width style - pad - Scrollbar.width) pad


scrolledPixels : Style -> Model -> Float
scrolledPixels style model =
    Scroll.shown (maxScroll style model) model


shownPixels : Style -> Model -> Int
shownPixels style model =
    round (scrolledPixels style model)


{-| Scroll to the row nearest `pixels` down.
-}
scrollToPixels : Style -> Float -> Model -> Model
scrollToPixels style pixels model =
    Scroll.jumpTo (maxScroll style model) pixels model



-- VIEW


{-| Between the border and the text, on every side, in UI pixels.
-}
pad : Int
pad =
    4


lineHeight : Style -> Int
lineHeight style =
    Quantity.unwrap (Sprite.lineHeight style.fontSize)


caretWidth : Style -> Int
caretWidth style =
    max 1 (lineHeight style // 20)


width : Style -> Int
width style =
    Quantity.unwrap style.width


size : Style -> Coord Units.UiPixels
size style =
    Coord.xy (width style) (lineHeight style * style.lines + 2 * pad)


{-| The pixels between the box's pad that text shows in (the scroll bar lies over it).
-}
innerWidth : Style -> CodeEditor.Document.Document -> Int
innerWidth style document =
    width style - 2 * pad - 2 * caretWidth style - gutter style document


{-| The width of the margin line numbers are drawn in: wide enough for the last line's
number and a gap.
-}
gutter : Style -> CodeEditor.Document.Document -> Int
gutter style document =
    String.length (String.fromInt (CodeEditor.Document.lineCount document))
        * Coord.xRaw (Sprite.textSize style.fontSize Sprite.Mono "0")
        + 2
        * pad


view :
    Units.UiScale
    -> Bounds Units.UiPixels
    -> Style
    -> Coord Units.UiPixels
    -> Bool
    -> Underlines
    -> Model
    -> List (Sprite.Triangle Units.DevicePixels)
view scale viewport style offset hasFocus underlines model =
    let
        document =
            model.document

        c =
            columns style document

        margin =
            gutter style document

        ( x, y ) =
            Coord.toTuple offset

        height =
            lineHeight style

        textLeft =
            x + pad + margin + caretWidth style

        clip =
            { left = x + pad + margin, right = x + width style - pad }

        -- The text area, where rows partly scrolled out of it are cut off.
        textArea : Bounds Units.UiPixels
        textArea =
            Bounds.fromTopLeftAndSize
                (Coord.xy (x + pad + margin) (y + pad))
                (Coord.xy (width style - 2 * pad - margin) (height * style.lines))
                |> Bounds.intersection viewport
                |> Maybe.withDefault (Bounds.fromTopLeftAndSize offset Coord.origin)

        first =
            floor (scrolledPixels style model / toFloat height)

        visible : List ( Int, CodeEditor.Document.Row )
        visible =
            CodeEditor.Document.rows c (first + hiddenRows c document) (style.lines + 1) document
                |> List.indexedMap (\n row -> ( first + n, row ))

        top n =
            y + pad + n * height - shownPixels style model

        selectionStart =
            selectionMin model

        selectionEnd =
            selectionMax model

        ( boxWidth, boxHeight ) =
            Coord.toTuple (size style)

        box =
            Sprite.rectangle
                (if hasFocus then
                    Color.highlightColor

                 else
                    Color.outlineColor
                )
                viewport
                offset
                (size style)
                ++ Sprite.rectangle
                    Color.fillColor3
                    viewport
                    (Coord.xy (x + pad) (y + pad))
                    (Coord.xy (boxWidth - 2 * pad) (boxHeight - 2 * pad))

        -- The cursor's line, every row of it, across the whole text area: shown whether or
        -- not the box has the focus, so it still marks the place when something else has.
        cursorLine : List (Sprite.Triangle Units.UiPixels)
        cursorLine =
            let
                line : Int
                line =
                    (rowAt style document (cursorRow style model)).line
            in
            List.concatMap
                (\( n, row ) ->
                    if row.line == line then
                        Sprite.rectangle
                            Color.focusedInputColor
                            textArea
                            (Coord.xy (x + pad) (top n))
                            (Coord.xy (boxWidth - 2 * pad) height)

                    else
                        []
                )
                visible

        -- From `from` to `to` on a row, cut off at the sides of the text area.
        band color n row from to extra =
            let
                positions =
                    carets style row.text

                left =
                    textLeft + indent style row + caretX positions (from - row.index)

                right =
                    textLeft + indent style row + caretX positions (to - row.index) + extra
            in
            Sprite.rectangle
                color
                textArea
                (Coord.xy (max clip.left left) (top n))
                (Coord.xy (max 0 (min clip.right right - max clip.left left)) height)

        -- Each row's part of the selection, with a bit more past the end of a line when
        -- the selection goes on to the next line, so a selected empty line shows.
        selection =
            if model.cursorSize == 0 then
                []

            else
                List.concatMap
                    (\( n, row ) ->
                        let
                            end =
                                rowEnd row

                            from =
                                max selectionStart row.index

                            to =
                                min selectionEnd end
                        in
                        if from > to || (from == to && (selectionEnd <= end || not row.last)) then
                            []

                        else
                            band
                                Color.selectionColor
                                n
                                row
                                from
                                to
                                (if row.last && selectionEnd > end then
                                    height // 3

                                 else
                                    0
                                )
                    )
                    visible

        matchSize =
            CodeEditor.Document.matchLength document

        -- A thin band along the bottom of the row.
        underline n row from to =
            let
                positions =
                    carets style row.text

                left =
                    textLeft + indent style row + caretX positions (from - row.index)

                right =
                    textLeft + indent style row + caretX positions (to - row.index)

                thickness =
                    max 1 (height // 8)
            in
            Sprite.rectangle
                Color.errorColor
                textArea
                (Coord.xy (max clip.left left) (top n + height - thickness))
                (Coord.xy (max 0 (min clip.right right - max clip.left left)) thickness)

        place line column =
            CodeEditor.Document.lineStart (line - 1) document + column - 1

        problems : List ( Int, Int )
        problems =
            List.map
                (\region ->
                    ( place region.startLine region.startColumn
                    , max (place region.startLine region.startColumn + 1) (place region.endLine region.endColumn)
                    )
                )
                underlines.regions

        -- The problems a check found, on each row, while the text is the version it checked.
        problemMarks =
            if underlines.revision /= model.revision then
                []

            else
                List.concatMap
                    (\( n, row ) ->
                        List.concatMap
                            (\( problemFrom, problemTo ) ->
                                let
                                    from =
                                        max problemFrom row.index

                                    to =
                                        min problemTo (rowEnd row)
                                in
                                if from < to then
                                    underline n row from to

                                else
                                    []
                            )
                            problems
                    )
                    visible

        -- The other places the name under the cursor is written (Code.Locals.occurrences).
        sameNames =
            if model.cursorSize /= 0 then
                []

            else
                let
                    ( caretLine, caretColumn ) =
                        CodeEditor.Document.position model.cursorPosition document

                    ranges : List ( Int, Int )
                    ranges =
                        Code.Locals.occurrences
                            ( caretLine + 1, caretColumn + 1 )
                            (CodeEditor.Declarations.list (CodeEditor.Document.builtDeclarations document))
                            |> List.map
                                (\(Compiler.Core.Annotation.Region (Compiler.Core.Annotation.Position startLine startColumn) (Compiler.Core.Annotation.Position endLine endColumn)) ->
                                    ( place startLine startColumn, place endLine endColumn )
                                )
                in
                List.concatMap
                    (\( n, row ) ->
                        List.concatMap
                            (\( rangeFrom, rangeTo ) ->
                                let
                                    from =
                                        max rangeFrom row.index

                                    to =
                                        min rangeTo (rowEnd row)
                                in
                                if from < to then
                                    band Color.sameNameColor n row from to 0

                                else
                                    []
                            )
                            ranges
                    )
                    visible

        -- The search's matches on each row.
        marks =
            List.concatMap
                (\( n, row ) ->
                    List.concatMap
                        (\m ->
                            let
                                lineStartIndex =
                                    row.index - row.column

                                from =
                                    max (lineStartIndex + m) row.index

                                to =
                                    min (lineStartIndex + m + matchSize) (rowEnd row)
                            in
                            if from < to then
                                band Color.findMatchColor n row from to 0

                            else
                                []
                        )
                        row.lineData.matches
                )
                visible

        cursorRowNumber =
            cursorRow style model

        caret =
            if hasFocus && cursorRowNumber >= first && cursorRowNumber <= first + style.lines then
                let
                    row =
                        rowAt style document cursorRowNumber
                in
                Sprite.rectangle
                    Color.textColor
                    textArea
                    (Coord.xy (textLeft + rowX style row model.cursorPosition - caretWidth style) (top cursorRowNumber))
                    (Coord.xy (caretWidth style) height)

            else
                []

        marker =
            { text = Sprite.wrapMarker
            , color = Color.wrapMarkerColor
            , font = Sprite.Mono
            , decorations = []
            , link = Nothing
            }

        -- Each line in view coloured once, for all of its rows.
        exposure : CodeEditor.Header.Exposing
        exposure =
            CodeEditor.Header.exposing_ (lineOf document)

        -- What the module defines but doesn't use, and other modules can't (not exposed), by
        -- line.
        unusedRanges : Dict Int (List ( Int, Int ))
        unusedRanges =
            CodeEditor.Declarations.unused (CodeEditor.Document.builtDeclarations document)
                |> List.filter (\name -> not (exposedName exposure name))
                |> List.foldl
                    (\name soFar ->
                        Dict.update
                            name.line
                            (\ranges -> Just (( name.from, name.to ) :: Maybe.withDefault [] ranges))
                            soFar
                    )
                    Dict.empty

        coloredRows : List ( Int, CodeEditor.Document.Row, List Sprite.Segment )
        coloredRows =
            List.foldl
                (\( n, row ) ( acc, last ) ->
                    let
                        segments =
                            case last of
                                Just ( line, lineSegments ) ->
                                    if line == row.line then
                                        lineSegments

                                    else
                                        colored exposure row.lineData |> dimUnused (Dict.get row.line unusedRanges)

                                Nothing ->
                                    colored exposure row.lineData |> dimUnused (Dict.get row.line unusedRanges)

                        shown =
                            if row.first && row.last then
                                segments

                            else if row.first then
                                sliceSegments row.column (row.column + String.length row.text) segments

                            else
                                marker :: sliceSegments row.column (row.column + String.length row.text) segments
                    in
                    ( ( n, row, shown ) :: acc, Just ( row.line, segments ) )
                )
                ( [], Nothing )
                visible
                |> Tuple.first
                |> List.reverse

        -- Each line's number, right-aligned in the margin, on the first row of the line.
        numbers =
            let
                marginArea : Bounds Units.UiPixels
                marginArea =
                    Bounds.fromTopLeftAndSize
                        (Coord.xy (x + pad) (y + pad))
                        (Coord.xy margin (height * style.lines))
                        |> Bounds.intersection viewport
                        |> Maybe.withDefault (Bounds.fromTopLeftAndSize offset Coord.origin)
            in
            visible
                |> List.filter (\( _, row ) -> row.first)
                |> List.concatMap
                    (\( n, row ) ->
                        let
                            label =
                                String.fromInt (row.line + 1)
                        in
                        Sprite.text
                            scale
                            Color.lineNumberColor
                            style.fontSize
                            Sprite.Mono
                            marginArea
                            label
                            (Coord.xy
                                (x + margin - Coord.xRaw (Sprite.textSize style.fontSize Sprite.Mono label))
                                (top n)
                            )
                    )

        geometry =
            scrollbarGeometry style model

        scrollBar =
            Scrollbar.view
                viewport
                (Coord.plus (scrollbarPosition style) offset)
                geometry
                (scrolledPixels style model)
                model
                ++ (if model.changes.revision == model.revision then
                        Scrollbar.marks
                            Color.scrollbarChangedMarkColor
                            viewport
                            (Coord.plus (scrollbarPosition style) offset)
                            geometry
                            (model.changes.ranges
                                |> List.concatMap
                                    (\( fromLine, toLine ) ->
                                        [ lineRow fromLine * height, lineRow toLine * height ]
                                    )
                            )

                    else
                        []
                   )
                ++ (if matchSize > 0 then
                        Scrollbar.marks
                            Color.scrollbarMarkColor
                            viewport
                            (Coord.plus (scrollbarPosition style) offset)
                            geometry
                            (List.filterMap
                                (\row ->
                                    if row >= hiddenRows c document then
                                        Just ((row - hiddenRows c document) * height)

                                    else
                                        Nothing
                                )
                                (CodeEditor.Document.matchRows c document)
                            )

                    else
                        []
                   )
                ++ (if underlines.revision == model.revision then
                        Scrollbar.marks
                            Color.scrollbarErrorMarkColor
                            viewport
                            (Coord.plus (scrollbarPosition style) offset)
                            geometry
                            (underlines.regions
                                |> List.map (\region -> problemRow region * height)
                                |> List.sort
                            )

                    else
                        []
                   )

        -- The row (from 0) a line starts on.
        lineRow n =
            max 0 (CodeEditor.Document.firstRowOf c n document - hiddenRows c document)

        -- The row (from 0) a problem starts on.
        problemRow region =
            max 0
                (CodeEditor.Document.firstRowOf c (region.startLine - 1) document
                    + CodeEditor.Document.rowInLine
                        c
                        (CodeEditor.Document.line (region.startLine - 1) document).length
                        (region.startColumn - 1)
                    - hiddenRows c document
                )
    in
    Sprite.toDevice scale (box ++ cursorLine ++ sameNames ++ marks ++ selection ++ problemMarks)
        ++ List.concatMap
            (\( n, _, segments ) ->
                Sprite.customText scale style.fontSize textArea segments (Coord.xy textLeft (top n))
            )
            coloredRows
        ++ numbers
        ++ Sprite.toDevice scale (caret ++ scrollBar)


{-| A line in pieces of one colour.
-}
colored : CodeEditor.Header.Exposing -> CodeEditor.Document.Line -> List Sprite.Segment
colored exposure line =
    let
        segments : List Sprite.Segment
        segments =
            ElmSyntax.highlightLine line.start line.text
                |> Tuple.first
                |> List.map
                    (\( kind, string ) ->
                        { text = string, color = kindColor kind, font = Sprite.Mono, decorations = [], link = Nothing }
                    )
    in
    case declaredName line of
        Just ( start, name, isType ) ->
            case exposedColor exposure isType name of
                Just color ->
                    sliceSegments 0 start segments
                        ++ { text = name, color = color, font = Sprite.Mono, decorations = [], link = Nothing }
                        :: sliceSegments (start + String.length name) line.length segments

                Nothing ->
                    segments

        Nothing ->
            segments


{-| Whether another module could use a name, from what the module exposes.
-}
exposedName : CodeEditor.Header.Exposing -> CodeEditor.Declarations.Unused -> Bool
exposedName exposure unused =
    case unused.owner of
        Code.Locals.OwnLocal ->
            False

        Code.Locals.TopLevel ->
            exposes exposure (\( name, _ ) -> name == unused.name)

        Code.Locals.ConstructorOf typeName ->
            exposes exposure (\entry -> entry == ( typeName, True ))

        Code.Locals.FieldOf aliasName ->
            exposes exposure (\( name, _ ) -> name == aliasName)


exposes : CodeEditor.Header.Exposing -> (( String, Bool ) -> Bool) -> Bool
exposes exposure isIt =
    case exposure of
        CodeEditor.Header.ExposingAll ->
            True

        CodeEditor.Header.ExposingNames names ->
            List.any isIt names


{-| A line's segments with the names in these ranges (columns from 0, the end just past
the name) in the colour of what isn't used.
-}
dimUnused : Maybe (List ( Int, Int )) -> List Sprite.Segment -> List Sprite.Segment
dimUnused maybeRanges segments =
    case maybeRanges of
        Just ranges ->
            List.foldl
                (\( from, to ) soFar ->
                    sliceSegments 0 from soFar
                        ++ List.map
                            (\segment -> { segment | color = Color.unusedNameColor })
                            (sliceSegments from to soFar)
                        ++ sliceSegments to (from + 100000) soFar
                )
                segments
                ranges

        Nothing ->
            segments


{-| The top level name a line declares (where it starts, the name, and whether it is a
type's): `name :` or `name args =` at the start of the line, `type Name`,
`type alias Name` or `port name`.
-}
declaredName : CodeEditor.Document.Line -> Maybe ( Int, String, Bool )
declaredName line =
    let
        nameAt : Int -> String
        nameAt start =
            String.dropLeft start line.text
                |> String.toList
                |> takeWhileList (\char -> Char.isAlphaNum char || char == '_')
                |> String.fromList

        found : Int -> Bool -> Maybe ( Int, String, Bool )
        found start isType =
            case nameAt start of
                "" ->
                    Nothing

                name ->
                    Just ( start, name, isType )
    in
    if line.start /= ElmSyntax.Normal then
        Nothing

    else if String.startsWith "type alias " line.text then
        found 11 True

    else if String.startsWith "type " line.text then
        found 5 True

    else if String.startsWith "port " line.text then
        found 5 False

    else
        case String.uncons line.text of
            Just ( first, _ ) ->
                if
                    Char.isLower first
                        && not (List.member (nameAt 0) [ "module", "import", "infix", "effect", "port", "type" ])
                then
                    found 0 False

                else
                    Nothing

            Nothing ->
                Nothing


takeWhileList : (a -> Bool) -> List a -> List a
takeWhileList keep list =
    case list of
        x :: rest ->
            if keep x then
                x :: takeWhileList keep rest

            else
                []

        [] ->
            []


{-| The colour of a declaration's name that the module exposes: exposed, or a type exposed
with its variants.
-}
exposedColor : CodeEditor.Header.Exposing -> Bool -> String -> Maybe Color
exposedColor exposure isType name =
    case exposure of
        CodeEditor.Header.ExposingAll ->
            if isType then
                Just Color.codeExposedVariantsColor

            else
                Just Color.codeExposedColor

        CodeEditor.Header.ExposingNames names ->
            if List.member ( name, True ) names then
                Just Color.codeExposedVariantsColor

            else if List.member ( name, False ) names then
                Just Color.codeExposedColor

            else
                Nothing


{-| The parts of `segments` (one line, one after another) from character `from` to `to`.
-}
sliceSegments : Int -> Int -> List Sprite.Segment -> List Sprite.Segment
sliceSegments from to segments =
    sliceSegmentsHelper from to 0 segments []


sliceSegmentsHelper : Int -> Int -> Int -> List Sprite.Segment -> List Sprite.Segment -> List Sprite.Segment
sliceSegmentsHelper from to at segments done =
    case segments of
        segment :: rest ->
            if at >= to then
                List.reverse done

            else
                let
                    length =
                        String.length segment.text

                    a =
                        max from at

                    b =
                        min to (at + length)
                in
                sliceSegmentsHelper
                    from
                    to
                    (at + length)
                    rest
                    (if a < b then
                        { segment | text = String.slice (a - at) (b - at) segment.text } :: done

                     else
                        done
                    )

        [] ->
            List.reverse done


kindColor : ElmSyntax.Kind -> Color
kindColor kind =
    case kind of
        ElmSyntax.Plain ->
            Color.textColor

        ElmSyntax.Keyword ->
            Color.codeKeywordColor

        ElmSyntax.TypeName ->
            Color.codeTypeColor

        ElmSyntax.StringLiteral ->
            Color.codeStringColor

        ElmSyntax.NumberLiteral ->
            Color.codeNumberColor

        ElmSyntax.Comment ->
            Color.codeCommentColor

        ElmSyntax.Operator ->
            Color.codeOperatorColor
