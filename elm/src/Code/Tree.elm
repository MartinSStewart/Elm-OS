module Code.Tree exposing
    ( Declared
    , Kind(..)
    , Module(..)
    , Named
    , Names
    , Namespace(..)
    , Tree
    , fromTexts
    , noNames
    , rename
    , renameTexts
    , text
    )

{-| The Code app's modules as syntax trees (Rules.Ast) whose names point to the declarations
they mean.

Every top level name of Elm OS's own code (a value, a type, a constructor) has an id, and what it is
called is kept in one place (`Names`). A use of it in a tree has its id, so renaming it changes
only `Names`, and undoing that can't clash with what changed in the code since. The names
written in a tree are those of when it was made, and `text` writes the ones they have now.

Ids belong to names, not to text: a name written again after it was deleted has the id it had,
and a name used before anything declares it has one already. So the order modules are
read in doesn't matter, and a module that doesn't parse for a while loses nothing.

Local names and those of packages have no id.

Only renaming uses these for now (`renameTexts`): the Code app still keeps its modules as text.

-}

import Code.Index
import Code.Move
import Compiler.Core.Annotation
import Compiler.IR.Source
import Dict exposing (Dict)
import Formatter
import Rules.Ast
import Rules.Check
import Rules.ToSource
import SeqDict exposing (SeqDict)
import Set exposing (Set)


{-| Whether a name is a value's (a function, a constructor) or a type's.
-}
type Namespace
    = ValueName
    | TypeName


{-| What a top level name is called now, and the module it is in.
-}
type alias Named =
    { namespace : Namespace, module_ : String, name : String }


{-| What each id is called, and the id of each name.
-}
type alias Names =
    { byId : Dict Int Named
    , ids : Dict ( Int, String, String ) Int
    }


noNames : Names
noNames =
    { byId = Dict.empty, ids = Dict.empty }


type Module
    = Parsed Tree
      -- Code that doesn't parse (it is half typed, say).
    | Unparsed String


{-| `written` has every id the module uses or declares, with the name its tree has for it.
`declared` are its own, with how they are declared, in order. The `info` of a node that
uses a name is that name's id.
-}
type alias Tree =
    { syntax : Rules.Ast.Module () (Maybe Int)
    , written : Dict Int String
    , declared : List Declared
    }


type alias Declared =
    { id : Int, kind : Kind }


type Kind
    = Value
    | Port
    | Type
      -- A record alias's type, which is a constructor too: that one's id.
    | RecordType Int
      -- Of the custom type declared before it.
    | Constructor


key : Named -> ( Int, String, String )
key { namespace, module_, name } =
    ( namespaceNumber namespace, module_, name )


namespaceNumber : Namespace -> Int
namespaceNumber namespace =
    case namespace of
        ValueName ->
            0

        TypeName ->
            1


{-| The id of a name, a new one if it has none.
-}
idOf : Named -> Names -> ( Int, Names )
idOf name names =
    case Dict.get (key name) names.ids of
        Just id ->
            ( id, names )

        Nothing ->
            let
                id : Int
                id =
                    Dict.size names.byId
            in
            ( id, { byId = Dict.insert id name names.byId, ids = Dict.insert (key name) id names.ids } )



-- READING


{-| Modules' texts as trees, with their names' ids. `isPackage` says whether a module is a
package's. `modules` are the others there are.
-}
fromTexts :
    (String -> Bool)
    -> List ( String, String )
    -> SeqDict String Module
    -> Names
    -> ( SeqDict String Module, Names )
