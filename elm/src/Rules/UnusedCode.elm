module Rules.UnusedCode exposing (FromDeclaration, Header, rule)

{-| Reports what a module gives a name and doesn't use: imports, top level values and types it
doesn't expose, definitions in a `let`, arguments and names in patterns. Also patterns that say
nothing, such as `( _, _ )`.

A function that only calls itself is unused, and so is an argument that is only passed on in such
a call. Rules.UnusedExports has what modules expose.

In Elm a name can't be given again where it is in scope, so a name has one meaning in each place.

-}

import Dict exposing (Dict)
import Rules.Ast
import Rules.Rule
import Set exposing (Set)


{-| `names` are those that uses of an import start with: `Dict`, or its alias. An import that
exposes everything or an operator has none, as it can't be told whether that is used.
-}
type alias Header =
    { exposesAll : Bool
    , exposes : List String
    , imports : List { region : Rules.Ast.Region, moduleName : String, names : List String }
    }


{-| The top level name a declaration gives is `region`, and a custom type gives `constructors` too.
`values` are the names it uses without a module, in expressions and patterns, but its own;
`types` those of types, and `modules` the ones names are written with.
-}
type alias FromDeclaration =
    { region : Maybe Rules.Ast.Region
    , constructors : List String
    , values : List String
    , types : List String
    , modules : List String
    , problems : List Problem
    }


type alias Problem =
    { region : Rules.Ast.Region, name : String, kind : Kind }


type Kind
    = UnusedDefinition
    | UnusedArgument
    | OnlyPassedOn
    | UnusedInPattern
    | SaysNothing


rule : Rules.Rule.Rule Header FromDeclaration Rules.Ast.Region ()
rule =
    { name = "UnusedCode"
    , collectHeader = collectHeader
    , collectDeclaration = \_ declaration -> collectDeclaration declaration
    , check = List.concatMap check
    }



-- COLLECTING


collectHeader : Rules.Ast.Header Rules.Ast.Region -> Header
collectHeader header =
    { exposesAll = header.exposesAll /= Nothing
    , exposes = List.map (\{ exposed } -> exposedName exposed) header.exposes
    , imports =
        List.filterMap
            (\import_ ->
                case import_.exposing_ of
                    Rules.Ast.ExposingAll ->
                        Nothing

                    Rules.Ast.ExposingOnly _ exposed ->
                        if List.any exposesHidden exposed then
                            Nothing

                        else
                            Just
                                { region = import_.region
                                , moduleName = import_.moduleName
                                , names =
                                    Maybe.withDefault import_.moduleName import_.alias_
                                        :: List.map exposedName exposed
                                }
            )
            header.imports
    }


exposedName : Rules.Ast.Exposed -> String
exposedName exposed =
    case exposed of
        Rules.Ast.ExposedValue name ->
            name

        Rules.Ast.ExposedType name ->
            name

        Rules.Ast.ExposedTypeWithVariants name ->
            name

        Rules.Ast.ExposedOperator name ->
            name


{-| Whether uses of what is exposed can have other names than it, but for the constructor of a
type that is named like it.
-}
exposesHidden : Rules.Ast.Exposed -> Bool
exposesHidden exposed =
    case exposed of
        Rules.Ast.ExposedValue _ ->
            False

        Rules.Ast.ExposedType _ ->
            False

        Rules.Ast.ExposedTypeWithVariants _ ->
            True

        Rules.Ast.ExposedOperator _ ->
            True


collectDeclaration : Rules.Ast.Declaration Rules.Ast.Region () -> FromDeclaration
collectDeclaration declaration =
    let
        ownName : String
        ownName =
            Rules.Ast.declarationName declaration

        names : List (Rules.Ast.NameUse Rules.Ast.Region ())
        names =
            Rules.Ast.declarationNames declaration

        unqualified : Bool -> List String
        unqualified ofTypes =
            List.filterMap
                (\{ kind, reference } ->
                    if
                        reference.qualifier
                            == ""
                            && (kind == Rules.Ast.TypeUse)
                            == ofTypes
                            && reference.name
                            /= ownName
                    then
                        Just reference.name

                    else
                        Nothing
                )
                names
                |> Set.fromList
                |> Set.toList

        found : { constructors : List String, region : Maybe Rules.Ast.Region, problems : List Problem }
        found =
            case declaration of
                Rules.Ast.ValueDeclaration { definition } ->
                    { constructors = [], region = Just definition.region, problems = inDefinition definition }

                Rules.Ast.CustomTypeDeclaration data ->
                    { constructors = List.map .name data.constructors, region = Just data.region, problems = [] }

                Rules.Ast.AliasDeclaration data ->
                    { constructors = [], region = Just data.region, problems = [] }

                Rules.Ast.PortDeclaration data ->
                    { constructors = [], region = Just data.region, problems = [] }

                Rules.Ast.UnparsedDeclaration _ ->
                    { constructors = [], region = Nothing, problems = [] }
    in
    { region = found.region
    , constructors = found.constructors
    , values = unqualified False
    , types = unqualified True
    , modules =
        List.map (\{ reference } -> reference.qualifier) names
            |> Set.fromList
            |> Set.remove ""
            |> Set.toList
    , problems = found.problems
    }



