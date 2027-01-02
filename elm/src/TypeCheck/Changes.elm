module TypeCheck.Changes exposing (Source, ToCheck, fromText, moved, movedLine, toCheck)

{-| Which of a module's declarations need checking again after a change, and a text to check them
with.

A value's annotation is all that the rest of the module needs to know about it. So a change to its
code needs a check of that value alone, and a change to its type one of the values that name it.

-}

import Array exposing (Array)
import CodeEditor.Declarations
import Compiler.Core.Annotation
import Compiler.IR.Source
import Compiler.Parse.Declaration
import Dict exposing (Dict)
import ElmSyntax
import Set exposing (Set)


{-| A module's text, as the code editor keeps it: the lines before its first declaration (the
`module` line and the imports), and its declarations.
-}
type alias Source =
    { header : List String, declarations : List CodeEditor.Declarations.Declaration }


{-| `text` has the module's lines where they are, but the values that don't need checking have
only their annotation. `names` are the declarations that do.
-}
type alias ToCheck =
    { names : Set String, text : String }


fromText : String -> Source
fromText text =
    let
        lines : List String
        lines =
            String.lines text

        declarations : List CodeEditor.Declarations.Declaration
        declarations =
            List.map2 (\line start -> { text = line, start = start }) lines (ElmSyntax.startStates lines)
                |> CodeEditor.Declarations.build
                |> CodeEditor.Declarations.list
    in
    { header =
        case declarations of
            first :: _ ->
                List.take first.firstLine lines

            [] ->
                lines
    , declarations = declarations
    }


{-| What to check in `after`, when `before` was checked and had no problems. `Nothing` when that is
the whole module: a type, a port or an import that others may use changed.
-}
toCheck : Source -> Source -> Maybe ToCheck
toCheck before after =
    let
        old : Dict String Piece
        old =
            byName before

        new : Dict String Piece
        new =
            byName after

        values : List ( String, Value )
        values =
            List.filterMap
                (\( name, piece ) ->
                    case piece.kind of
                        IsValue value ->
                            Just ( name, value )

                        Other ->
                            Nothing
                )
                (Dict.toList new)

        changed : Set String
        changed =
            Dict.filter (\name piece -> Maybe.map .text (Dict.get name old) /= Just piece.text) new
                |> Dict.keys
                |> Set.fromList

        -- The names that are new or gone, or may have another type.
        retyped : Set String
        retyped =
            Dict.filter (\name piece -> Maybe.map typeOf (Dict.get name old) /= Just (typeOf piece)) new
                |> Dict.keys
                |> List.append (Dict.keys (Dict.diff old new))
                |> Set.fromList

        names : Set String
        names =
            Set.union
                changed
                (Set.fromList (List.filterMap (\( name, value ) -> ifSo (value.annotation == Nothing) name) values))
                |> Set.union (usersOf (List.length values + Set.size retyped) values (Set.toList retyped) Set.empty)
                |> constantsUsed values
    in
    if
        importsChanged before.header after.header
            || (others before /= others after)
            -- Two declarations with the same name.
            || (Dict.size old /= List.length before.declarations)
            || (Dict.size new /= List.length after.declarations)
    then
        Nothing

    else
        Just
            { names = names
            , text =
                (after.header
                    ++ List.concatMap
                        (\declaration ->
                            let
                                lines : List String
                                lines =
                                    String.split "\n" declaration.text

                                ( name, { kind } ) =
                                    pieceOf declaration
                            in
                            case kind of
                                IsValue value ->
                                    if Set.member name names then
                                        lines

                                    else
                                        withoutCode name value lines

                                Other ->
                                    lines
                        )
                        after.declarations
                )
                    |> String.join "\n"
            }


ifSo : Bool -> a -> Maybe a
ifSo condition a =
    if condition then
        Just a

    else
        Nothing