fromTexts isPackage texts modules names =
    let
        parsed : List ( String, Result String Rules.Ast.ParsedModule )
        parsed =
            List.map (Tuple.mapSecond parse) texts

        parsedNames : Dict String (List Own)
        parsedNames =
            List.filterMap
                (\( name, result ) ->
                    case result of
                        Ok module_ ->
                            Just ( name, List.concatMap own module_.declarations )

                        Err _ ->
                            Nothing
                )
                parsed
                |> Dict.fromList

        declaredIn : String -> List Own
        declaredIn name =
            case ( Dict.get name parsedNames, SeqDict.get name modules ) of
                ( Just found, _ ) ->
                    found

                ( Nothing, Just (Parsed tree) ) ->
                    List.concatMap own (withNames (renamedIn names tree) tree).declarations

                ( Nothing, Just (Unparsed _) ) ->
                    []

                ( Nothing, Nothing ) ->
                    []
    in
    List.foldl
        (\( name, result ) ( trees, before ) ->
            case result of
                Ok module_ ->
                    resolve isPackage declaredIn module_ before
                        |> Tuple.mapFirst (\tree -> SeqDict.insert name (Parsed tree) trees)

                Err source ->
                    ( SeqDict.insert name (Unparsed source) trees, before )
        )
        ( modules, names )
        parsed


{-| The tree, or the text again if it doesn't parse.
-}
parse : String -> Result String Rules.Ast.ParsedModule
parse source =
    case Rules.Check.parse source of
        Ok parsed ->
            Ok parsed

        Err _ ->
            Err source


type alias Own =
    { kind : Kind, namespace : Namespace, name : String }


own : Rules.Ast.Declaration region info -> List Own
own declaration =
    case declaration of
        Rules.Ast.ValueDeclaration data ->
            [ { kind = Value, namespace = ValueName, name = data.definition.name } ]

        Rules.Ast.CustomTypeDeclaration data ->
            { kind = Type, namespace = TypeName, name = data.name }
                :: List.map
                    (\constructor -> { kind = Constructor, namespace = ValueName, name = constructor.name })
                    data.constructors

        Rules.Ast.AliasDeclaration data ->
            [ { kind =
                    if isRecord data.tipe then
                        -- `resolve` puts in the constructor's id.
                        RecordType -1

                    else
                        Type
              , namespace = TypeName
              , name = data.name
              }
            ]

        Rules.Ast.PortDeclaration data ->
            [ { kind = Port, namespace = ValueName, name = data.name } ]

        Rules.Ast.UnparsedDeclaration _ ->
            []


isRecord : Rules.Ast.Annotation region info -> Bool
isRecord (Rules.Ast.Annotation data) =
    case data.node of
        Rules.Ast.RecordType _ _ _ ->
            True

        Rules.Ast.FunctionType _ _ _ ->
            False

        Rules.Ast.TypeVariable _ ->
            False

        Rules.Ast.NamedType _ _ _ ->
            False

        Rules.Ast.ExtensibleRecordType _ _ _ _ ->
            False

        Rules.Ast.UnitType ->
            False

        Rules.Ast.TupleType _ _ _ _ ->
            False


