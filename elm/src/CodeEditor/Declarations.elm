module CodeEditor.Declarations exposing
    ( Change
    , Declaration
    , Declarations
    , Line
    , Unused
    , build
    , empty
    , list
    , unused
    , update
    )

{-| The Code app's text as top-level declarations, each with its syntax tree, kept up to
date as the text changes (CodeEditor.Document keeps one), so that the editor always has a
syntax tree of what it shows, even while code is half typed.

A declaration is the lines from one line that starts in column 1, outside a comment or a
`"""` string, to the next such line. A doc comment goes with the declaration after it,
and so does a type annotation with the definition that repeats its name. A line comment
or a `{- -}` comment that starts in column 1 goes with the declaration before it. The
module's header (its `module` line, doc comment and imports: CodeEditor.Header) is not a
declaration, and isn't parsed here.

Each declaration is parsed on its own, with eco's parser recovering from syntax errors
(Compiler.Lexer.Primitives.fromByteStringRecovering): what doesn't parse is kept in the
tree as `BadSyntax` and the like, and the rest of the declaration is still parsed. A
change parses again only the declarations whose lines it touches (and the one before, which
it may join), so this takes about as long as parsing those, however long the module is.

The rows in a declaration's syntax tree count from 1 at its first line (`firstLine`).

-}

import Code.Locals
import CodeEditor.Header
import Compiler.Core.Annotation
import Compiler.IR.Source
import Compiler.Lexer.Primitives
import Compiler.Parse.Declaration
import Compiler.Parse.Error
import Compiler.Parse.Module
import Compiler.Parse.Space
import ElmSyntax
import Set exposing (Set)


{-| The declarations, or none worked out yet (`empty`): the Model isn't saved with them
(tools/wire saves this as `empty`), so after a restart they are worked out again when the
text first changes (`build`, `update`).
-}
type Declarations
    = Declarations Data
    | NotBuilt


type alias Data =
    { header : Int
    , declarations : List Parsed
    , unused : List Unused
    }


{-| One declaration: its lines and how many there are, its syntax tree, and what it
defines and uses (Code.Locals.usage).
-}
type alias Parsed =
    { lineCount : Int
    , text : String
    , syntax : List (Compiler.IR.Source.C2 Compiler.Parse.Declaration.Decl)
    , usage : Code.Locals.Usage
    }


{-| A name that is defined but not used in the module: the name, on a line (from 0) from a column to
just before another (from 0), and what it belongs to: whether another module could use it
depends on what the module exposes.
-}
type alias Unused =
    { name : String
    , line : Int
    , from : Int
    , to : Int
    , owner : Code.Locals.Owner
    }


{-| A declaration as `list` gives it: where its lines start (from 0), how many there
are, its text (lines joined with line breaks), and its syntax tree: usually one
declaration, but more where the start of one didn't parse and the rest of it does
(`Compiler.Parse.Declaration.BadSyntax`, then a declaration). The rows in the tree count
from 1 at `firstLine`.
-}
type alias Declaration =
    { firstLine : Int
    , lineCount : Int
    , text : String
    , syntax : List (Compiler.IR.Source.C2 Compiler.Parse.Declaration.Decl)
    }


{-| What `update` needs of a line: its text and the lexer state it starts in.
-}
type alias Line a =
    { a | text : String, start : ElmSyntax.State }


{-| A change to the text: lines `from` to `from + removed - 1` became `added` lines.
-}
type alias Change =
    { from : Int, removed : Int, added : Int }


empty : Declarations
empty =
    NotBuilt


{-| The declarations of a text, given its lines.
-}
build : List (Line a) -> Declarations
build lines =
    let
        header : Int
        header =
            headerLength lines
    in
    withUnused header (split (List.drop header lines) |> List.map (parse []))


