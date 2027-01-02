module CodeEditorSharedTest exposing (suite)

import CodeEditor
import Expect
import Fuzz
import Test exposing (Test)


{-| Undoing one text's part of a change to several texts.
-}
suite : Test
suite =
    Test.describe "Changes shared with other texts"
        [ Test.fuzz (Fuzz.pair words words)
            "only what differs changes, and undoes"
            (\( before, after ) ->
                let
                    changed : CodeEditor.Model
                    changed =
                        CodeEditor.withText before |> CodeEditor.replaceDifferences after
                in
                ( CodeEditor.text changed, CodeEditor.text (CodeEditor.undo changed) )
                    |> Expect.equal ( after, before )
            )
        , Test.fuzz (Fuzz.triple words words (Fuzz.listOfLengthBetween 0 6 edit))
            "undone after other edits, which can still be undone"
            (\( before, after, edits ) ->
                if before == after then
                    Expect.pass

                else
                    let
                        shared : CodeEditor.Model
                        shared =
                            CodeEditor.withText before |> CodeEditor.replaceShared 7 after

                        edited : CodeEditor.Model
                        edited =
                            List.foldl applyEdit shared edits

                        steps : Int
                        steps =
                            List.length edited.undoHistory - 1
                    in
                    case CodeEditor.withoutShared 7 edited of
                        CodeEditor.WithoutShared undone ->
                            Expect.all
                                [ \_ -> List.length undone.undoHistory |> Expect.equal steps
                                , \_ ->
                                    CodeEditor.text (times steps CodeEditor.undo undone)
                                        |> Expect.equal before
                                , \_ ->
                                    CodeEditor.text (times steps CodeEditor.redo (times steps CodeEditor.undo undone))
                                        |> Expect.equal (CodeEditor.text undone)
                                , \_ ->
                                    String.length (CodeEditor.text undone)
                                        |> Expect.equal
                                            (String.length (CodeEditor.text edited)
                                                + String.length before
                                                - String.length after
                                            )
                                , \_ -> (times steps CodeEditor.undo undone).revision |> Expect.equal 0
                                ]
                                ()

                        CodeEditor.ChangedSince changed ->
                            changed |> Expect.equal { before = before, after = after }
            )
        , Test.test "a rename undone after edits around it"
            (\() ->
                case
                    CodeEditor.withText "area a =\n    area b + 1\n"
                        |> CodeEditor.replaceShared 1 "surface a =\n    surface b + 1\n"
                        |> CodeEditor.replaceDifferences "surface aa =\n    2 + surface b + 1\n"
                        |> CodeEditor.withoutShared 1
                of
                    CodeEditor.WithoutShared undone ->
                        ( CodeEditor.text undone, CodeEditor.text (CodeEditor.undo undone) )
                            |> Expect.equal ( "area aa =\n    2 + area b + 1\n", "area a =\n    area b + 1\n" )

                    CodeEditor.ChangedSince _ ->
                        Expect.fail "The edits are elsewhere"
            )
        , Test.test "a change with two parts at the same place undone after an edit"
            (\() ->
                case
                    CodeEditor.withText "a\n\n\n\nb"
                        |> CodeEditor.replaceShared 1 "\n\na\n"
                        |> CodeEditor.replaceDifferences "x\n\na\n"
                        |> CodeEditor.withoutShared 1
                of
                    CodeEditor.WithoutShared undone ->
                        ( CodeEditor.text undone, CodeEditor.text (CodeEditor.undo undone) )
                            |> Expect.equal ( "xa\n\n\n\nb", "a\n\n\n\nb" )

                    CodeEditor.ChangedSince _ ->
                        Expect.fail "The edit is elsewhere"
            )
        , Test.test "a history goes on where it was"
            (\() ->
                CodeEditor.withText "a"
                    |> CodeEditor.replaceDifferences "ab"
                    |> CodeEditor.replaceDifferences "abc"
                    |> CodeEditor.undo
                    |> CodeEditor.history
                    |> CodeEditor.withHistory
                    |> (\editor ->
                            ( CodeEditor.isSaved editor
                            , CodeEditor.text (CodeEditor.redo editor)
                            , CodeEditor.text (CodeEditor.undo editor)
                            )
                       )
                    |> Expect.equal ( True, "abc", "a" )
            )
        ]


words : Fuzz.Fuzzer String
words =
    Fuzz.listOfLengthBetween 0 12 (Fuzz.oneOfValues [ "a", "b", " ", "\n", "foo", "\n\n" ]) |> Fuzz.map String.concat


{-| A place in the text, how much of it goes, and what comes there.
-}
edit : Fuzz.Fuzzer ( Int, Int, String )
edit =
    Fuzz.triple (Fuzz.intRange 0 20) (Fuzz.intRange 0 2) (Fuzz.oneOfValues [ "x", "\n", "", "yy" ])


applyEdit : ( Int, Int, String ) -> CodeEditor.Model -> CodeEditor.Model
applyEdit ( at, removed, inserted ) editor =
    let
        text : String
        text =
            CodeEditor.text editor
    in
    CodeEditor.replaceDifferences (String.left at text ++ inserted ++ String.dropLeft (at + removed) text) editor


times : Int -> (a -> a) -> a -> a
times count change value =
    if count <= 0 then
        value

    else
        times (count - 1) change (change value)