resolve : (String -> Bool) -> (String -> List Own) -> Rules.Ast.ParsedModule -> Names -> ( Tree, Names )
resolve isPackage declaredIn parsed names =
    let
        declare : Own -> ( List Declared, Names ) -> ( List Declared, Names )
        declare { kind, namespace, name } ( soFar, before ) =
            let
                ( id, after ) =
                    idOf { namespace = namespace, module_ = parsed.name, name = name } before
            in
            case kind of
                RecordType _ ->
                    let
                        ( constructor, afterBoth ) =
                            idOf { namespace = ValueName, module_ = parsed.name, name = name } after
                    in
                    ( { id = id, kind = RecordType constructor } :: soFar, afterBoth )

                Value ->
                    ( { id = id, kind = kind } :: soFar, after )

                Port ->
                    ( { id = id, kind = kind } :: soFar, after )

                Type ->
                    ( { id = id, kind = kind } :: soFar, after )

                Constructor ->
                    ( { id = id, kind = kind } :: soFar, after )

        ( declared, withDeclared ) =
            List.concatMap own parsed.declarations
                |> List.foldl declare ( [], names )
                |> Tuple.mapFirst List.reverse

        ownIds : Set Int
        ownIds =
            List.concatMap declaredIds declared |> Set.fromList

        ours : List (Rules.Ast.Import Rules.Ast.Region)
        ours =
            List.filter (\import_ -> not (isPackage import_.moduleName)) parsed.imports

        -- The names imports give unqualified, with the modules they are from.
        exposed : Dict ( Int, String ) String
        exposed =
            List.concatMap
                (\import_ ->
                    List.map
                        (\name -> ( name, import_.moduleName ))
                        (exposedNames (declaredIn import_.moduleName) import_.exposing_)
                )
                ours
                |> Dict.fromList

        qualifiers : Dict String String
        qualifiers =
            List.map (\import_ -> ( Maybe.withDefault import_.moduleName import_.alias_, import_.moduleName )) ours
                |> Dict.fromList

        -- What a name in a declaration that binds the names `bound` is, if it is one of ours.
        meaning : Set String -> ( Rules.Ast.UseKind, Rules.Ast.Reference ) -> Maybe Named
        meaning bound ( use, reference ) =
            let
                namespace : Namespace
                namespace =
                    namespaceOf use

                in_ : String -> Named
                in_ module_ =
                    { namespace = namespace, module_ = module_, name = reference.name }
            in
            if reference.qualifier /= "" then
                Dict.get reference.qualifier qualifiers |> Maybe.map in_

            else if
                Maybe.map (\id -> Set.member id ownIds) (Dict.get (key (in_ parsed.name)) withDeclared.ids)
                    == Just True
            then
                Just (in_ parsed.name)

            else if namespace == ValueName && Set.member reference.name bound then
                Nothing

            else
                Dict.get ( namespaceNumber namespace, reference.name ) exposed |> Maybe.map in_

        withBound : List ( Set String, Rules.Ast.Declaration Rules.Ast.Region () )
        withBound =
            List.map
                (\declaration ->
                    ( if Dict.isEmpty exposed then
                        Set.empty

                      else
                        Set.fromList (Rules.Ast.boundNames declaration)
                    , declaration
                    )
                )
                parsed.declarations

        used : List Named
        used =
            List.concatMap
                (\( bound, declaration ) ->
                    Rules.Ast.declarationNames declaration
                        |> List.filterMap (\use -> meaning bound ( use.kind, use.reference ))
                )
                withBound

        exposedOurs : List Named
        exposedOurs =
            Dict.toList exposed
                |> List.map
                    (\( ( namespace, name ), module_ ) ->
                        { namespace =
                            if namespace == namespaceNumber TypeName then
                                TypeName

                            else
                                ValueName
                        , module_ = module_
                        , name = name
                        }
                    )

        ( written, withUsed ) =
            List.foldl
                (\name ( soFar, before ) ->
                    let
                        ( id, after ) =
                            idOf name before
                    in
                    ( Dict.insert id name.name soFar, after )
                )
                ( List.filterMap
                    (\id -> Dict.get id withDeclared.byId |> Maybe.map (\name -> ( id, name.name )))
                    (Set.toList ownIds)
                    |> Dict.fromList
                , withDeclared
                )
                (exposedOurs ++ used)

        point : Set String -> Rules.Ast.Declaration Rules.Ast.Region () -> Rules.Ast.Declaration () (Maybe Int)
        point bound =
            Rules.Ast.mapDeclaration
                { region = \_ -> ()
                , info =
                    \use () ->
                        Maybe.andThen (meaning bound) use |> Maybe.andThen (\name -> Dict.get (key name) withUsed.ids)
                , reference = \_ _ reference -> reference
                , expr = \_ -> Nothing
                }
    in
    ( { syntax =
            { name = parsed.name
            , frame = parsed.frame
            , imports =
                List.map
                    (\import_ ->
                        { region = ()
                        , comments = import_.comments
                        , moduleName = import_.moduleName
                        , alias_ = import_.alias_
                        , exposing_ = import_.exposing_
                        }
                    )
                    parsed.imports
            , declarations = List.map (\( bound, declaration ) -> point bound declaration) withBound
            }
      , written = written
      , declared = declared
      }
    , withUsed
    )


