module Formatter exposing (flat, format, shortLines)

{-| Formats Elm code by reading it into a tree (Rules.Ast), the one the Code app keeps modules
as, and printing that (Rules.ToSource): what the tree doesn't have, such as parentheses that
change nothing, goes. The rest is laid out as elm-format 0.8.8 does it (tools/format/README.md).
-}

import Compiler.Core.Annotation
import Compiler.IR.Source
import Compiler.Lexer.Primitives
import Compiler.Parse.Declaration
import Compiler.Parse.Error
import Compiler.Parse.Module
import Dict exposing (Dict)
import Rules.FromSource
import Rules.ToSource
import Set exposing (Set)


{-| The module's text formatted, or `Nothing` if it doesn't parse.

Both texts are copied into one flat String first (`flat`): eco keeps a long String
built from many pieces (String.join of the formatted lines, or the text box's edits) as
a tree of pieces as deep as there were pieces, and each String.slice in the parser then
walks down it. Formatting Main.elm's own formatted text took minutes that way, natively,
and the hang watchdog stopped Elm OS (eco issue "String.concat builds a rope as deep as
the list is long", /mnt/project-files/elm-os/eco-concat-deep-rope-sscce.tar.gz).

Lines longer than `maxLineLength` are then broken (`shortLines`).

-}
format : String -> Maybe String
format text =
    formatKeepingLines text |> Maybe.map shortLines


{-| What `Rules.ToSource.print` gave, with its lines longer than `maxLineLength` broken
(`breakLongLines`): what `format` gives for it, without formatting a text that has no such line
again. Everything that prints a tree into a module's text needs it, or `make format-check` fails
on the module.
-}
shortLines : String -> String
shortLines printed =
    let
        plain : String
        plain =
            flat printed

        broken : String
        broken =
            breakLongLines maxRounds plain
    in
    if broken == plain || Maybe.map flat (formatKeepingLines broken) == Just broken then
        broken

    else
        -- formatting it again would change it, so `make format-check` would fail
        -- on it; never seen since end-of-line comments are left alone
        plain


{-| `format` without breaking long lines.
-}
formatKeepingLines : String -> Maybe String
formatKeepingLines text =
    Rules.FromSource.parse (flat text) |> Result.toMaybe |> Maybe.map Rules.ToSource.print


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
        -- positions on the text's own rows (the parse for the tree counts only the rows
        -- between tokens, not those inside a block comment or a """ string)
        case
            Compiler.Lexer.Primitives.fromByteStringWithRows
                (Compiler.Parse.Module.chompModule Rules.FromSource.projectType)
                Compiler.Parse.Error.ModuleBadEnd
                text
        of
            Ok modu ->
                let
                    breaks : Dict Int Int
                    breaks =
                        List.foldl (\( _, decl ) found -> declBreaks longRows decl found) Dict.empty modu.decls
                in
                if Dict.isEmpty breaks then
                    text

                else
                    case formatKeepingLines (insertLineBreaks breaks lines) of
                        Just formatted ->
                            let
                                again : String
                                again =
                                    flat formatted
                            in
                            if again == text then
                                text

                            else
                                breakLongLines (roundsLeft - 1) again

                        Nothing ->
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
addBreak : Set Int -> Int -> Compiler.Core.Annotation.Position -> Dict Int Int -> Dict Int Int
addBreak longRows previousEndRow (Compiler.Core.Annotation.Position row column) breaks =
    if row == previousEndRow && Set.member row longRows && not (Dict.member row breaks) then
        Dict.insert row column breaks

    else
        breaks


startOf : Compiler.Core.Annotation.Located a -> Compiler.Core.Annotation.Position
startOf (Compiler.Core.Annotation.At (Compiler.Core.Annotation.Region start _) _) =
    start


endRow : Compiler.Core.Annotation.Located a -> Int
endRow (Compiler.Core.Annotation.At (Compiler.Core.Annotation.Region _ (Compiler.Core.Annotation.Position row _)) _) =
    row


{-| A break before the second of `items`, after the first's `end`.
-}
secondItemBreak :
    Set Int
    -> (item -> Int)
    -> (item -> Compiler.Core.Annotation.Position)
    -> List item
    -> Dict Int Int
    -> Dict Int Int
secondItemBreak longRows end start items breaks =
    case items of
        first :: second :: _ ->
            addBreak longRows (end first) (start second) breaks

        _ ->
            breaks


{-| A break before the second of `fields` (name and value or type), after the first's value.
-}
secondFieldBreak :
    Set Int
    -> List ( Compiler.Core.Annotation.Located String, Compiler.Core.Annotation.Located value )
    -> Dict Int Int
    -> Dict Int Int
secondFieldBreak longRows fields breaks =
    secondItemBreak longRows (\( _, value ) -> endRow value) (\( name, _ ) -> startOf name) fields breaks


declBreaks : Set Int -> Compiler.Parse.Declaration.Decl -> Dict Int Int -> Dict Int Int
declBreaks longRows decl breaks =
    case decl of
        Compiler.Parse.Declaration.Value _ (Compiler.Core.Annotation.At _ (Compiler.IR.Source.Value value)) ->
            breaks
                |> annotationBreaks longRows value.tipe
                |> exprBreaks longRows (Tuple.second value.body)

        Compiler.Parse.Declaration.Union _ (Compiler.Core.Annotation.At _ (Compiler.IR.Source.Union _ _ first rest)) ->
            List.foldl
                (\( _, ( _, args ) ) found -> List.foldl (\( _, arg ) -> typeBreaks longRows arg) found args)
                breaks
                (first :: rest)

        Compiler.Parse.Declaration.Alias _ (Compiler.Core.Annotation.At _ (Compiler.IR.Source.Alias alias)) ->
            typeBreaks longRows (Tuple.second alias.tipe) breaks

        Compiler.Parse.Declaration.Port _ (Compiler.IR.Source.Port _ _ tipe) ->
            typeBreaks longRows tipe breaks

        Compiler.Parse.Declaration.BadSyntax _ ->
            breaks


annotationBreaks :
    Set Int
    -> Maybe (Compiler.IR.Source.C1 (Compiler.IR.Source.C2 Compiler.IR.Source.Type))
    -> Dict Int Int
    -> Dict Int Int
annotationBreaks longRows annotation breaks =
    case annotation of
        Just ( _, ( _, tipe ) ) ->
            typeBreaks longRows tipe breaks

        Nothing ->
            breaks


exprBreaks : Set Int -> Compiler.IR.Source.Expr -> Dict Int Int -> Dict Int Int
exprBreaks longRows (Compiler.Core.Annotation.At (Compiler.Core.Annotation.Region (Compiler.Core.Annotation.Position startRow _) _) expr) breaks =
    case expr of
        Compiler.IR.Source.Chr _ ->
            breaks

        Compiler.IR.Source.Str _ _ ->
            breaks

        Compiler.IR.Source.Int _ _ ->
            breaks

        Compiler.IR.Source.Float _ _ ->
            breaks

        Compiler.IR.Source.Var _ _ ->
            breaks

        Compiler.IR.Source.VarQual _ _ _ ->
            breaks

        Compiler.IR.Source.List items _ ->
            let
                exprs : List Compiler.IR.Source.Expr
                exprs =
                    List.map Tuple.second items
            in
            List.foldl (exprBreaks longRows) (secondItemBreak longRows endRow startOf exprs breaks) exprs

        Compiler.IR.Source.Op _ ->
            breaks

        Compiler.IR.Source.Negate inner ->
            exprBreaks longRows inner breaks

        Compiler.IR.Source.Binops ( first, ( _, operator ) ) rest last ->
            List.foldl (exprBreaks longRows)
                (addBreak longRows (endRow first) (startOf operator) breaks)
                (first :: List.map Tuple.first rest ++ [ last ])

        Compiler.IR.Source.Lambda ( _, args ) ( _, body ) ->
            let
                argsEndRow : Int
                argsEndRow =
                    List.foldl (\( _, arg ) _ -> endRow arg) startRow args
            in
            exprBreaks longRows body (addBreak longRows argsEndRow (startOf body) breaks)

        Compiler.IR.Source.Call function ( _, firstArg ) rest ->
            List.foldl (exprBreaks longRows)
                (addBreak longRows (endRow function) (startOf firstArg) breaks)
                (function :: firstArg :: List.map Tuple.second rest)

        Compiler.IR.Source.If ( _, ( ( _, condition ), ( _, then_ ) ) ) elseIfs ( _, else_ ) ->
            List.foldl (exprBreaks longRows)
                breaks
                (condition :: then_ :: List.concatMap (\( _, ( ( _, c ), ( _, t ) ) ) -> [ c, t ]) elseIfs ++ [ else_ ])

        Compiler.IR.Source.Let defs _ body ->
            exprBreaks
                longRows
                body
                (List.foldl (\( _, Compiler.Core.Annotation.At _ def ) -> defBreaks longRows def) breaks defs)

        Compiler.IR.Source.Case _ ( _, subject ) branches ->
            List.foldl
                (\( _, ( _, branch ) ) -> exprBreaks longRows branch)
                (exprBreaks longRows subject breaks)
                branches

        Compiler.IR.Source.Accessor _ ->
            breaks

        Compiler.IR.Source.Access record _ ->
            exprBreaks longRows record breaks

        Compiler.IR.Source.Update ( _, record ) ( _, ( first, rest ) ) ->
            let
                fields : List ( Compiler.Core.Annotation.Located String, Compiler.IR.Source.Expr )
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

        Compiler.IR.Source.Record ( _, fieldsWithComments ) ->
            let
                fields : List ( Compiler.Core.Annotation.Located String, Compiler.IR.Source.Expr )
                fields =
                    List.map fieldParts fieldsWithComments
            in
            List.foldl (\( _, value ) -> exprBreaks longRows value)
                (secondFieldBreak longRows fields breaks)
                fields

        Compiler.IR.Source.Unit ->
            breaks

        Compiler.IR.Source.Tuple ( _, first ) ( _, second ) rest ->
            List.foldl (exprBreaks longRows)
                (addBreak longRows (endRow first) (startOf second) breaks)
                (first :: second :: List.map Tuple.second rest)

        Compiler.IR.Source.Shader _ _ ->
            breaks

        Compiler.IR.Source.Parens ( _, inner ) ->
            exprBreaks longRows inner breaks

        Compiler.IR.Source.BadSyntax _ ->
            breaks


fieldParts :
    Compiler.IR.Source.C2Eol
        ( Compiler.IR.Source.C1 (Compiler.Core.Annotation.Located String)
        , Compiler.IR.Source.C1 value
        )
    -> ( Compiler.Core.Annotation.Located String, value )
fieldParts ( _, ( ( _, name ), ( _, value ) ) ) =
    ( name, value )


defBreaks : Set Int -> Compiler.IR.Source.Def -> Dict Int Int -> Dict Int Int
defBreaks longRows def breaks =
    case def of
        Compiler.IR.Source.Define _ _ ( _, body ) annotation ->
            exprBreaks longRows body (annotationBreaks longRows annotation breaks)

        Compiler.IR.Source.Destruct _ ( _, body ) ->
            exprBreaks longRows body breaks

        Compiler.IR.Source.BadDefinition _ ->
            breaks


typeBreaks : Set Int -> Compiler.IR.Source.Type -> Dict Int Int -> Dict Int Int
typeBreaks longRows (Compiler.Core.Annotation.At _ tipe) breaks =
    case tipe of
        Compiler.IR.Source.TLambda ( _, from ) ( _, to ) ->
            typeBreaks longRows to (typeBreaks longRows from (addBreak longRows (endRow from) (startOf to) breaks))

        Compiler.IR.Source.TVar _ ->
            breaks

        Compiler.IR.Source.TType _ _ args ->
            List.foldl (\( _, arg ) -> typeBreaks longRows arg) breaks args

        Compiler.IR.Source.TTypeQual _ _ _ args ->
            List.foldl (\( _, arg ) -> typeBreaks longRows arg) breaks args

        Compiler.IR.Source.TRecord fieldsWithComments _ ->
            let
                fields : List ( Compiler.Core.Annotation.Located String, Compiler.IR.Source.Type )
                fields =
                    List.map fieldParts fieldsWithComments
            in
            List.foldl (\( _, fieldType ) -> typeBreaks longRows fieldType)
                (secondFieldBreak longRows fields breaks)
                fields

        Compiler.IR.Source.TRecordExt ( _, extended ) first rest _ ->
            let
                fields : List ( Compiler.Core.Annotation.Located String, Compiler.IR.Source.Type )
                fields =
                    List.map fieldParts (first :: rest)
            in
            List.foldl (\( _, fieldType ) -> typeBreaks longRows fieldType)
                (List.head fields
                    |> Maybe.map (\( firstName, _ ) -> addBreak longRows (endRow extended) (startOf firstName) breaks)
                    |> Maybe.withDefault breaks
                )
                fields

        Compiler.IR.Source.TUnit ->
            breaks

        Compiler.IR.Source.TTuple ( _, first ) ( _, second ) rest ->
            List.foldl (typeBreaks longRows)
                (addBreak longRows (endRow first) (startOf second) breaks)
                (first :: second :: List.map Tuple.second rest)

        Compiler.IR.Source.TParens ( _, inner ) ->
            typeBreaks longRows inner breaks


{-| The same text, in one piece (String.map makes a new String of its own). Not
`String.map identity`, which the code rule Simplify would turn back into `text`. Anything
that parses a text built from pieces (the text box's) needs it first (see `format`).
-}
flat : String -> String
flat text =
    String.map sameChar text


sameChar : Char -> Char
sameChar char =
    char
