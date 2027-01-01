module CodeEditorTest exposing (suite)

import CodeEditor
import CodeEditor.Document
import ElmSyntax
import Expect
import Fuzz
import Git.Diff
import Keyboard
import Sprite
import Test exposing (Test)
import TextInput
import Time
import Units


suite : Test
suite =
    Test.describe "CodeEditor and CodeEditor.Document"
        [ find
        , documentMatchesString
        , editing
        ]


{-| A search that ignores case and finds text also inside longer words.
-}
anyText : CodeEditor.Document.SearchOptions
anyText =
    { matchCase = False, wholeWord = False }


found : CodeEditor.Document.SearchOptions -> String -> String -> List Int
found options needle source =
    (CodeEditor.withText source |> CodeEditor.search options needle).document
        |> CodeEditor.Document.allMatches
        |> List.map .index


find : Test
find =
    Test.describe "finding"
        [ Test.test "matches ignore case and don't overlap"
            (\_ ->
                CodeEditor.withText "Aaaa xAA"
                    |> CodeEditor.search anyText "aa"
                    |> (\editor -> CodeEditor.Document.allMatches editor.document)
                    |> List.map .index
                    |> Expect.equal [ 0, 2, 6 ]
            )
        , Test.test "matching case"
            (\_ ->
                found { matchCase = True, wholeWord = False } "Ab" "ab Ab aB Abc"
                    |> Expect.equal [ 3, 9 ]
            )
        , Test.test "whole words only"
            (\_ ->
                found { matchCase = False, wholeWord = True } "one" "one bone one_two Oneé (one) one"
                    |> Expect.equal [ 0, 23, 28 ]
            )
        , Test.test "whole words next to punctuation in what is searched for"
            (\_ ->
                found { matchCase = False, wholeWord = True } "(a" "f(a) f(ab)"
                    |> Expect.equal [ 1 ]
            )
        , Test.test "changing how the search compares finds again"
            (\_ ->
                (CodeEditor.withText "Aa aa"
                    |> CodeEditor.search anyText "aa"
                    |> CodeEditor.search { matchCase = True, wholeWord = False } "aa"
                )
                    |> CodeEditor.matchCount
                    |> Expect.equal 1
            )
        , Test.test "an empty needle matches nothing"
            (\_ ->
                CodeEditor.withText "abc" |> CodeEditor.search anyText "" |> CodeEditor.matchCount |> Expect.equal 0
            )
        , Test.test "next wraps around"
            (\_ ->
                let
                    editor =
                        CodeEditor.withText "xa\nxxxxa" |> CodeEditor.search anyText "a"
                in
                ( CodeEditor.nextMatch 5 editor, CodeEditor.nextMatch 9 editor )
                    |> Expect.equal ( Just ( 7, 8 ), Just ( 1, 2 ) )
            )
        , Test.test "previous wraps around"
            (\_ ->
                let
                    editor =
                        CodeEditor.withText "xa\nxxxxa" |> CodeEditor.search anyText "a"
                in
                ( CodeEditor.previousMatch 5 editor, CodeEditor.previousMatch 1 editor )
                    |> Expect.equal ( Just ( 1, 2 ), Just ( 7, 8 ) )
            )
        , Test.test "which match the selection is"
            (\_ ->
                let
                    editor =
                        CodeEditor.withText "one\ntwo one\none" |> CodeEditor.search anyText "one"
                in
                ( CodeEditor.matchNumber (CodeEditor.select style 8 11 editor)
                , CodeEditor.matchNumber (CodeEditor.select style 8 10 editor)
                , CodeEditor.matchCount editor
                )
                    |> Expect.equal ( Just 2, Nothing, 3 )
            )
        , Test.test "replaceRanges replaces every range in one undo step"
            (\_ ->
                let
                    replaced : CodeEditor.Model
                    replaced =
                        CodeEditor.withText "one two one"
                            |> CodeEditor.replaceRanges style "1" [ ( 0, 3 ), ( 8, 11 ) ]
                in
                ( CodeEditor.text replaced
                , replaced.cursorPosition
                , List.length replaced.undoHistory
                )
                    |> Expect.equal ( "1 two 1", 7, 1 )
            )
        , Test.test "replacing every match and undoing it"
            (\_ ->
                let
                    replaced : CodeEditor.Model
                    replaced =
                        CodeEditor.withText "One two\none"
                            |> CodeEditor.search anyText "one"
                            |> CodeEditor.replaceMatches style "three"
                in
                ( CodeEditor.text replaced
                , CodeEditor.matchCount replaced
                , CodeEditor.text (Tuple.first (CodeEditor.keyMsg style True False (Keyboard.Character "z") replaced))
                )
                    |> Expect.equal ( "three two\nthree", 0, "One two\none" )
            )
        , Test.test "select puts the cursor at the end of the range"
            (\_ ->
                let
                    selected =
                        CodeEditor.withText "one two" |> CodeEditor.select style 4 7
                in
                ( selected.cursorPosition, selected.cursorSize )
                    |> Expect.equal ( 7, -3 )
            )
        ]