namespaceOf : Rules.Ast.UseKind -> Namespace
namespaceOf use =
    case use of
        Rules.Ast.ValueUse ->
            ValueName

        Rules.Ast.PatternUse ->
            ValueName

        Rules.Ast.TypeUse ->
            TypeName


declaredIds : Declared -> List Int
declaredIds { id, kind } =
    case kind of
        RecordType constructor ->
            [ id, constructor ]

        Value ->
            [ id ]

        Port ->
            [ id ]

        Type ->
            [ id ]

        Constructor ->
            [ id ]


{-| The names an import's `exposing` gives, from what its module declares.
-}
exposedNames : List Own -> Rules.Ast.Exposing -> List ( Int, String )
exposedNames declared exposing_ =
    case exposing_ of
        Rules.Ast.ExposingAll ->
            List.concatMap ownNames declared

        Rules.Ast.ExposingOnly _ items ->
            List.concatMap
                (\item ->
                    case item of
                        Rules.Ast.ExposedValue name ->
                            [ ( namespaceNumber ValueName, name ) ]

                        Rules.Ast.ExposedType name ->
                            typeNames name declared

                        Rules.Ast.ExposedTypeWithVariants name ->
                            typeNames name declared ++ constructorsOf name declared

                        Rules.Ast.ExposedOperator _ ->
                            []
                )
                items


ownNames : Own -> List ( Int, String )
ownNames { kind, namespace, name } =
    if isRecordType kind then
        [ ( namespaceNumber TypeName, name ), ( namespaceNumber ValueName, name ) ]

    else
        [ ( namespaceNumber namespace, name ) ]


{-| A type's name, and its constructor's if it is a record alias.
-}
typeNames : String -> List Own -> List ( Int, String )
typeNames name declared =
    case List.filter (\item -> item.namespace == TypeName && item.name == name) declared of
        item :: _ ->
            ownNames item

        [] ->
            [ ( namespaceNumber TypeName, name ) ]


{-| The constructors of a custom type: those after it, up to the next declaration.
-}
constructorsOf : String -> List Own -> List ( Int, String )
constructorsOf name declared =
    case declared of
        item :: rest ->
            if item.namespace == TypeName && item.name == name then
                takeConstructors rest

            else
                constructorsOf name rest

        [] ->
            []


takeConstructors : List Own -> List ( Int, String )
takeConstructors declared =
    case declared of
        item :: rest ->
            if item.kind == Constructor then
                ( namespaceNumber ValueName, item.name ) :: takeConstructors rest

            else
                []

        [] ->
            []



-- WRITING


{-| The module's text, with the names its ids have now.
-}
text : Names -> Module -> String
text names module_ =
    case module_ of
        Parsed tree ->
            Rules.ToSource.print (withNames (renamedIn names tree) tree)

        Unparsed source ->
            source


{-| Whether something the module uses or declares has another name now than when it was read.
-}
isRenamed : Names -> Module -> Bool
isRenamed names module_ =
    case module_ of
        Parsed tree ->
            not (Dict.isEmpty (renamedIn names tree))

        Unparsed _ ->
            False


{-| The ids whose names aren't the ones the tree was made with, with their names now.
-}
renamedIn : Names -> Tree -> Dict Int Named
renamedIn names tree =
    Dict.foldl
        (\id written renamed ->
            case Dict.get id names.byId of
                Just now ->
                    if now.name == written then
                        renamed

                    else
                        Dict.insert id now renamed

                Nothing ->
                    renamed
        )
        Dict.empty
        tree.written