{-| The declarations after the header, with what of theirs isn't used.
-}
withUnused : Int -> List Parsed -> Declarations
withUnused header declarations =
    let
        used : Set String
        used =
            List.foldl (\d soFar -> Set.union d.usage.used soFar) Set.empty declarations

        usedFields : Set String
        usedFields =
            List.foldl (\d soFar -> Set.union d.usage.usedFields soFar) Set.empty declarations

        isUsed : ( Code.Locals.Name, Code.Locals.Owner ) -> Bool
        isUsed ( name, owner ) =
            case owner of
                Code.Locals.FieldOf _ ->
                    Set.member name.name usedFields

                Code.Locals.OwnLocal ->
                    False

                Code.Locals.TopLevel ->
                    Set.member name.name used

                Code.Locals.ConstructorOf _ ->
                    Set.member name.name used

        unusedIn : Int -> Parsed -> List Unused
        unusedIn firstLine d =
            (List.map (\name -> ( name, Code.Locals.OwnLocal )) d.usage.unusedLocals
                ++ List.filter (\definition -> not (isUsed definition)) d.usage.defined
            )
                |> List.map
                    (\( name, owner ) ->
                        let
                            (Compiler.Core.Annotation.Region (Compiler.Core.Annotation.Position row column) (Compiler.Core.Annotation.Position _ endColumn)) =
                                name.region
                        in
                        { name = name.name
                        , line = firstLine + row - 1
                        , from = column - 1
                        , to = endColumn - 1
                        , owner = owner
                        }
                    )
    in
    Declarations
        { header = header
        , declarations = declarations
        , unused =
            List.foldl (\d ( at, acc ) -> ( at + d.lineCount, unusedIn at d ++ acc )) ( header, [] ) declarations
                |> Tuple.second
        }


{-| The names the module defines but doesn't use: its locals, and the top level values,
constructors and type alias fields it might expose.
-}
unused : Declarations -> List Unused
unused declarations =
    case declarations of
        Declarations data ->
            data.unused

        NotBuilt ->
            []


headerLength : List (Line a) -> Int
headerLength lines =
    let
        texts : List String
        texts =
            List.map .text lines
    in
    CodeEditor.Header.length (\n -> List.head (List.drop n texts))


{-| The declarations after `change`, given how many lines the text now has and a way to
get `count` of its lines from line `from` (fewer at the end). Builds them all when there
were none, or when the header changed.
-}
update : Change -> Int -> (Int -> Int -> List (Line a)) -> Declarations -> Declarations
update change lineCount getLines declarations =
    case declarations of
        Declarations data ->
            let
                header : Int
                header =
                    CodeEditor.Header.length
                        (\n ->
                            if n < lineCount then
                                getLines n 1 |> List.head |> Maybe.map .text

                            else
                                Nothing
                        )
            in
            if header /= data.header || change.from < data.header then
                build (getLines 0 lineCount)

            else
                withUnused data.header (updateDeclarations change lineCount getLines data)

        NotBuilt ->
            build (getLines 0 lineCount)


updateDeclarations : Change -> Int -> (Int -> Int -> List (Line a)) -> Data -> List Parsed
updateDeclarations change lineCount getLines data =
    let
        -- Every declaration with the line it started on before the change.
        starts : List ( Int, Parsed )
        starts =
            List.foldl (\d ( at, acc ) -> ( at + d.lineCount, ( at, d ) :: acc )) ( data.header, [] ) data.declarations
                |> Tuple.second
                |> List.reverse

        -- The declarations wholly before the one the change starts in and the one before
        -- that (which the change may join to it, by indenting its first line), kept.
        kept : List ( Int, Parsed )
        kept =
            keptBefore change.from starts

        scanFrom : Int
        scanFrom =
            List.foldl (\( _, d ) at -> at + d.lineCount) data.header kept

        -- The declarations from there, with where each starts after the change, if it is
        -- after the lines the change made.
        after : List ( Int, Parsed )
        after =
            List.filter (\( at, _ ) -> at >= change.from + change.removed) starts
                |> List.map (\( at, d ) -> ( at + change.added - change.removed, d ))

        old : List Parsed
        old =
            List.drop (List.length kept) data.declarations

        ( scanned, rest ) =
            scan getLines lineCount (change.from + change.added) after scanFrom

        -- The declarations the scanned lines were before the change.
        replaced : List Parsed
        replaced =
            List.take (List.length old - List.length rest) old
    in
    List.map Tuple.second kept ++ List.map (parse replaced) scanned ++ rest


{-| The declarations of `starts` before the one holding line `line` and the one before it.
-}
keptBefore : Int -> List ( Int, Parsed ) -> List ( Int, Parsed )
keptBefore line starts =
    let
        before : List ( Int, Parsed )
        before =
            List.filter (\( at, d ) -> at + d.lineCount <= line) starts
    in
    List.take (List.length before - 1) before


