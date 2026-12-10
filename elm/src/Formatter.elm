module Formatter exposing (flat, format)

{-| Formats Elm code as elm-format 0.8.8 does, with eco's parser and its port of
elm-format's printer (src/Compiler, src/Common: see tools/format/README.md), and then
breaks lines longer than `maxLineLength` where it can.
-}

import Common.Format
import Compiler.Core.Annotation as A
import Compiler.Elm.Package as Package
import Compiler.IR.Source as Src
import Compiler.Lexer.Primitives as P
import Compiler.Parse.Declaration as Decl
import Compiler.Parse.Error as E
import Compiler.Parse.Module as Module
import Dict exposing (Dict)
import Set exposing (Set)


{-| The module's text formatted, or `Nothing` if it doesn't parse.

Both texts are copied into one flat String first (`flat`): eco keeps a long String
built from many pieces (String.join of the formatted lines, or the text box's edits) as
a tree of pieces as deep as there were pieces, and each String.slice in the parser then
walks down it. Formatting Main.elm's own formatted text took minutes that way, natively,
and the hang watchdog stopped Elm OS (eco issue "String.concat builds a rope as deep as
the list is long", /mnt/project-files/elm-os/eco-concat-deep-rope-sscce.tar.gz).

Lines longer than `maxLineLength` are then broken (`breakLongLines`). The result is still
elm-format's own output for itself (elm-format keeps a line break it finds between the
parts of a call, list, record, operator chain and so on), so `make format-check` and
elm-format leave it as it is.

-}
format : String -> Maybe String
format text =
    Common.Format.format projectType (flat text)
        |> Result.toMaybe
        |> Maybe.map
            (\formatted ->
                let
                    plain : String
                    plain =
                        flat formatted

                    broken : String
                    broken =
                        breakLongLines maxRounds plain
                in
                if broken == plain || Result.map flat (Common.Format.format projectType broken) == Ok broken then
                    broken

                else
                    -- formatting it again would change it, so `make format-check` would fail
                    -- on it; never seen since end-of-line comments are left alone
                    plain
            )


projectType : Module.ProjectType
projectType =
    -- As elm/core's modules are parsed: no default imports are added.
    Module.Package Package.core


{-| The longest line `format` leaves as it is, in characters, when it can break it.
-}
maxLineLength : Int
maxLineLength =
    120


{-| How many times `breakLongLines` formats the text again at most. Each time breaks the
outermost part of each long line, and the parts inside it the next time, so this is how
deeply nested a long line can be before it's left long.
-}
maxRounds : Int
maxRounds =
    20


{-| Breaks each line of `text` (formatted already) that is longer than `maxLineLength`, by
writing a line break into it before the second part of the outermost thing on it that
elm-format would lay out over several lines if it were written that way: before a call's
first argument, a list's, tuple's or record's second item, a record update's first
field, an operator chain's first operator, a lambda's body, or a function type's second
type. The new line starts at the column the part was at, which keeps the code meaning the
same (Elm's layout rules only compare columns), and then the text is formatted again.
Lines with nothing to break, such as one long string, stay long, and so do lines with a `--`
comment: breaking the line before it moves the comment, and formatting that again moves it
once more.
-}
breakLongLines : Int -> String -> String
breakLongLines roundsLeft text =
    let
        lines : List String
        lines =
            String.lines text

        longRows : Set Int
        longRows =
            List.indexedMap
                (\index line ->
                    if String.length line > maxLineLength && not (lineCommentIn InCode (String.toList line)) then
                        Just (index + 1)

                    else
                        Nothing
                )
                lines
                |> List.filterMap identity
                |> Set.fromList
    in
    if roundsLeft <= 0 || Set.isEmpty longRows then
        text

    else
        -- positions on the text's own rows (Common.Format's parse counts only the rows
        -- between tokens, not those inside a block comment or a """ string)
        case P.fromByteStringWithRows (Module.chompModule projectType) E.ModuleBadEnd text of
            Ok modu ->
                let
                    breaks : Dict Int Int
                    breaks =
                        List.foldl (\( _, decl ) found -> declBreaks longRows decl found) Dict.empty modu.decls
                in
                if Dict.isEmpty breaks then
                    text

                else
                    case Common.Format.format projectType (flat (insertLineBreaks breaks lines)) of
                        Ok formatted ->
                            let
                                again : String
                                again =
                                    flat formatted
                            in
                            if again == text then
                                text

                            else
                                breakLongLines (roundsLeft - 1) again

                        Err _ ->
                            -- can't happen (see breakLongLines), but the text so far is fine
                            text

            Err _ ->
                text


{-| Where `lineCommentIn` is in a line: in code, or in a string or char literal.
-}
type Scan
    = InCode
    | InString
    | InChar


{-| Whether `chars`, read from `scan`, hold a `--` comment (or a block comment with `--` in
it, which is left alone too).
-}
lineCommentIn : Scan -> List Char -> Bool
lineCommentIn scan chars =
    case chars of
        [] ->
            False

        char :: rest ->
            case scan of
                InCode ->
                    case char of
                        '-' ->
                            List.head rest == Just '-' || lineCommentIn InCode rest

                        '"' ->
                            lineCommentIn InString rest

                        '\'' ->
                            lineCommentIn InChar rest

                        _ ->
                            lineCommentIn InCode rest

                InString ->
                    case char of
                        '\\' ->
                            lineCommentIn InString (List.drop 1 rest)

                        '"' ->
                            lineCommentIn InCode rest

                        _ ->
                            lineCommentIn InString rest

                InChar ->
                    case char of
                        '\\' ->
                            lineCommentIn InChar (List.drop 1 rest)

                        '\'' ->
                            lineCommentIn InCode rest

                        _ ->
                            lineCommentIn InChar rest


{-| `lines` joined, each with a line break written before the column `breaks` has for its
row (counted from 1), if any.
-}
insertLineBreaks : Dict Int Int -> List String -> String
insertLineBreaks breaks lines =
    List.indexedMap
        (\index line ->
            case Dict.get (index + 1) breaks of
                Just column ->
                    String.trimRight (String.left (column - 1) line)
                        ++ "\n"
                        ++ String.repeat (column - 1) " "
                        ++ String.dropLeft (column - 1) line

                Nothing ->
                    line
        )
        lines
        |> String.join "\n"


{-| Adds a line break before `position` if the part before it ends on the same row
(`previousEndRow`), that row is one of `longRows`, and nothing found earlier (an outer part,
since parts are visited before the parts inside them) breaks that row already.
-}
addBreak : Set Int -> Int -> A.Position -> Dict Int Int -> Dict Int Int
addBreak longRows previousEndRow (A.Position row column) breaks =
    if row == previousEndRow && Set.member row longRows && not (Dict.member row breaks) then
        Dict.insert row column breaks

    else
        breaks


startOf : A.Located a -> A.Position
startOf (A.At (A.Region start _) _) =
    start


endRow : A.Located a -> Int
endRow (A.At (A.Region _ (A.Position row _)) _) =
    row


{-| A break before the second of `items`, after the first's `end`.
-}
secondItemBreak : Set Int -> (item -> Int) -> (item -> A.Position) -> List item -> Dict Int Int -> Dict Int Int
secondItemBreak longRows end start items breaks =
    case items of
        first :: second :: _ ->
            addBreak longRows (end first) (start second) breaks

        _ ->
            breaks


{-| A break before the second of `fields` (name and value or type), after the first's value.
-}
secondFieldBreak : Set Int -> List ( A.Located String, A.Located value ) -> Dict Int Int -> Dict Int Int
secondFieldBreak longRows fields breaks =
    secondItemBreak longRows (\( _, value ) -> endRow value) (\( name, _ ) -> startOf name) fields breaks


declBreaks : Set Int -> Decl.Decl -> Dict Int Int -> Dict Int Int
declBreaks longRows decl breaks =
    case decl of
        Decl.Value _ (A.At _ (Src.Value value)) ->
            breaks
                |> annotationBreaks longRows value.tipe
                |> exprBreaks longRows (Tuple.second value.body)

        Decl.Union _ (A.At _ (Src.Union _ _ first rest)) ->
            List.foldl
                (\( _, ( _, args ) ) found -> List.foldl (\( _, arg ) -> typeBreaks longRows arg) found args)
                breaks
                (first :: rest)

        Decl.Alias _ (A.At _ (Src.Alias alias)) ->
            typeBreaks longRows (Tuple.second alias.tipe) breaks

        Decl.Port _ (Src.Port _ _ tipe) ->
            typeBreaks longRows tipe breaks


annotationBreaks : Set Int -> Maybe (Src.C1 (Src.C2 Src.Type)) -> Dict Int Int -> Dict Int Int
annotationBreaks longRows annotation breaks =
    case annotation of
        Just ( _, ( _, tipe ) ) ->
            typeBreaks longRows tipe breaks

        Nothing ->
            breaks


exprBreaks : Set Int -> Src.Expr -> Dict Int Int -> Dict Int Int
exprBreaks longRows (A.At (A.Region (A.Position startRow _) _) expr) breaks =
    case expr of
        Src.Chr _ ->
            breaks

        Src.Str _ _ ->
            breaks

        Src.Int _ _ ->
            breaks

        Src.Float _ _ ->
            breaks

        Src.Var _ _ ->
            breaks

        Src.VarQual _ _ _ ->
            breaks

        Src.List items _ ->
            let
                exprs : List Src.Expr
                exprs =
                    List.map Tuple.second items
            in
            List.foldl (exprBreaks longRows) (secondItemBreak longRows endRow startOf exprs breaks) exprs

        Src.Op _ ->
            breaks

        Src.Negate inner ->
            exprBreaks longRows inner breaks

        Src.Binops ( first, ( _, operator ) ) rest last ->
            List.foldl (exprBreaks longRows)
                (addBreak longRows (endRow first) (startOf operator) breaks)
                (first :: List.map Tuple.first rest ++ [ last ])

        Src.Lambda ( _, args ) ( _, body ) ->
            let
                argsEndRow : Int
                argsEndRow =
                    List.foldl (\( _, arg ) _ -> endRow arg) startRow args
            in
            exprBreaks longRows body (addBreak longRows argsEndRow (startOf body) breaks)

        Src.Call function ( _, firstArg ) rest ->
            List.foldl (exprBreaks longRows)
                (addBreak longRows (endRow function) (startOf firstArg) breaks)
                (function :: firstArg :: List.map Tuple.second rest)

        Src.If ( _, ( ( _, condition ), ( _, then_ ) ) ) elseIfs ( _, else_ ) ->
            List.foldl (exprBreaks longRows)
                breaks
                (condition :: then_ :: List.concatMap (\( _, ( ( _, c ), ( _, t ) ) ) -> [ c, t ]) elseIfs ++ [ else_ ])

        Src.Let defs _ body ->
            exprBreaks longRows body (List.foldl (\( _, A.At _ def ) -> defBreaks longRows def) breaks defs)

        Src.Case _ ( _, subject ) branches ->
            List.foldl (\( _, ( _, branch ) ) -> exprBreaks longRows branch) (exprBreaks longRows subject breaks) branches

        Src.Accessor _ ->
            breaks

        Src.Access record _ ->
            exprBreaks longRows record breaks

        Src.Update ( _, record ) ( _, ( first, rest ) ) ->
            let
                fields : List ( A.Located String, Src.Expr )
                fields =
                    List.map fieldParts (first :: rest)
            in
            case fields of
                ( firstName, _ ) :: _ ->
                    List.foldl (\( _, value ) -> exprBreaks longRows value)
                        (exprBreaks longRows record (addBreak longRows (endRow record) (startOf firstName) breaks))
                        fields

                [] ->
                    exprBreaks longRows record breaks

        Src.Record ( _, fieldsWithComments ) ->
            let
                fields : List ( A.Located String, Src.Expr )
                fields =
                    List.map fieldParts fieldsWithComments
            in
            List.foldl (\( _, value ) -> exprBreaks longRows value)
                (secondFieldBreak longRows fields breaks)
                fields

        Src.Unit ->
            breaks

        Src.Tuple ( _, first ) ( _, second ) rest ->
            List.foldl (exprBreaks longRows)
                (addBreak longRows (endRow first) (startOf second) breaks)
                (first :: second :: List.map Tuple.second rest)

        Src.Shader _ _ ->
            breaks

        Src.Parens ( _, inner ) ->
            exprBreaks longRows inner breaks


fieldParts : Src.C2Eol ( Src.C1 (A.Located String), Src.C1 value ) -> ( A.Located String, value )
fieldParts ( _, ( ( _, name ), ( _, value ) ) ) =
    ( name, value )


defBreaks : Set Int -> Src.Def -> Dict Int Int -> Dict Int Int
defBreaks longRows def breaks =
    case def of
        Src.Define _ _ ( _, body ) annotation ->
            exprBreaks longRows body (annotationBreaks longRows annotation breaks)

        Src.Destruct _ ( _, body ) ->
            exprBreaks longRows body breaks


typeBreaks : Set Int -> Src.Type -> Dict Int Int -> Dict Int Int
typeBreaks longRows (A.At _ tipe) breaks =
    case tipe of
        Src.TLambda ( _, from ) ( _, to ) ->
            typeBreaks longRows to (typeBreaks longRows from (addBreak longRows (endRow from) (startOf to) breaks))

        Src.TVar _ ->
            breaks

        Src.TType _ _ args ->
            List.foldl (\( _, arg ) -> typeBreaks longRows arg) breaks args

        Src.TTypeQual _ _ _ args ->
            List.foldl (\( _, arg ) -> typeBreaks longRows arg) breaks args

        Src.TRecord fieldsWithComments _ ->
            let
                fields : List ( A.Located String, Src.Type )
                fields =
                    List.map fieldParts fieldsWithComments
            in
            List.foldl (\( _, fieldType ) -> typeBreaks longRows fieldType)
                (secondFieldBreak longRows fields breaks)
                fields

        Src.TRecordExt ( _, extended ) first rest _ ->
            let
                fields : List ( A.Located String, Src.Type )
                fields =
                    List.map fieldParts (first :: rest)
            in
            List.foldl (\( _, fieldType ) -> typeBreaks longRows fieldType)
                (List.head fields
                    |> Maybe.map (\( firstName, _ ) -> addBreak longRows (endRow extended) (startOf firstName) breaks)
                    |> Maybe.withDefault breaks
                )
                fields

        Src.TUnit ->
            breaks

        Src.TTuple ( _, first ) ( _, second ) rest ->
            List.foldl (typeBreaks longRows)
                (addBreak longRows (endRow first) (startOf second) breaks)
                (first :: second :: List.map Tuple.second rest)

        Src.TParens ( _, inner ) ->
            typeBreaks longRows inner breaks


{-| The same text, in one piece (String.map makes a new String of its own). Not
`String.map identity`, which elm-review's Simplify would turn back into `text`. Anything
that parses a text built from pieces (the text box's) needs it first (see `format`).
-}
flat : String -> String
flat text =
    String.map sameChar text


sameChar : Char -> Char
sameChar char =
    char