withNames : Dict Int Named -> Tree -> Rules.Ast.Module () (Maybe Int)
withNames renamed tree =
    if Dict.isEmpty renamed then
        tree.syntax

    else
        let
            syntax : Rules.Ast.Module () (Maybe Int)
            syntax =
                tree.syntax

            frame : Rules.Ast.Frame
            frame =
                syntax.frame

            -- The new names by the module and the old name.
            byName : Dict ( Int, String, String ) String
            byName =
                Dict.toList renamed
                    |> List.filterMap
                        (\( id, now ) ->
                            Dict.get id tree.written |> Maybe.map (\old -> ( key { now | name = old }, now.name ))
                        )
                    |> Dict.fromList

            newName : Namespace -> String -> String -> String
            newName namespace module_ old =
                Dict.get (key { namespace = namespace, module_ = module_, name = old }) byName |> Maybe.withDefault old

            declaration : Rules.Ast.Declaration () (Maybe Int) -> Rules.Ast.Declaration () (Maybe Int)
            declaration =
                Rules.Ast.mapDeclaration
                    { region = identity
                    , info = \_ info -> info
                    , reference =
                        \_ info reference ->
                            case Maybe.andThen (\id -> Dict.get id renamed) info of
                                Just new ->
                                    { reference | name = new.name }

                                Nothing ->
                                    reference
                    , expr = \_ -> Nothing
                    }
        in
        { syntax
            | frame =
                { frame
                    | header =
                        Maybe.map
                            (\header ->
                                { header
                                    | exports =
                                        Tuple.mapSecond
                                            (exportsWithNames (\namespace -> newName namespace syntax.name))
                                            header.exports
                                }
                            )
                            frame.header
                }
            , imports =
                List.map
                    (\import_ ->
                        { import_
                            | exposing_ =
                                exposingWithNames
                                    (\namespace -> newName namespace import_.moduleName)
                                    import_.exposing_
                        }
                    )
                    syntax.imports
            , declarations =
                List.map
                    (\item -> declarationWithNames (\namespace -> newName namespace syntax.name) (declaration item))
                    syntax.declarations
        }


declarationWithNames :
    (Namespace -> String -> String)
    -> Rules.Ast.Declaration region info
    -> Rules.Ast.Declaration region info
declarationWithNames newName declaration =
    case declaration of
        Rules.Ast.ValueDeclaration data ->
            let
                definition : Rules.Ast.Definition region info
                definition =
                    data.definition
            in
            Rules.Ast.ValueDeclaration { data | definition = { definition | name = newName ValueName definition.name } }

        Rules.Ast.CustomTypeDeclaration data ->
            Rules.Ast.CustomTypeDeclaration
                { data
                    | name = newName TypeName data.name
                    , constructors =
                        List.map
                            (\constructor -> { constructor | name = newName ValueName constructor.name })
                            data.constructors
                }

        Rules.Ast.AliasDeclaration data ->
            Rules.Ast.AliasDeclaration { data | name = newName TypeName data.name }

        Rules.Ast.PortDeclaration data ->
            Rules.Ast.PortDeclaration { data | name = newName ValueName data.name }

        Rules.Ast.UnparsedDeclaration _ ->
            declaration


exposingWithNames : (Namespace -> String -> String) -> Rules.Ast.Exposing -> Rules.Ast.Exposing
exposingWithNames newName exposing_ =
    case exposing_ of
        Rules.Ast.ExposingAll ->
            Rules.Ast.ExposingAll

        Rules.Ast.ExposingOnly layout items ->
            List.map
                (\item ->
                    case item of
                        Rules.Ast.ExposedValue name ->
                            Rules.Ast.ExposedValue (newName ValueName name)

                        Rules.Ast.ExposedType name ->
                            Rules.Ast.ExposedType (newName TypeName name)

                        Rules.Ast.ExposedTypeWithVariants name ->
                            Rules.Ast.ExposedTypeWithVariants (newName TypeName name)

                        Rules.Ast.ExposedOperator _ ->
                            item
                )
                items
                |> Rules.Ast.ExposingOnly layout


{-| The `exposing` of the `module` line.
-}
exportsWithNames :
    (Namespace -> String -> String)
    -> Compiler.Core.Annotation.Located Compiler.IR.Source.Exposing
    -> Compiler.Core.Annotation.Located Compiler.IR.Source.Exposing