{-| Splits the lines from `from` into declarations' lines, until a declaration starts at a
line at or after `changedEnd` where one of `after` (declarations from before the change,
with where they start now) starts too: from there on the lines are those of `after`, and
so are the declarations. Gives the lines of each declaration split, and `after` from there.
-}
scan : (Int -> Int -> List (Line a)) -> Int -> Int -> List ( Int, Parsed ) -> Int -> ( List (List String), List Parsed )
scan getLines lineCount changedEnd after from =
    scanHelp getLines lineCount changedEnd after from initialSplit


scanHelp :
    (Int -> Int -> List (Line a))
    -> Int
    -> Int
    -> List ( Int, Parsed )
    -> Int
    -> SplitState
    -> ( List (List String), List Parsed )
scanHelp getLines lineCount changedEnd after at state =
    if at >= lineCount then
        ( finish state, [] )

    else
        case scanLines changedEnd after at (getLines at batch) state of
            Stopped stopped rest ->
                ( finish stopped, rest )

            Going going ->
                scanHelp
                    getLines
                    lineCount
                    changedEnd
                    (List.filter (\( start, _ ) -> start >= at + batch) after)
                    (at + batch)
                    going


batch : Int
batch =
    64


type Scanned
    = Stopped SplitState (List Parsed)
    | Going SplitState


scanLines : Int -> List ( Int, Parsed ) -> Int -> List (Line a) -> SplitState -> Scanned
scanLines changedEnd after at lines state =
    case lines of
        line :: more ->
            let
                starts : Bool
                starts =
                    startsDeclaration line state
            in
            if starts && at >= changedEnd && not (List.isEmpty state.current) then
                case dropUntilStart at after of
                    Just rest ->
                        Stopped state rest

                    Nothing ->
                        scanLines changedEnd after (at + 1) more (step starts line state)

            else
                scanLines changedEnd after (at + 1) more (step starts line state)

        [] ->
            Going state


{-| The declarations of `after` from the one that starts at `line`, if one does.
-}
dropUntilStart : Int -> List ( Int, Parsed ) -> Maybe (List Parsed)
dropUntilStart line after =
    case after of
        ( start, d ) :: rest ->
            if start == line then
                Just (d :: List.map Tuple.second rest)

            else if start > line then
                Nothing

            else
                dropUntilStart line rest

        [] ->
            Nothing



-- SPLITTING


{-| Lines being split into declarations: the lines of the one being read (last first),
whether it has code yet (other than a doc comment), the name it annotates if it is only a
type annotation so far, and the declarations read before it (last first).
-}
type alias SplitState =
    { current : List String
    , hasCode : Bool
    , annotates : Maybe String
    , done : List (List String)
    }


initialSplit : SplitState
initialSplit =
    { current = [], hasCode = False, annotates = Nothing, done = [] }


split : List (Line a) -> List (List String)
split lines =
    List.foldl (\line state -> step (startsDeclaration line state) line state) initialSplit lines
        |> finish


finish : SplitState -> List (List String)
finish state =
    if List.isEmpty state.current then
        List.reverse state.done

    else
        List.reverse (List.reverse state.current :: state.done)


{-| Whether `line` starts a new declaration, after the lines in `state`: a line of code
in column 1 once the one being read has code, unless it defines the name that one
annotates.
-}
startsDeclaration : Line a -> SplitState -> Bool
startsDeclaration line state =
    if line.start /= ElmSyntax.Normal || not (startsCode line.text) || not state.hasCode then
        False

    else
        case state.annotates of
            Just name ->
                leadingName line.text /= name

            Nothing ->
                True


step : Bool -> Line a -> SplitState -> SplitState
step starts line state =
    let
        code : Bool
        code =
            line.start == ElmSyntax.Normal && startsCode line.text && not (String.startsWith "{-|" line.text)
    in
    if starts then
        { current = [ line.text ]
        , hasCode = code
        , annotates = annotationIf code line.text
        , done = List.reverse state.current :: state.done
        }

    else if code && not state.hasCode then
        -- The first line of code, maybe after comments or a doc comment.
        { state | current = line.text :: state.current, hasCode = True, annotates = annotationIf code line.text }

    else if code then
        -- The definition after its annotation.
        { state | current = line.text :: state.current, annotates = Nothing }

    else
        { state | current = line.text :: state.current }