{-| Text made of bits that make lines, comments and strings, many lines long sometimes, so
that changes go over chunks.
-}
text : Int -> Fuzz.Fuzzer String
text most =
    Fuzz.listOfLengthBetween
        0
        most
        (Fuzz.oneOfValues [ "a", "b", "A", " ", "\n", "{-", "-}", "\"\"\"", "x\n\n", "\"", "--", "ab ab\n" ])
        |> Fuzz.map String.concat


type alias Edit =
    { from : Float, to : Float, inserted : String }


edits : Fuzz.Fuzzer (List Edit)
edits =
    Fuzz.listOfLengthBetween 1 6 (Fuzz.map3 Edit (Fuzz.floatRange 0 1) (Fuzz.floatRange 0 1) (text 30))


applyEdits : List Edit -> ( String, CodeEditor.Document.Document ) -> ( String, CodeEditor.Document.Document )
applyEdits list start =
    List.foldl
        (\edit ( string, document ) ->
            let
                a =
                    round (edit.from * toFloat (String.length string))

                b =
                    round (edit.to * toFloat (String.length string))
            in
            ( String.left (min a b) string ++ edit.inserted ++ String.dropLeft (max a b) string
            , CodeEditor.Document.replace a b edit.inserted document
            )
        )
        start
        list


{-| How many rows a line takes, as TextInputMultiline wraps the pixel font.
-}
rowsOf : Int -> String -> Int
rowsOf columns line =
    let
        go start fits count =
            if String.length line - start <= fits then
                count

            else
                go (start + fits) (columns - 1) (count + 1)
    in
    go 0 columns 1