exportsWithNames newName =
    mapLocated
        (\exposing_ ->
            case exposing_ of
                Compiler.IR.Source.Open _ _ ->
                    exposing_

                Compiler.IR.Source.Explicit items ->
                    mapLocated
                        (List.map
                            (Tuple.mapSecond
                                (\item ->
                                    case item of
                                        Compiler.IR.Source.Lower name ->
                                            Compiler.IR.Source.Lower (mapLocated (newName ValueName) name)

                                        Compiler.IR.Source.Upper name privacy ->
                                            Compiler.IR.Source.Upper (mapLocated (newName TypeName) name) privacy

                                        Compiler.IR.Source.Operator _ _ ->
                                            item
                                )
                            )
                        )
                        items
                        |> Compiler.IR.Source.Explicit
        )


mapLocated : (a -> b) -> Compiler.Core.Annotation.Located a -> Compiler.Core.Annotation.Located b
mapLocated change (Compiler.Core.Annotation.At region value) =
    Compiler.Core.Annotation.At region (change value)



-- RENAMING


{-| Renames a top level declaration in modules' texts (by name): the texts that change, formatted.
-}
renameTexts :
    { module_ : String, name : String, newName : String }
    -> List ( String, String )
    -> Result String (List ( String, String ))
renameTexts { module_, name, newName } texts =
    let
        names : Set String
        names =
            Set.fromList (List.map Tuple.first texts)

        ( modules, before ) =
            fromTexts
                (\other -> not (Set.member other names))
                (List.filter (\( other, source ) -> other == module_ || mentions module_ name source) texts)
                SeqDict.empty
                noNames
    in
    rename { module_ = module_, name = name, newName = newName } modules before
        |> Result.map
            (\after ->
                SeqDict.toList modules
                    |> List.filter (\( _, tree ) -> isRenamed after tree)
                    |> List.map (Tuple.mapSecond (\tree -> Formatter.shortLines (text after tree)))
            )


{-| Renames a top level declaration: only `Names` changes, so no module has to be written
again. Fails if a module that uses it couldn't have the new name.
-}
rename : { module_ : String, name : String, newName : String } -> SeqDict String Module -> Names -> Result String Names
rename { module_, name, newName } modules names =
    case SeqDict.get module_ modules of
        Just (Parsed tree) ->
            case
                List.filter
                    (\declared -> isDeclaration declared.kind && currentName names declared.id == name)
                    tree.declared
            of
                declared :: _ ->
                    case
                        List.filterMap
                            identity
                            [ nameProblem declared name newName
                            , clash (declaredIds declared) declared.kind module_ name newName modules names tree
                            ]
                    of
                        problem :: _ ->
                            Err problem

                        [] ->
                            Ok (List.foldl (setName newName) names (declaredIds declared))

                [] ->
                    Err ("There's no top level " ++ name ++ " in " ++ module_ ++ ".")

        Just (Unparsed _) ->
            Err (module_ ++ " doesn't parse, so nothing in it can be renamed.")

        Nothing ->
            Err ("There's no module " ++ module_ ++ ".")


setName : String -> Int -> Names -> Names
setName newName id names =
    case Dict.get id names.byId of
        Just old ->
            { byId = Dict.insert id { old | name = newName } names.byId
            , ids = Dict.remove (key old) names.ids |> Dict.insert (key { old | name = newName }) id
            }

        Nothing ->
            names


currentName : Names -> Int -> String
currentName names id =
    Dict.get id names.byId |> Maybe.map .name |> Maybe.withDefault ""


isDeclaration : Kind -> Bool
isDeclaration kind =
    case kind of
        Constructor ->
            False

        Value ->
            True

        Port ->
            True

        Type ->
            True

        RecordType _ ->
            True