annotationIf : Bool -> String -> Maybe String
annotationIf code text =
    if code then
        annotationOf text

    else
        Nothing


{-| Whether a line starts with code in column 1: not a space, not a comment (except a doc
comment, which starts the declaration after it), not empty.
-}
startsCode : String -> Bool
startsCode text =
    case String.uncons text of
        Just ( first, _ ) ->
            if first == ' ' || first == '\t' || first == '\u{000D}' then
                False

            else if String.startsWith "--" text then
                False

            else if String.startsWith "{-" text then
                String.startsWith "{-|" text

            else
                True

        Nothing ->
            False


{-| The name a line annotates, if it is a type annotation's first line (`name :`).
-}
annotationOf : String -> Maybe String
annotationOf text =
    let
        name : String
        name =
            leadingName text
    in
    if
        name
            /= ""
            && String.startsWith ":" (String.trimLeft (String.dropLeft (String.length name) text))
            && startsLower name
    then
        Just name

    else
        Nothing


leadingName : String -> String
leadingName text =
    leadingNameHelp text 0


leadingNameHelp : String -> Int -> String
leadingNameHelp text n =
    case String.uncons (String.dropLeft n text) of
        Just ( char, _ ) ->
            if n < String.length text && (Char.isAlphaNum char || char == '_') then
                leadingNameHelp text (n + 1)

            else
                String.left n text

        Nothing ->
            String.left n text


startsLower : String -> Bool
startsLower name =
    case String.uncons name of
        Just ( first, _ ) ->
            Char.isLower first

        Nothing ->
            False



-- PARSING


{-| A declaration's lines parsed, or the syntax tree of the same text in `old` if there
is one.
-}
parse : List Parsed -> List String -> Parsed
parse old lines =
    let
        text : String
        text =
            String.join "\n" lines
    in
    case List.filter (\d -> d.text == text) old of
        same :: _ ->
            { same | lineCount = List.length lines }

        [] ->
            let
                syntax : List (Compiler.IR.Source.C2 Compiler.Parse.Declaration.Decl)
                syntax =
                    parseText text
            in
            { lineCount = List.length lines
            , text = text
            , syntax = syntax
            , usage = Code.Locals.usage syntax
            }


parseText : String -> List (Compiler.IR.Source.C2 Compiler.Parse.Declaration.Decl)
parseText text =
    let
        -- One piece (String.map makes a String of its own): eco's parser is slow on a text
        -- joined from many (see Formatter.flat).
        flat : String
        flat =
            String.map sameChar (String.trimRight text)

        parser : Compiler.Lexer.Primitives.Parser Compiler.Parse.Error.Decl (List (Compiler.IR.Source.C2 Compiler.Parse.Declaration.Decl))
        parser =
            Compiler.Parse.Space.chomp Compiler.Parse.Error.DeclSpace
                |> Compiler.Lexer.Primitives.andThen (\_ -> Compiler.Parse.Module.chompDecls)
    in
    case Compiler.Lexer.Primitives.fromByteStringRecovering parser Compiler.Parse.Error.DeclStart flat of
        Ok decls ->
            decls

        Err _ ->
            [ ( ( [], [] ), Compiler.Parse.Declaration.BadSyntax (wholeText flat) ) ]


wholeText : String -> Compiler.Core.Annotation.Located String
wholeText text =
    let
        lines : List String
        lines =
            String.lines text
    in
    Compiler.Core.Annotation.At
        (Compiler.Core.Annotation.Region
            (Compiler.Core.Annotation.Position 1 1)
            (Compiler.Core.Annotation.Position
                (List.length lines)
                (1 + String.length (List.reverse lines |> List.head |> Maybe.withDefault ""))
            )
        )
        text


sameChar : Char -> Char
sameChar char =
    char



-- ASKING


list : Declarations -> List Declaration
list declarations =
    case declarations of
        Declarations data ->
            List.foldl
                (\d ( at, acc ) ->
                    ( at + d.lineCount
                    , { firstLine = at, lineCount = d.lineCount, text = d.text, syntax = d.syntax } :: acc
                    )
                )
                ( data.header, [] )
                data.declarations
                |> Tuple.second
                |> List.reverse

        NotBuilt ->
            []
