module Code.Annotate exposing (Inferred, inferred, insertions)

{-| Type annotations for the top level functions and values written without one, from the
types the Code app's type check (TypeCheck, Compiler.Checker) works out, for the Alt+Enter
menu's "Add type annotation".

A type is written as elm-format would write it, with each type named the way the module
can name it: bare when an import exposes it (or the module defines it), otherwise with the
module's alias or name (Compiler.Reporting.Render.Type.Localizer). A type from a module the
module doesn't import yet needs that import too.

-}

import Compiler.Core.Annotation as A
import Compiler.Core.Name exposing (Name)
import Compiler.Elm.ModuleName as ModuleName
import Compiler.IR.Canonical as Can
import Compiler.IR.Source as Src
import Compiler.Reporting.Render.Type.Localizer as Localizer exposing (Localizer)
import Dict exposing (Dict)
import Set exposing (Set)


{-| The annotation a declaration without one gets: the line (from 0) of the module's text
that the declaration starts on, which the annotation goes above, the annotation itself
(`name : type`), the modules it names that the module doesn't import yet, and the line an
import of them goes on (the first `import` written, or the declaration's line when there's
none).
-}
type alias Inferred =
    { line : Int
    , annotation : String
    , imports : List String
    , importLine : Int
    }


{-| The annotations the top level values of `modul` without one get, by name, from what the
type check worked out (`annotations`, every top level value's type).
-}
inferred : Src.Module -> Dict Name (Can.Annotation Name) -> Dict String Inferred
inferred ((Src.Module data) as modul) annotations =
    let
        localizer : Localizer
        localizer =
            Localizer.fromModule modul

        imported : Set String
        imported =
            Set.fromList (Src.getName modul :: List.map Src.getImportName data.imports)

        written : List Int
        written =
            List.filterMap
                (\(Src.Import ( _, A.At (A.Region (A.Position row _) _) _ ) _ _) ->
                    -- The default imports have no place in the text.
                    if row > 0 then
                        Just (row - 1)

                    else
                        Nothing
                )
                data.imports
    in
    List.filterMap
        (\(A.At (A.Region (A.Position row _) _) (Src.Value value)) ->
            case value.tipe of
                Just _ ->
                    Nothing

                Nothing ->
                    let
                        name : Name
                        name =
                            A.toValue (Tuple.second value.name)
                    in
                    Dict.get name annotations
                        |> Maybe.map
                            (\(Can.Forall _ tipe) ->
                                ( name
                                , { line = row - 1
                                  , annotation = name ++ " : " ++ toString localizer Top tipe
                                  , imports = Set.toList (Set.diff (homes tipe Set.empty) imported)
                                  , importLine = Maybe.withDefault (row - 1) (List.minimum written)
                                  }
                                )
                            )
        )
        data.values
        |> Dict.fromList


{-| What to insert, at the start of which lines (from 0, in order), to annotate a
declaration: its imports, then the annotation.
-}
insertions : Inferred -> List ( Int, String )
insertions found =
    (if List.isEmpty found.imports then
        []

     else
        [ ( found.importLine, String.concat (List.map (\name -> "import " ++ name ++ "\n") found.imports) ) ]
    )
        ++ [ ( found.line, found.annotation ++ "\n" ) ]



-- WRITING A TYPE


{-| Where a type is written: on its own, as a function's argument (left of an arrow), or as
a type's argument. Each needs parentheses around more than the one before.
-}
type Context
    = Top
    | FunctionArgument
    | TypeArgument


toString : Localizer -> Context -> Can.Type Name -> String
toString localizer context tipe =
    case tipe of
        Can.TLambda _ argument result ->
            parensIf (context /= Top)
                (toString localizer FunctionArgument argument ++ " -> " ++ toString localizer Top result)

        Can.TVar name ->
            name

        Can.TType home name arguments ->
            applied localizer context (Localizer.toChars localizer home name) arguments

        Can.TAlias home name arguments _ ->
            applied localizer context (Localizer.toChars localizer home name) (List.map Tuple.second arguments)

        Can.TRecord fields extension ->
            let
                written : List String
                written =
                    List.map
                        (\( field, fieldType ) -> field ++ " : " ++ toString localizer Top fieldType)
                        (Can.fieldsToList fields)
            in
            case ( extension, written ) of
                ( Nothing, [] ) ->
                    "{}"

                ( Nothing, _ ) ->
                    "{ " ++ String.join ", " written ++ " }"

                ( Just name, [] ) ->
                    -- Can't be written; the type check doesn't make one.
                    name

                ( Just name, _ ) ->
                    "{ " ++ name ++ " | " ++ String.join ", " written ++ " }"

        Can.TUnit ->
            "()"

        Can.TTuple first second third ->
            "( "
                ++ String.join
                    ", "
                    (List.map
                        (toString localizer Top)
                        (first :: second :: Maybe.withDefault [] (Maybe.map List.singleton third))
                    )
                ++ " )"


applied : Localizer -> Context -> String -> List (Can.Type Name) -> String
applied localizer context name arguments =
    case arguments of
        [] ->
            name

        _ ->
            parensIf (context == TypeArgument)
                (String.join " " (name :: List.map (toString localizer TypeArgument) arguments))


parensIf : Bool -> String -> String
parensIf needed text =
    if needed then
        "(" ++ text ++ ")"

    else
        text


{-| The modules the types named in a type come from.
-}
homes : Can.Type Name -> Set String -> Set String
homes tipe found =
    case tipe of
        Can.TLambda _ argument result ->
            homes result (homes argument found)

        Can.TVar _ ->
            found

        Can.TType (ModuleName.Canonical _ home) _ arguments ->
            List.foldl homes (Set.insert home found) arguments

        Can.TAlias (ModuleName.Canonical _ home) _ arguments _ ->
            List.foldl homes (Set.insert home found) (List.map Tuple.second arguments)

        Can.TRecord fields _ ->
            List.foldl homes found (List.map Tuple.second (Can.fieldsToList fields))

        Can.TUnit ->
            found

        Can.TTuple first second third ->
            List.foldl homes found (first :: second :: Maybe.withDefault [] (Maybe.map List.singleton third))