documentMatchesString : Test
documentMatchesString =
    Test.fuzz3 (text 400)
        edits
        (Fuzz.oneOfValues [ "", "a", "ab", "b a" ])
        "after any changes, the document says what the string does"
        (\initial changes needle ->
            let
                ( string, document ) =
                    applyEdits
                        changes
                        ( initial, CodeEditor.Document.search anyText needle (CodeEditor.Document.fromString initial) )

                lines =
                    String.split "\n" string

                columns =
                    7

                lineStarts =
                    List.foldl (\l ( at, acc ) -> ( at + String.length l + 1, at :: acc )) ( 0, [] ) lines
                        |> Tuple.second
                        |> List.reverse

                expectedMatches =
                    List.map2
                        (\start l ->
                            if needle == "" then
                                []

                            else
                                String.indexes (String.toLower needle) (String.toLower l)
                                    |> List.foldl
                                        (\m ( next, acc ) ->
                                            if m >= next then
                                                ( m + String.length needle, (start + m) :: acc )

                                            else
                                                ( next, acc )
                                        )
                                        ( 0, [] )
                                    |> Tuple.second
                                    |> List.reverse
                        )
                        lineStarts
                        lines
                        |> List.concat

                everyIndex =
                    List.range 0 (String.length string)
            in
            Expect.all
                [ \_ -> CodeEditor.Document.toString document |> Expect.equal string
                , \_ -> CodeEditor.Document.length document |> Expect.equal (String.length string)
                , \_ -> CodeEditor.Document.lineCount document |> Expect.equal (List.length lines)
                , \_ ->
                    List.map (\n -> CodeEditor.Document.lineStart n document) (List.range 0 (List.length lines - 1))
                        |> Expect.equal lineStarts
                , \_ ->
                    List.map (\i -> CodeEditor.Document.position i document) everyIndex
                        |> Expect.equal
                            (List.map
                                (\i ->
                                    let
                                        before =
                                            String.split "\n" (String.left i string)
                                    in
                                    ( List.length before - 1
                                    , List.reverse before |> List.head |> Maybe.withDefault "" |> String.length
                                    )
                                )
                                everyIndex
                            )
                , \_ ->
                    CodeEditor.Document.lines 0 100000 document
                        |> List.map (\( _, l ) -> l.start)
                        |> Expect.equal (ElmSyntax.startStates lines)
                , \_ -> CodeEditor.Document.allMatches document |> List.map .index |> Expect.equal expectedMatches
                , \_ -> CodeEditor.Document.matchCount document |> Expect.equal (List.length expectedMatches)
                , \_ ->
                    CodeEditor.Document.rowCount columns document
                        |> Expect.equal (List.sum (List.map (rowsOf columns) lines))
                , \_ ->
                    CodeEditor.Document.rowCount columns (CodeEditor.Document.withColumns columns document)
                        |> Expect.equal (List.sum (List.map (rowsOf columns) lines))
                , \_ ->
                    CodeEditor.Document.rows columns 0 100000 document
                        |> List.map (\row -> ( row.index, row.text ))
                        |> Expect.equal
                            (List.map2
                                (\start l ->
                                    List.range 0 (rowsOf columns l - 1)
                                        |> List.map
                                            (\k ->
                                                let
                                                    from =
                                                        if k == 0 then
                                                            0

                                                        else
                                                            columns + (k - 1) * (columns - 1)

                                                    to =
                                                        if k == 0 then
                                                            columns

                                                        else
                                                            from + columns - 1
                                                in
                                                ( start + min from (String.length l), String.slice from to l )
                                            )
                                )
                                lineStarts
                                lines
                                |> List.concat
                            )
                , \_ ->
                    CodeEditor.Document.slice 3 40 document
                        |> Expect.equal (String.slice (min 3 (String.length string)) 40 string)
                ]
                ()
        )