-- INSIDE A DECLARATION


{-| The names used so far that are still in scope, and the problems.
-}
type alias Walk =
    { used : Set String, problems : List Problem }


inDefinition : Rules.Ast.Definition Rules.Ast.Region () -> List Problem
inDefinition definition =
    (walkFunction Dict.empty definition { used = Set.empty, problems = [] }).problems


{-| The arguments of each function around the code: the name of each that has one.
-}
type alias Functions =
    Dict String (List (Maybe String))


{-| SkipHaltCheck: it goes into the parts of a definition.
-}
walkFunction : Functions -> Rules.Ast.Definition Rules.Ast.Region () -> Walk -> Walk
walkFunction functions definition walk =
    let
        after : Walk
        after =
            walkExpr
                (Dict.insert definition.name (List.map variableName definition.arguments) functions)
                definition.body
                walk
    in
    leave
        (\bind ->
            if bind.kind == Rules.Ast.VariableBind && passesOn definition bind.name then
                OnlyPassedOn

            else
                UnusedArgument
        )
        definition.arguments
        { after
            | used =
                -- Its own calls of itself don't count.
                if Set.member definition.name walk.used then
                    after.used

                else
                    Set.remove definition.name after.used
            , problems = List.concatMap saysNothing definition.arguments ++ after.problems
        }


{-| Whether a function's argument is used at all.
-}
passesOn : Rules.Ast.Definition Rules.Ast.Region () -> String -> Bool
passesOn definition argument =
    List.any
        (\(Rules.Ast.Expr { node }) ->
            case node of
                Rules.Ast.Name { qualifier, name } ->
                    qualifier == "" && name == argument

                _ ->
                    False
        )
        (Rules.Ast.expressionsIn definition.body)


variableName : Rules.Ast.Pattern region info -> Maybe String
variableName (Rules.Ast.Pattern { node }) =
    case node of
        Rules.Ast.VariablePattern name ->
            Just name

        _ ->
            Nothing


{-| Where the names `patterns` give go out of scope: reports those that weren't used.
-}
leave :
    ({ name : String, region : Rules.Ast.Region, kind : Rules.Ast.BindKind } -> Kind)
    -> List (Rules.Ast.Pattern Rules.Ast.Region ())
    -> Walk
    -> Walk
leave toKind patterns walk =
    let
        binds : List { name : String, region : Rules.Ast.Region, kind : Rules.Ast.BindKind }
        binds =
            List.concatMap Rules.Ast.patternBinds patterns
    in
    { used = List.foldl (\bind used -> Set.remove bind.name used) walk.used binds
    , problems =
        List.filterMap
            (\bind ->
                if Set.member bind.name walk.used then
                    Nothing

                else
                    Just { region = bind.region, name = bind.name, kind = toKind bind }
            )
            binds
            ++ walk.problems
    }