{-| Whether the header changed in another way than having more imports, none of which gives the
module names it could have used already.
-}
importsChanged : List String -> List String -> Bool
importsChanged before after =
    let
        imports : List String -> Set String
        imports header =
            List.filter (\line -> not (String.isEmpty (String.trim line))) header |> Set.fromList

        added : List String
        added =
            Set.diff (imports after) (imports before) |> Set.toList
    in
    not (Set.isEmpty (Set.diff (imports before) (imports after)))
        || List.any (\line -> not (String.startsWith "import " line) || List.length (String.words line) /= 2) added


{-| How far down each declaration of `after` is from where the one with the same name was in
`before`.
-}
moved : Source -> Source -> Dict String Int
moved before after =
    let
        lines : Source -> Dict String Int
        lines source =
            List.map (\declaration -> ( Tuple.first (pieceOf declaration), declaration.firstLine )) source.declarations
                |> Dict.fromList

        old : Dict String Int
        old =
            lines before
    in
    Dict.map (\name line -> line - Maybe.withDefault line (Dict.get name old)) (lines after)


{-| Where a line (from 0) of `before` is in `after`, if it is in a declaration that is still there and
isn't one of `names`.
-}
movedLine : Set String -> Source -> Source -> Int -> Maybe Int
movedLine names before after =
    let
        down : Dict String Int
        down =
            moved before after

        lines : Array (Maybe Int)
        lines =
            List.repeat (List.length before.header) Nothing
                ++ List.concatMap
                    (\declaration ->
                        let
                            name : String
                            name =
                                Tuple.first (pieceOf declaration)
                        in
                        List.range declaration.firstLine (declaration.firstLine + declaration.lineCount - 1)
                            |> List.map
                                (\line ->
                                    if Set.member name names then
                                        Nothing

                                    else
                                        Dict.get name down |> Maybe.map ((+) line)
                                )
                    )
                    before.declarations
                |> Array.fromList
    in
    \line -> Array.get line lines |> Maybe.andThen identity



-- PIECES


type alias Piece =
    { text : String, kind : Kind }


type Kind
    = IsValue Value
      -- A type, a port, or code that doesn't parse.
    | Other


{-| `annotation`: the lines (from 0) from the one its annotation starts on to just before the one
its code starts on.
-}
type alias Value =
    { text : String, annotation : Maybe ( Int, Int ), hasArguments : Bool }


byName : Source -> Dict String Piece
byName source =
    List.map pieceOf source.declarations |> Dict.fromList


{-| The declarations that aren't values.
-}
others : Source -> List String
others source =
    List.filterMap
        (\declaration ->
            case (Tuple.second (pieceOf declaration)).kind of
                IsValue _ ->
                    Nothing

                Other ->
                    Just (String.trimRight declaration.text)
        )
        source.declarations


{-| A declaration by its name, or by its text if it doesn't parse.
-}
pieceOf : CodeEditor.Declarations.Declaration -> ( String, Piece )
pieceOf declaration =
    let
        text : String
        text =
            String.trimRight declaration.text
    in
    case declaration.syntax of
        [ ( _, Compiler.Parse.Declaration.Value _ (Compiler.Core.Annotation.At _ (Compiler.IR.Source.Value value)) ) ] ->
            let
                (Compiler.Core.Annotation.At (Compiler.Core.Annotation.Region (Compiler.Core.Annotation.Position row _) _) name) =
                    Tuple.second value.name
            in
            ( name
            , { text = text
              , kind =
                    IsValue
                        { text = text
                        , annotation =
                            Maybe.map
                                (\( _, ( _, Compiler.Core.Annotation.At (Compiler.Core.Annotation.Region (Compiler.Core.Annotation.Position typeRow _) _) _ ) ) ->
                                    ( annotationLine name typeRow (String.split "\n" text), row - 1 )
                                )
                                value.tipe
                        , hasArguments = not (List.isEmpty value.args)
                        }
              }
            )

        [ ( _, Compiler.Parse.Declaration.Union _ (Compiler.Core.Annotation.At _ (Compiler.IR.Source.Union ( _, Compiler.Core.Annotation.At _ name ) _ _ _)) ) ] ->
            ( name, { text = text, kind = Other } )

        [ ( _, Compiler.Parse.Declaration.Alias _ (Compiler.Core.Annotation.At _ (Compiler.IR.Source.Alias { name })) ) ] ->
            ( Compiler.Core.Annotation.toValue (Tuple.second name), { text = text, kind = Other } )

        [ ( _, Compiler.Parse.Declaration.Port _ (Compiler.IR.Source.Port _ ( _, Compiler.Core.Annotation.At _ name ) _) ) ] ->
            ( name, { text = text, kind = Other } )

        _ ->
            ( text, { text = text, kind = Other } )