editing : Test
editing =
    Test.describe "editing"
        [ Test.fuzz2 (text 200)
            (Fuzz.listOfLengthBetween 1 20 key)
            "undoing every key gives back the text"
            (\initial keys ->
                let
                    typed =
                        List.foldl
                            (\( ctrl, shift, k ) editor -> Tuple.first (CodeEditor.keyMsg style ctrl shift k editor))
                            (CodeEditor.withText initial |> CodeEditor.select style 3 3)
                            keys

                    undone =
                        List.foldl
                            (\_ editor ->
                                Tuple.first (CodeEditor.keyMsg style True False (Keyboard.Character "z") editor)
                            )
                            typed
                            keys
                in
                ( CodeEditor.text undone, CodeEditor.isSaved undone )
                    |> Expect.equal ( initial, True )
            )
        , Test.test "edits close together in time undo as one step"
            (\_ ->
                let
                    typeAt : Int -> String -> CodeEditor.Model -> CodeEditor.Model
                    typeAt millis character editor =
                        CodeEditor.keyMsg style False False (Keyboard.Character character) editor
                            |> Tuple.first
                            |> CodeEditor.chunkEdit (Time.millisToPosix millis) editor

                    typed : CodeEditor.Model
                    typed =
                        CodeEditor.withText ""
                            |> typeAt 10000 "a"
                            |> typeAt 10300 "b"
                            |> typeAt 10600 "c"
                            |> typeAt 12000 "d"

                    undoOnce : CodeEditor.Model -> CodeEditor.Model
                    undoOnce editor =
                        CodeEditor.keyMsg style True False (Keyboard.Character "z") editor |> Tuple.first
                in
                ( CodeEditor.text typed
                , CodeEditor.text (undoOnce typed)
                , CodeEditor.text (undoOnce (undoOnce typed))
                )
                    |> Expect.equal ( "abcd", "abc", "" )
            )
        , Test.test "typing at the end of a long text after Ctrl+End"
            (\_ ->
                let
                    initial =
                        String.concat (List.map (\i -> "line " ++ String.fromInt i ++ "\n") (List.range 1 500))
                in
                CodeEditor.withText initial
                    |> pressCtrl Keyboard.End
                    |> press (Keyboard.Character "-")
                    |> press Keyboard.Spacebar
                    |> press (Keyboard.Character "x")
                    |> press Keyboard.Enter
                    |> CodeEditor.text
                    |> Expect.equal (initial ++ "- x\n")
            )
        , Test.test "Enter, Backspace and typing"
            (\_ ->
                CodeEditor.withText "ab"
                    |> CodeEditor.select style 1 1
                    |> press Keyboard.Enter
                    |> press (Keyboard.Character "x")
                    |> press Keyboard.ArrowLeft
                    |> press Keyboard.Backspace
                    |> CodeEditor.text
                    |> Expect.equal "axb"
            )
        , Test.test "Enter keeps the line's indentation"
            (\_ ->
                CodeEditor.withText "    ab"
                    |> CodeEditor.select style 6 6
                    |> press Keyboard.Enter
                    |> press (Keyboard.Character "x")
                    |> CodeEditor.text
                    |> Expect.equal "    ab\n    x"
            )
        , Test.test "Shift+Tab takes the indentation off every selected line"
            (\_ ->
                CodeEditor.withText "      a\n  b\nc"
                    |> pressCtrl (Keyboard.Character "a")
                    |> (\editor -> Tuple.first (CodeEditor.keyMsg style False True Keyboard.Tab editor))
                    |> CodeEditor.text
                    |> Expect.equal "  a\nb\nc"
            )
        , Test.test "Tab indents every selected line and keeps the selection"
            (\_ ->
                CodeEditor.withText "a\n\nb\nc"
                    |> CodeEditor.select style 1 5
                    |> press Keyboard.Tab
                    |> (\editor -> ( CodeEditor.text editor, editor.cursorPosition, editor.cursorSize ))
                    |> Expect.equal ( "    a\n    \n    b\nc", 17, -12 )
            )
        , Test.test "Tab leaves the last line alone if the selection ends at its start"
            (\_ ->
                CodeEditor.withText "a\nb\nc"
                    |> CodeEditor.select style 0 4
                    |> press Keyboard.Tab
                    |> CodeEditor.text
                    |> Expect.equal "    a\n    b\nc"
            )
        , Test.test "Shift+Tab with no indentation to remove indents"
            (\_ ->
                CodeEditor.withText "a"
                    |> CodeEditor.select style 0 0
                    |> (\editor -> Tuple.first (CodeEditor.keyMsg style False True Keyboard.Tab editor))
                    |> CodeEditor.text
                    |> Expect.equal "    a"
            )
        , Test.test "changed lines: added, changed and removed"
            (\_ ->
                Git.Diff.changedLines [ "a", "b", "c", "d", "e" ] [ "a", "B", "c", "x", "y", "e" ]
                    |> Expect.equal [ 1, 3, 4 ]
            )
        , Test.test "changed lines: a removed line marks the one after it"
            (\_ ->
                Git.Diff.changedLines [ "a", "b", "c" ] [ "a", "c" ]
                    |> Expect.equal [ 1 ]
            )
        , Test.test "changed lines: two edits far apart in a long file stay small"
            (\_ ->
                let
                    before =
                        List.map (\i -> "line " ++ String.fromInt i) (List.range 1 3000)

                    after =
                        List.indexedMap
                            (\i l ->
                                if i == 10 || i == 2900 then
                                    l ++ "!"

                                else
                                    l
                            )
                            before
                in
                Git.Diff.changedLines before after |> Expect.equal [ 10, 2900 ]
            )
        , Test.test "Down keeps the column through a short line"
            (\_ ->
                CodeEditor.withText "abcdef\nab\nabcdef"
                    |> CodeEditor.select style 5 5
                    |> press Keyboard.ArrowDown
                    |> press Keyboard.ArrowDown
                    |> .cursorPosition
                    |> Expect.equal 15
            )
        , Test.test "Ctrl+Left stops at the start of a line, then goes over the line break"
            (\_ ->
                CodeEditor.withText "one two\n  three"
                    |> CodeEditor.select style 10 10
                    |> (\editor ->
                            List.map (\n -> (repeat n (pressCtrl Keyboard.ArrowLeft) editor).cursorPosition) [ 1, 2, 3 ]
                       )
                    |> Expect.equal [ 8, 7, 4 ]
            )
        , Test.test "Ctrl+Right stops at symbols and the end of a line"
            (\_ ->
                CodeEditor.withText "f(x.y)\nz"
                    |> CodeEditor.select style 0 0
                    |> (\editor ->
                            List.map
                                (\n -> (repeat n (pressCtrl Keyboard.ArrowRight) editor).cursorPosition)
                                [ 1, 2, 3, 4, 5, 6, 7, 8 ]
                       )
                    |> Expect.equal [ 1, 2, 3, 4, 5, 6, 7, 8 ]
            )
        , Test.test "Ctrl+Shift+J joins lines"
            (\_ ->
                CodeEditor.withText "a =\n    1\nb"
                    |> CodeEditor.select style 1 1
                    |> (\editor -> Tuple.first (CodeEditor.keyMsg style True True (Keyboard.Character "J") editor))
                    |> (\editor -> ( CodeEditor.text editor, editor.cursorPosition ))
                    |> Expect.equal ( "a = 1\nb", 3 )
            )
        , Test.test "Enter goes a step further in after a line that something goes under"
            (\_ ->
                let
                    enterAfter : String -> String
                    enterAfter line =
                        CodeEditor.withText line
                            |> CodeEditor.select style (String.length line) (String.length line)
                            |> press Keyboard.Enter
                            |> CodeEditor.text
                            |> String.dropLeft (String.length line + 1)
                in
                List.map
                    enterAfter
                    [ "foo ="
                    , "    case x of"
                    , "        Just _ ->"
                    , "    if a == b then"
                    , "    -- as in ="
                    , "    a == b"
                    , ""
                    ]
                    |> Expect.equal [ "    ", "        ", "            ", "        ", "    ", "    ", "" ]
            )
        , Test.test "Backspace takes a step off the indentation, and one character elsewhere"
            (\_ ->
                let
                    backspaceAt : Int -> String -> String
                    backspaceAt at line =
                        CodeEditor.withText line
                            |> CodeEditor.select style at at
                            |> press Keyboard.Backspace
                            |> CodeEditor.text
                in
                [ backspaceAt 8 "        x", backspaceAt 6 "      x", backspaceAt 9 "        x", backspaceAt 3 "a\n x" ]
                    |> Expect.equal [ "    x", "    x", "        ", "a\nx" ]
            )
        , Test.test "Home goes to the line's code, then to its start"
            (\_ ->
                let
                    editor : CodeEditor.Model
                    editor =
                        CodeEditor.withText "a\n    bc" |> CodeEditor.select style 7 7
                in
                List.map (\n -> (repeat n (press Keyboard.Home) editor).cursorPosition) [ 1, 2, 3 ]
                    |> Expect.equal [ 6, 2, 6 ]
            )
        , Test.test "Ctrl+X without a selection cuts the line"
            (\_ ->
                CodeEditor.withText "ab\ncd\nef"
                    |> CodeEditor.select style 4 4
                    |> CodeEditor.keyMsg style True False (Keyboard.Character "x")
                    |> (\( editor, outMsg ) -> ( CodeEditor.text editor, editor.cursorPosition, outMsg ))
                    |> Expect.equal ( "ab\nef", 3, TextInput.CopyText "cd\n" )
            )
        , Test.test "Ctrl+/ makes the selected lines comments, lined up, and back"
            (\_ ->
                let
                    commented : CodeEditor.Model
                    commented =
                        CodeEditor.withText "a =\n    f\n\n        x\nb"
                            |> CodeEditor.select style 6 17
                            |> pressCtrl (Keyboard.Character "/")
                in
                ( CodeEditor.text commented
                , CodeEditor.selectedText commented
                , CodeEditor.text (pressCtrl (Keyboard.Character "/") commented)
                )
                    |> Expect.equal
                        ( "a =\n    -- f\n\n    --     x\nb", "  -- f\n\n    --   ", "a =\n    f\n\n        x\nb" )
            )
        , Test.test "Ctrl+D writes the line, or the selection, again"
            (\_ ->
                let
                    line : CodeEditor.Model
                    line =
                        CodeEditor.withText "ab\ncd"
                            |> CodeEditor.select style 1 1
                            |> pressCtrl (Keyboard.Character "d")

                    selection : CodeEditor.Model
                    selection =
                        CodeEditor.withText "abc" |> CodeEditor.select style 0 2 |> pressCtrl (Keyboard.Character "d")
                in
                ( ( CodeEditor.text line, line.cursorPosition )
                , ( CodeEditor.text selection, selection.cursorPosition, CodeEditor.selectedText selection )
                )
                    |> Expect.equal ( ( "ab\nab\ncd", 4 ), ( "ababc", 4, "ab" ) )
            )
        , Test.test "moveLines moves the line up and down, but not out of the text"
            (\_ ->
                let
                    start : CodeEditor.Model
                    start =
                        CodeEditor.withText "a\nbb\nccc" |> CodeEditor.select style 3 3

                    move : Bool -> CodeEditor.Model -> CodeEditor.Model
                    move up editor =
                        CodeEditor.moveLines style { up = up } editor

                    seen : CodeEditor.Model -> ( String, Int )
                    seen editor =
                        ( CodeEditor.text editor, editor.cursorPosition )
                in
                List.map
                    seen
                    [ move True start, move True (move True start), move False start, move False (move False start) ]
                    |> Expect.equal
                        [ ( "bb\na\nccc", 1 ), ( "bb\na\nccc", 1 ), ( "a\nccc\nbb", 7 ), ( "a\nccc\nbb", 7 ) ]
            )
        , Test.test "moveLines moves every selected line, and not over the hidden imports"
            (\_ ->
                let
                    editor : CodeEditor.Model
                    editor =
                        CodeEditor.withText "module A exposing (a)\n\nimport B\n\n\na = 1\nb = 2\nc = 3"
                            |> CodeEditor.select style 34 44
                in
                ( CodeEditor.text (CodeEditor.moveLines style { up = False } editor)
                , CodeEditor.text (CodeEditor.moveLines style { up = True } editor) == CodeEditor.text editor
                )
                    |> Expect.equal ( "module A exposing (a)\n\nimport B\n\n\nc = 3\na = 1\nb = 2", True )
            )
        , Test.test "a change and its undo leave it saved"
            (\_ ->
                CodeEditor.withText "a"
                    |> press (Keyboard.Character "b")
                    |> (\editor ->
                            ( CodeEditor.isSaved editor
                            , CodeEditor.isSaved (pressCtrl (Keyboard.Character "z") editor)
                            )
                       )
                    |> Expect.equal ( False, True )
            )
        ]


