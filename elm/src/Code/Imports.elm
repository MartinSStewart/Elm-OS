module Code.Imports exposing (Organized, organize)

{-| The Code app hides a module's header (CodeEditor.Header) and writes it itself when the
module is saved: its imports from the names the code uses, and its exposing list without
the names it no longer declares.

Names from other modules are written with the module's full name (`Json.Encode.string`),
but for a type named like its module (`Dict`), see elm/src/Rules/QualifiedImports.elm. So
the module imports each qualifier its code writes, `M exposing (M)` for each type `M` it uses
unqualified that it doesn't declare, and `M exposing (M(..))` for such a constructor `M`. Imports with an alias or another exposing list
(in code these rules don't hold for, such as src/Compiler) stay as they are, and so do the
qualifiers and names they give.

An import that would make modules import each other in a circle is left out, and said.

-}

import Code.Move
import CodeEditor.Header
import Set exposing (Set)


{-| The module's new text, and the circles of imports that importing a module would have
made (each from this module back to it), which were left out.
-}
type alias Organized =
    { text : String
    , circles : List (List String)
    }


{-| `importsOf` gives the modules a module (of the project) imports, `[]` for one that
isn't the project's, and `isModule` whether a module exists (the project's or a package's).
A qualifier that is no module's isn't imported, so the type check says so where it is
written, not at an import the box hides. The text is unchanged if it doesn't parse.
-}
organize : { importsOf : String -> List String, isModule : String -> Bool } -> String -> String -> Organized
organize modules name text =
    case Code.Move.usesOf name text of
        Just uses ->
            organizeUses modules name uses

        Nothing ->
            { text = text, circles = [] }


organizeUses : { importsOf : String -> List String, isModule : String -> Bool } -> String -> Code.Move.Uses -> Organized
organizeUses modules name uses =
    let
        written :
            List
                { module_ : String
                , alias_ : Maybe String
                , exposing_ : Maybe (List ( String, Bool ))
                , first : Int
                , last : Int
                }
        written =
            uses.imports

        managed : { a | module_ : String, alias_ : Maybe String, exposing_ : Maybe (List ( String, Bool )) } -> Bool
        managed i =
            i.alias_
                == Nothing
                && (i.exposing_
                        == Just []
                        || i.exposing_
                        == Just [ ( i.module_, False ) ]
                        || i.exposing_
                        == Just [ ( i.module_, True ) ]
                   )

        kept :
            List
                { module_ : String
                , alias_ : Maybe String
                , exposing_ : Maybe (List ( String, Bool ))
                , first : Int
                , last : Int
                }
        kept =
            List.filter (\i -> not (managed i)) written

        keptQualifiers : Set String
        keptQualifiers =
            Set.fromList (List.map (\i -> Maybe.withDefault i.module_ i.alias_) kept)

        -- An `exposing (..)` among them could give any name.
        keptExposed : Maybe (Set String)
        keptExposed =
            List.foldl
                (\i acc ->
                    case ( acc, i.exposing_ ) of
                        ( Just names, Just items ) ->
                            Just (List.foldl (\( n, _ ) -> Set.insert n) names items)

                        _ ->
                            Nothing
                )
                (Just Set.empty)
                kept

        declared : Set String
        declared =
            Set.fromList (List.map Tuple.first uses.declarations)

        qualified : List String
        qualified =
            List.filter
                (\q ->
                    q
                        /= name
                        && not (Set.member q defaultQualifiers)
                        && not (Set.member q keptQualifiers)
                        && modules.isModule q
                )
                uses.qualifiers

        ownTypes : List String
        ownTypes =
            case keptExposed of
                Just names ->
                    List.filter
                        (\t ->
                            not (Set.member t defaultTypes)
                                && not (Set.member t names)
                                && not (Set.member t declared)
                                && t
                                /= name
                                && modules.isModule t
                        )
                        uses.unqualifiedTypes

                Nothing ->
                    []

        -- The constructor of a custom type named like its module (`Quantity`), which
        -- needs `exposing (Quantity(..))`.
        ownConstructors : List String
        ownConstructors =
            case keptExposed of
                Just names ->
                    List.filter
                        (\c ->
                            not (Set.member c defaultConstructors)
                                && not (Set.member c names)
                                && not (Set.member c declared)
                                && c
                                /= name
                                && modules.isModule c
                        )
                        uses.unqualifiedConstructors

                Nothing ->
                    []

        before : Set String
        before =
            Set.fromList (List.map .module_ written)

        wanted : List String
        wanted =
            Set.toList (Set.fromList (qualified ++ ownTypes ++ ownConstructors))

        circleOf : String -> Maybe (List String)
        circleOf module_ =
            if Set.member module_ before then
                Nothing

            else
                pathTo modules.importsOf name module_

        circles : List ( String, List String )
        circles =
            List.filterMap (\m -> circleOf m |> Maybe.map (Tuple.pair m)) wanted

        imported : List String
        imported =
            List.filter (\m -> not (List.any (\( c, _ ) -> c == m) circles)) wanted

        importText : String -> String
        importText module_ =
            if List.member module_ ownConstructors then
                "import " ++ module_ ++ " exposing (" ++ module_ ++ "(..))"

            else if List.member module_ ownTypes then
                "import " ++ module_ ++ " exposing (" ++ module_ ++ ")"

            else
                "import " ++ module_

        lines : List String
        lines =
            uses.lines

        removed : Set Int
        removed =
            written
                |> List.filter managed
                |> List.concatMap (\i -> List.range i.first i.last)
                |> Set.fromList

        insertAt : Int
        insertAt =
            case List.minimum (List.map .first written) of
                Just first ->
                    first

                Nothing ->
                    CodeEditor.Header.length (lineAt lines)

        moduleLines : Int
        moduleLines =
            CodeEditor.Header.moduleLines (lineAt lines)

        exposingLine : Maybe String
        exposingLine =
            case uses.exposing_ of
                Just items ->
                    let
                        left : List ( String, Bool )
                        left =
                            List.filter (\( n, _ ) -> Set.member n declared) items
                    in
                    if left /= items && not (List.isEmpty left) then
                        Just (CodeEditor.Header.moduleDeclaration (List.take moduleLines lines) left)

                    else
                        Nothing

                Nothing ->
                    Nothing

        newImports : List String
        newImports =
            List.map importText imported
                ++ (if List.isEmpty imported then
                        []

                    else
                        [ "" ]
                   )

        body : List String
        body =
            List.indexedMap Tuple.pair lines
                |> List.concatMap
                    (\( n, line ) ->
                        (if n == insertAt then
                            newImports

                         else
                            []
                        )
                            ++ (if Set.member n removed || n < moduleLines then
                                    []

                                else
                                    [ line ]
                               )
                    )

        header : List String
        header =
            case exposingLine of
                Just line ->
                    [ line ]

                Nothing ->
                    List.take moduleLines lines

        -- With no declarations after the header, the imports go at the end.
        atEnd : List String
        atEnd =
            if insertAt >= List.length lines then
                newImports

            else
                []
    in
    { text = String.join "\n" (header ++ body ++ atEnd)
    , circles = List.map Tuple.second circles
    }


lineAt : List String -> Int -> Maybe String
lineAt lines n =
    List.head (List.drop n lines)


{-| More than there are.
-}
maxModules : Int
maxModules =
    100000


{-| The shortest path of imports from `from` to `target`, as `target`, `from`, ..., `target`:
breadth first, looking at each module's imports once (`importsOf` lexes the module).
-}
pathTo : (String -> List String) -> String -> String -> Maybe (List String)
pathTo importsOf target from =
    let
        go : Int -> List ( String, List String ) -> Set String -> Maybe (List String)
        go stepsLeft queue seen =
            case queue of
                [] ->
                    Nothing

                ( module_, back ) :: rest ->
                    let
                        nexts : List String
                        nexts =
                            List.filter (\next -> not (Set.member next seen)) (importsOf module_)
                    in
                    if List.member target nexts then
                        Just (List.reverse (target :: back))

                    else if stepsLeft <= 0 then
                        Nothing

                    else
                        go (stepsLeft - 1)
                            (rest ++ List.map (\next -> ( next, next :: back )) nexts)
                            (List.foldl Set.insert seen nexts)
    in
    go maxModules [ ( from, [ from, target ] ) ] (Set.singleton from)


{-| Modules Elm imports by default, which need no import.
-}
defaultQualifiers : Set String
defaultQualifiers =
    Set.fromList [ "Basics", "List", "Maybe", "Result", "String", "Char", "Tuple", "Debug", "Platform", "Cmd", "Sub" ]


{-| Constructors Elm imports by default.
-}
defaultConstructors : Set String
defaultConstructors =
    Set.fromList [ "Just", "Nothing", "Ok", "Err", "True", "False", "LT", "EQ", "GT" ]


{-| Types Elm imports by default.
-}
defaultTypes : Set String
defaultTypes =
    Set.fromList
        [ "Int"
        , "Float"
        , "Bool"
        , "Never"
        , "Order"
        , "List"
        , "Maybe"
        , "Result"
        , "String"
        , "Char"
        , "Program"
        , "Cmd"
        , "Sub"
        ]