{-| SkipHaltCheck: it goes into the parts of an expression (Rules.Ast.children).
-}
walkExpr : Functions -> Rules.Ast.Expr Rules.Ast.Region () -> Walk -> Walk
walkExpr functions ((Rules.Ast.Expr data) as whole) walk =
    case data.node of
        Rules.Ast.Name { qualifier, name } ->
            if qualifier == "" then
                { walk | used = Set.insert name walk.used }

            else
                walk

        Rules.Ast.Lambda _ arguments body ->
            leave (\_ -> UnusedArgument)
                arguments
                (walkExpr functions body { walk | problems = List.concatMap saysNothing arguments ++ walk.problems })

        Rules.Ast.Call _ ((Rules.Ast.Expr function) as functionExpr) arguments ->
            let
                passedOn : List (Maybe String)
                passedOn =
                    case function.node of
                        Rules.Ast.Name { qualifier, name } ->
                            if qualifier == "" then
                                Dict.get name functions |> Maybe.withDefault []

                            else
                                []

                        _ ->
                            []
            in
            List.map2 Tuple.pair arguments (passedOn ++ List.repeat (List.length arguments) Nothing)
                |> List.foldl
                    (\( argument, own ) soFar ->
                        if own /= Nothing && own == nameOf argument then
                            soFar

                        else
                            walkExpr functions argument soFar
                    )
                    (walkExpr functions functionExpr walk)

        Rules.Ast.Case _ subject branches ->
            List.foldl
                (\branch soFar ->
                    leave (\_ -> UnusedInPattern)
                        [ branch.pattern ]
                        (walkExpr functions
                            branch.body
                            { soFar | problems = saysNothingInCase branch.pattern ++ soFar.problems }
                        )
                )
                (walkExpr functions subject walk)
                branches

        Rules.Ast.Let definitions body ->
            walkLet functions definitions (walkExpr functions body walk)

        _ ->
            List.foldl (walkExpr functions) walk (Rules.Ast.children whole)


nameOf : Rules.Ast.Expr region info -> Maybe String
nameOf (Rules.Ast.Expr { node }) =
    case node of
        Rules.Ast.Name { qualifier, name } ->
            if qualifier == "" then
                Just name

            else
                Nothing

        _ ->
            Nothing


{-| SkipHaltCheck: it goes into the parts of a `let`, whose body was walked before.
-}
walkLet : Functions -> List (Rules.Ast.LetDefinition Rules.Ast.Region ()) -> Walk -> Walk
walkLet functions definitions walk =
    let
        walked : Walk
        walked =
            List.foldl
                (\letDefinition soFar ->
                    case letDefinition of
                        Rules.Ast.LetDefinition { definition } ->
                            walkFunction functions definition soFar

                        Rules.Ast.LetDestructuring { pattern, body } ->
                            walkExpr functions body { soFar | problems = saysNothing pattern ++ soFar.problems }

                        Rules.Ast.UnparsedLet _ ->
                            soFar
                )
                walk
                definitions
    in
    List.foldl
        (\letDefinition soFar ->
            case letDefinition of
                Rules.Ast.LetDefinition { definition } ->
                    { used = Set.remove definition.name soFar.used
                    , problems =
                        if Set.member definition.name soFar.used then
                            soFar.problems

                        else
                            { region = definition.region, name = definition.name, kind = UnusedDefinition }
                                :: soFar.problems
                    }

                Rules.Ast.LetDestructuring { pattern } ->
                    leave (\_ -> UnusedInPattern) [ pattern ] soFar

                Rules.Ast.UnparsedLet _ ->
                    soFar
        )
        walked
        definitions


{-| An argument, or what a `let` takes apart, that gives no name could be `_`.
-}
saysNothing : Rules.Ast.Pattern Rules.Ast.Region () -> List Problem
saysNothing ((Rules.Ast.Pattern data) as pattern) =
    case data.node of
        Rules.Ast.AnythingPattern ->
            []

        Rules.Ast.UnitPattern _ ->
            []

        Rules.Ast.UnparsedPattern _ ->
            []

        -- `Server` as the only variant so far: this stops compiling when there is another.
        Rules.Ast.ConstructorPattern _ [] ->
            []

        _ ->
            if List.isEmpty (Rules.Ast.patternBinds pattern) then
                [ { region = data.region, name = "", kind = SaysNothing } ]

            else
                saysNothingInCase pattern


{-| In a `case` a constructor without names says something, but `( _, _ )` doesn't.
-}
saysNothingInCase : Rules.Ast.Pattern Rules.Ast.Region () -> List Problem
saysNothingInCase (Rules.Ast.Pattern data) =
    case data.node of
        Rules.Ast.TuplePattern first second rest ->
            if List.all isAnything (first :: second :: rest) then
                [ { region = data.region, name = "", kind = SaysNothing } ]

            else
                List.concatMap saysNothingInCase (first :: second :: rest)

        Rules.Ast.ConstructorPattern _ arguments ->
            List.concatMap saysNothingInCase arguments

        Rules.Ast.ConsPattern first rest ->
            saysNothingInCase first ++ saysNothingInCase rest

        Rules.Ast.ListPattern items _ ->
            List.concatMap saysNothingInCase items

        Rules.Ast.AsPattern inner _ ->
            if isAnything inner then
                [ { region = data.region, name = "", kind = SaysNothing } ]

            else
                saysNothingInCase inner

        _ ->
            []