key : Fuzz.Fuzzer ( Bool, Bool, Keyboard.Key )
key =
    Fuzz.oneOfValues
        [ ( False, False, Keyboard.Character "x" )
        , ( True, False, Keyboard.Character "/" )
        , ( True, False, Keyboard.Character "d" )
        , ( False, False, Keyboard.Enter )
        , ( False, False, Keyboard.Backspace )
        , ( False, False, Keyboard.Delete )
        , ( False, False, Keyboard.Tab )
        , ( False, True, Keyboard.ArrowLeft )
        , ( False, False, Keyboard.ArrowDown )
        , ( False, True, Keyboard.ArrowUp )
        , ( True, False, Keyboard.Backspace )
        , ( True, True, Keyboard.Character "J" )
        , ( True, False, Keyboard.Character "x" )
        , ( False, False, Keyboard.Character "{-" )
        ]


press : Keyboard.Key -> CodeEditor.Model -> CodeEditor.Model
press k editor =
    Tuple.first (CodeEditor.keyMsg style False False k editor)


pressCtrl : Keyboard.Key -> CodeEditor.Model -> CodeEditor.Model
pressCtrl k editor =
    Tuple.first (CodeEditor.keyMsg style True False k editor)


style : CodeEditor.Style
style =
    { fontSize = Sprite.Small, width = Units.ui 400, lines = 10 }


repeat : Int -> (a -> a) -> a -> a
repeat n f value =
    if n <= 0 then
        value

    else
        repeat (n - 1) f (f value)