kindNamespace : Kind -> Namespace
kindNamespace kind =
    case kind of
        Value ->
            ValueName

        Port ->
            ValueName

        Constructor ->
            ValueName

        Type ->
            TypeName

        RecordType _ ->
            TypeName


{-| Why `newName` can't be the declaration's name, wherever it is used.
-}
nameProblem : Declared -> String -> String -> Maybe String
nameProblem declared name newName =
    let
        isType : Bool
        isType =
            kindNamespace declared.kind == TypeName

        wellFormed : Bool
        wellFormed =
            case String.uncons newName of
                Just ( first, rest ) ->
                    (if isType then
                        Char.isUpper first

                     else
                        Char.isLower first
                    )
                        && String.all (\c -> Char.isAlphaNum c || c == '_') rest

                Nothing ->
                    False
    in
    if newName == name then
        Just "That's its name already."

    else if declared.kind == Port then
        Just "Ports can't be renamed here: the host knows them by name."

    else if not wellFormed then
        Just
            (if isType then
                "A type's name is a capital letter, then letters, digits or _."

             else
                "A function's name is a small letter, then letters, digits or _."
            )

    else if List.member newName Code.Move.keywords then
        Just (newName ++ " is one of Elm's keywords.")

    else
        Nothing


{-| What the new name would clash with, in its module or one that uses it unqualified.
-}
clash : List Int -> Kind -> String -> String -> String -> SeqDict String Module -> Names -> Tree -> Maybe String
clash ids kind module_ name newName modules names source =
    let
        declares : Tree -> Bool
        declares tree =
            List.any
                (\declared ->
                    (currentName names declared.id == newName)
                        && (case kind of
                                -- A record alias's name is a constructor's too.
                                RecordType _ ->
                                    True

                                Type ->
                                    declared.kind == Type || isRecordType declared.kind

                                Value ->
                                    kindNamespace declared.kind == ValueName

                                Port ->
                                    kindNamespace declared.kind == ValueName

                                Constructor ->
                                    kindNamespace declared.kind == ValueName
                           )
                )
                tree.declared

        binds : Tree -> Bool
        binds tree =
            kindNamespace kind
                == ValueName
                && List.any (\item -> List.member newName (Rules.Ast.boundNames item)) tree.syntax.declarations

        usesUnqualified : Tree -> Bool
        usesUnqualified tree =
            List.any
                (\item ->
                    List.any
                        (\use ->
                            use.reference.qualifier == "" && Maybe.map (\id -> List.member id ids) use.info == Just True
                        )
                        (Rules.Ast.declarationNames item)
                )
                tree.syntax.declarations
    in
    if declares source then
        Just (module_ ++ " has a " ++ newName ++ " already.")

    else if binds source then
        Just
            ("Something in " ++ module_ ++ " is called " ++ newName ++ " already, which the new name would clash with.")

    else
        SeqDict.foldr
            (\userName other found ->
                case other of
                    Parsed tree ->
                        if
                            userName
                                /= module_
                                && List.any (\id -> Dict.member id tree.written) ids
                                && usesUnqualified tree
                                && (declares tree || binds tree)
                        then
                            Just
                                (userName
                                    ++ " has its own "
                                    ++ newName
                                    ++ " and uses "
                                    ++ name
                                    ++ " unqualified, so the new name would clash there."
                                )

                        else
                            found

                    Unparsed source_ ->
                        if mentions module_ name source_ then
                            Just
                                (userName
                                    ++ " uses "
                                    ++ module_
                                    ++ " but doesn't parse, so it can't be changed to match."
                                )

                        else
                            found
            )
            Nothing
            modules


isRecordType : Kind -> Bool
isRecordType kind =
    case kind of
        RecordType _ ->
            True

        Value ->
            False

        Port ->
            False

        Type ->
            False

        Constructor ->
            False


{-| Whether a module's text may use a declaration of another, for one that doesn't parse.
-}
mentions : String -> String -> String -> Bool
mentions module_ name source =
    String.contains name source && List.any (\import_ -> import_.module_ == module_) (Code.Index.imports source)