isAnything : Rules.Ast.Pattern region info -> Bool
isAnything (Rules.Ast.Pattern { node }) =
    case node of
        Rules.Ast.AnythingPattern ->
            True

        _ ->
            False



-- CHECKING


check : ( String, Rules.Rule.Collected Header FromDeclaration ) -> List (Rules.Rule.Found Rules.Ast.Region ())
check ( moduleName, { header, declarations } ) =
    let
        used : (FromDeclaration -> List String) -> Dict String (Set String)
        used get =
            List.foldl
                (\( by, declaration ) soFar ->
                    List.foldl
                        (\name -> Dict.update name (\users -> Just (Set.insert by (Maybe.withDefault Set.empty users))))
                        soFar
                        (get declaration)
                )
                Dict.empty
                declarations

        values : Dict String (Set String)
        values =
            used .values

        types : Dict String (Set String)
        types =
            used .types

        modules : Dict String (Set String)
        modules =
            used .modules

        exposed : Set String
        exposed =
            Set.fromList header.exposes

        isUsed : String -> FromDeclaration -> Bool
        isUsed name declaration =
            Dict.member name values
                || Dict.member name types
                || List.any (\constructor -> Dict.member constructor values) declaration.constructors

        inHeader : List (Rules.Rule.Found Rules.Ast.Region ())
        inHeader =
            List.filterMap
                (\import_ ->
                    if
                        List.any
                            (\name -> Dict.member name modules || Dict.member name values || Dict.member name types)
                            import_.names
                    then
                        Nothing

                    else
                        Just
                            { moduleName = moduleName
                            , declaration = Nothing
                            , error =
                                { region = import_.region
                                , message = "`" ++ import_.moduleName ++ "` is imported but not used"
                                , details = []
                                }
                            , fix = Just (Rules.Rule.FixModule (withoutImport import_.moduleName))
                            }
                )
                header.imports
    in
    inHeader
        ++ List.concatMap
            (\( name, declaration ) ->
                (case declaration.region of
                    Just region ->
                        if
                            header.exposesAll
                                || Set.member name exposed
                                || name
                                == "main"
                                || isUsed name declaration
                        then
                            []

                        else
                            [ { moduleName = moduleName
                              , declaration = Just name
                              , error =
                                    { region = region
                                    , message = "`" ++ name ++ "` isn't used"
                                    , details = [ "Remove it, or expose it if another module is to use it." ]
                                    }
                              , fix = Nothing
                              }
                            ]

                    Nothing ->
                        []
                )
                    ++ List.map (toFound moduleName name) declaration.problems
            )
            declarations


withoutImport : String -> Rules.Ast.Module Rules.Ast.Region () -> Rules.Ast.NewModule
withoutImport moduleName module_ =
    let
        same : Rules.Ast.NewModule
        same =
            Rules.Ast.uncheckModule module_
    in
    { same | imports = List.filter (\import_ -> import_.moduleName /= moduleName) same.imports }


toFound : String -> String -> Problem -> Rules.Rule.Found Rules.Ast.Region ()
toFound moduleName declaration problem =
    let
        ( message, details ) =
            case problem.kind of
                UnusedDefinition ->
                    ( "`" ++ problem.name ++ "` isn't used", [ "Remove it." ] )

                UnusedArgument ->
                    ( "The argument `" ++ problem.name ++ "` isn't used"
                    , [ "Remove it, or write `_` if the function has to take it." ]
                    )

                OnlyPassedOn ->
                    ( "The argument `" ++ problem.name ++ "` is only passed on when the function calls itself"
                    , [ "Nothing reads it. Remove it." ]
                    )

                UnusedInPattern ->
                    ( "`" ++ problem.name ++ "` isn't used"
                    , [ "Write `_` in its place, or leave it out if it is a record's field or after `as`." ]
                    )

                SaysNothing ->
                    ( "This pattern gives nothing a name", [ "Write `_`, or the name alone." ] )
    in
    { moduleName = moduleName
    , declaration = Just declaration
    , error = { region = problem.region, message = message, details = details }
    , fix = Nothing
    }