{-| The line (from 0) an annotation starts on: the last one that starts with its name, up to the
one its type starts on.
-}
annotationLine : String -> Int -> List String -> Int
annotationLine name typeRow lines =
    List.take typeRow lines
        |> List.indexedMap Tuple.pair
        |> List.filter (\( _, line ) -> String.startsWith name line)
        |> List.reverse
        |> List.head
        |> Maybe.map Tuple.first
        |> Maybe.withDefault 0


{-| What the others can tell of a value's type: its annotation, or without one its code.
-}
typeOf : Piece -> String
typeOf piece =
    case piece.kind of
        IsValue value ->
            case value.annotation of
                Just ( from, to ) ->
                    String.split "\n" value.text |> List.take to |> List.drop from |> String.join "\n"

                Nothing ->
                    value.text

        Other ->
            piece.text


{-| A value with an annotation, in as many lines, but with no code. `Debug.todo` can be of any type.
-}
withoutCode : String -> Value -> List String -> List String
withoutCode name value lines =
    case value.annotation of
        Just ( from, to ) ->
            List.indexedMap
                (\index line ->
                    if index == to then
                        name ++ " = Debug.todo \"\""

                    else if index >= from && index < to then
                        line

                    else
                        ""
                )
                lines

        Nothing ->
            lines


{-| Those of `values` that name one of `names`, and what names those that have no annotation, as
their type may change too. A name is looked for in the text, so some that don't use it can be found
as well: that only checks more than needed.
-}
usersOf : Int -> List ( String, Value ) -> List String -> Set String -> Set String
usersOf stepsLeft values names found =
    if stepsLeft <= 0 then
        found

    else
        case names of
            [] ->
                found

            name :: rest ->
                let
                    users : List ( String, Value )
                    users =
                        List.filter (\( user, value ) -> not (Set.member user found) && mentions name value.text) values
                in
                usersOf (stepsLeft - 1)
                    values
                    (List.filterMap (\( user, value ) -> ifSo (value.annotation == Nothing) user) users ++ rest)
                    (List.foldl (\( user, _ ) -> Set.insert user) found users)


{-| Whether `text` has `name` in it as a whole word.
-}
mentions : String -> String -> Bool
mentions name text =
    String.indexes name text
        |> List.any
            (\index ->
                not (isNamePart (String.slice (index - 1) index text))
                    && not
                        (isNamePart (String.slice (index + String.length name) (index + String.length name + 1) text))
            )


isNamePart : String -> Bool
isNamePart char =
    String.any (\c -> Char.isAlphaNum c || c == '_') char


{-| Adds the values without arguments that those without arguments among `names` use, directly or
not: values can't need each other to be worked out, and eco finds those that do from their code.
-}
constantsUsed : List ( String, Value ) -> Set String -> Set String
constantsUsed values names =
    let
        constants : List ( String, Value )
        constants =
            List.filter (\( _, value ) -> not value.hasArguments) values

        visit : Int -> List ( String, Value ) -> Set String -> Set String
        visit stepsLeft left found =
            if stepsLeft <= 0 then
                found

            else
                case left of
                    [] ->
                        found

                    ( _, value ) :: rest ->
                        let
                            used : List ( String, Value )
                            used =
                                List.filter
                                    (\( name, _ ) -> not (Set.member name found) && mentions name value.text)
                                    constants
                        in
                        visit (stepsLeft - 1) (used ++ rest) (List.foldl (\( name, _ ) -> Set.insert name) found used)
    in
    visit
        (List.length values + List.length constants)
        (List.filter (\( name, _ ) -> Set.member name names) constants)
        names
