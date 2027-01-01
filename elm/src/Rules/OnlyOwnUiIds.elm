module Rules.OnlyOwnUiIds exposing (Collected, SystemIds, Use, rule)

{-| Reports a module making a `UiId` that isn't its own, so that an app can't show another
app's button, or the system's, as if it were its own.

An app's ids are the variant of `UiId` named after it (`UiId.Paint` for `Paint.elm` and
`Paint/*.elm`). The variants that aren't an app's (`UiId.PowerOffButton`) can only be made
by the modules the rule is given.

    -- reported in Paint.elm
    UiId.Code Code.Types.CommitButton
    UiId.Code
    UiId.PowerOffButton
    Network.uiId Network.Types.PasswordInput

    -- fine in Paint.elm
    UiId.Paint Paint.Types.Canvas
    \id -> Ui.button { id = id, pad = pad } (Ui.text "Any id it is given")
    case uiState.focus of
        Just (UiId.Code _) -> ...

The last reported one makes the id through another module: a function or value that makes an
app's ids, itself or through what it uses, can only be used by that app.

A new module is checked without being added here: it has no ids of its own unless `UiId`
has a variant named after it.

-}

import Dict exposing (Dict)
import Rules.Ast
import Rules.Rule
import Set exposing (Set)
import TypeCheck.Packages


{-| A module that makes ids that aren't an app's, with the variants it makes.
-}
type alias SystemIds =
    { moduleName : String, variants : List String }


{-| What a declaration uses. `apps`, for the type `UiId`: its variants that hold the ids of the app
they are named after.
-}
type alias Collected =
    { apps : List String, uses : List Use }


{-| A top level value of Elm OS's used (not a package's). `isId` is for a constructor of `UiId`, or anything else of UiId.elm
that could make one: everything but the constructors of its other types (`UiId.CodeApp`).
-}
type alias Use =
    { moduleName : String, name : String, isId : Bool, region : Rules.Ast.Region }


rule : List SystemIds -> Rules.Rule.Rule () Collected Rules.Ast.Region Rules.Ast.Typed
rule systemIds =
    { name = "OnlyOwnUiIds", collectHeader = \_ -> (), collectDeclaration = collect, check = check systemIds }


{-| The module every id's type is in, and the type's name.
-}
uiId : String
uiId =
    "UiId"



-- COLLECTING


collect : String -> Rules.Ast.Declaration Rules.Ast.Region Rules.Ast.Typed -> Collected
collect moduleName declaration =
    { apps =
        if moduleName == uiId then
            appsOf declaration

        else
            []
    , uses = List.filterMap toUse (Rules.Ast.declarationNames declaration)
    }


{-| The variants that hold the ids of the app they are named after: `Paint Paint.Types.UiId`.
-}
appsOf : Rules.Ast.Declaration Rules.Ast.Region Rules.Ast.Typed -> List String
appsOf declaration =
    case declaration of
        Rules.Ast.CustomTypeDeclaration data ->
            if data.name == uiId then
                List.filter isApps data.constructors |> List.map .name

            else
                []

        Rules.Ast.ValueDeclaration _ ->
            []

        Rules.Ast.AliasDeclaration _ ->
            []

        Rules.Ast.PortDeclaration _ ->
            []

        Rules.Ast.UnparsedDeclaration _ ->
            []


isApps : Rules.Ast.ConstructorDeclaration Rules.Ast.Region Rules.Ast.Typed -> Bool
isApps constructor =
    case constructor.arguments of
        [ Rules.Ast.Annotation { info, node } ] ->
            case ( info.origin, node ) of
                ( Rules.Ast.DefinedIn home, Rules.Ast.NamedType _ { name } [] ) ->
                    name == uiId && isPartOf constructor.name home

                _ ->
                    False

        _ ->
            False


toUse : Rules.Ast.NameUse Rules.Ast.Region Rules.Ast.Typed -> Maybe Use
toUse { region, info, kind, reference } =
    case kind of
        Rules.Ast.ValueUse ->
            case info.origin of
                Rules.Ast.Local ->
                    Nothing

                Rules.Ast.DefinedIn home ->
                    if Dict.member home TypeCheck.Packages.interfaces then
                        -- A package can't make an id.
                        Nothing

                    else
                        Just { moduleName = home, name = reference.name, isId = home == uiId, region = region }

                Rules.Ast.ConstructorOf { moduleName, typeName } ->
                    if moduleName == uiId && typeName == uiId then
                        Just { moduleName = uiId, name = reference.name, isId = True, region = region }

                    else
                        -- Makes no id by itself.
                        Nothing

        Rules.Ast.PatternUse ->
            Nothing

        Rules.Ast.TypeUse ->
            Nothing



-- CHECKING


type alias Value =
    ( String, String )


type alias Module =
    Rules.Rule.Collected () Collected


check : List SystemIds -> List ( String, Module ) -> List (Rules.Rule.Found region info)
check systemIds all =
    let
        apps : Set String
        apps =
            List.concatMap (\( _, { declarations } ) -> declarations) all
                |> List.concatMap (\( _, collected ) -> collected.apps)
                |> Set.fromList

        makes : Dict Value (Set String)
        makes =
            whatEachMakes systemIds apps all
    in
    List.concatMap
        (\( moduleName, { declarations } ) ->
            List.concatMap
                (\( declaration, { uses } ) ->
                    List.filterMap (useError systemIds apps makes moduleName) uses
                        |> List.map
                            (\error ->
                                { moduleName = moduleName
                                , declaration = Just declaration
                                , error = error
                                , fix = Nothing
                                }
                            )
                )
                declarations
        )
        all


{-| The top level values that make apps' ids, themselves or through what they use, with those
apps.
-}
whatEachMakes : List SystemIds -> Set String -> List ( String, Module ) -> Dict Value (Set String)
whatEachMakes systemIds apps all =
    let
        eachUse : (Value -> Use -> soFar -> soFar) -> soFar -> soFar
        eachUse add start =
            List.foldl
                (\( moduleName, { declarations } ) inModules ->
                    List.foldl
                        (\( name, { uses } ) inDeclarations ->
                            List.foldl (add ( moduleName, name )) inDeclarations uses
                        )
                        inModules
                        declarations
                )
                start
                all

        usedBy : Dict Value (List Value)
        usedBy =
            eachUse
                (\user use soFar ->
                    Dict.update ( use.moduleName, use.name )
                        (\users -> Just (user :: Maybe.withDefault [] users))
                        soFar
                )
                Dict.empty

        direct : List ( Value, String )
        direct =
            eachUse
                (\(( moduleName, _ ) as user) use soFar ->
                    if use.isId && moduleName /= uiId then
                        List.map (Tuple.pair user) (appsMadeBy systemIds apps use.name) ++ soFar

                    else
                        soFar
                )
                []
    in
    spread 1000000 usedBy direct Dict.empty


{-| The apps whose ids a variant of `UiId` is. One that isn't an app's, but that an app's module
makes (SystemInfo's volume buttons), is that app's.
-}
appsMadeBy : List SystemIds -> Set String -> String -> List String
appsMadeBy systemIds apps variant =
    if Set.member variant apps then
        [ variant ]

    else
        List.filter (\{ variants } -> List.member variant variants) systemIds
            |> List.filterMap (\{ moduleName } -> List.head (String.split "." moduleName))
            |> List.filter (\app -> Set.member app apps)


{-| Adds each app in `left` to the value it is with, and to everything that uses that value.
-}
spread : Int -> Dict Value (List Value) -> List ( Value, String ) -> Dict Value (Set String) -> Dict Value (Set String)
spread stepsLeft usedBy left makes =
    if stepsLeft <= 0 then
        makes

    else
        case left of
            [] ->
                makes

            ( value, app ) :: rest ->
                let
                    soFar : Set String
                    soFar =
                        Dict.get value makes |> Maybe.withDefault Set.empty
                in
                if Set.member app soFar then
                    spread (stepsLeft - 1) usedBy rest makes

                else
                    spread (stepsLeft - 1)
                        usedBy
                        (List.foldl
                            (\user more -> ( user, app ) :: more)
                            rest
                            (Dict.get value usedBy |> Maybe.withDefault [])
                        )
                        (Dict.insert value (Set.insert app soFar) makes)


{-| Whether a module is an app's: `Paint` and `Paint.Canvas` are Paint's.
-}
isPartOf : String -> String -> Bool
isPartOf app moduleName =
    moduleName == app || String.startsWith (app ++ ".") moduleName


useError :
    List SystemIds
    -> Set String
    -> Dict Value (Set String)
    -> String
    -> Use
    -> Maybe Rules.Rule.Error
useError systemIds apps makes moduleName use =
    if use.moduleName == moduleName then
        Nothing

    else if use.isId then
        if Set.member use.name apps then
            if isPartOf use.name moduleName then
                Nothing

            else
                Just
                    { region = use.region
                    , message =
                        "`UiId."
                            ++ use.name
                            ++ "` makes an id of the "
                            ++ use.name
                            ++ " app, which only its own modules can do"
                    , details =
                        [ "An element with another app's id acts as that app's element: a click on it does what a click in the other app does."
                        , "Use this app's own ids, or take the id as an argument."
                        ]
                    }

        else if
            List.any
                (\maker -> maker.moduleName == moduleName && List.member use.name maker.variants)
                systemIds
        then
            Nothing

        else
            Just
                { region = use.region
                , message = "`UiId." ++ use.name ++ "` isn't one of this module's own ids"
                , details =
                    [ "It is the system's, and an element with it acts as the system's element, wherever it is shown."
                    , "Use this app's own ids, or take the id as an argument. A part of the system that needs it is added to OnlyOwnUiIds in elm/src/Rules/Config.elm."
                    ]
                }

    else
        case
            Dict.get ( use.moduleName, use.name ) makes
                |> Maybe.withDefault Set.empty
                |> Set.filter (\app -> not (isPartOf app moduleName))
                |> Set.toList
        of
            [] ->
                Nothing

            others ->
                Just
                    { region = use.region
                    , message =
                        "`"
                            ++ use.moduleName
                            ++ "."
                            ++ use.name
                            ++ "` makes ids of another app ("
                            ++ String.join ", " others
                            ++ "), which only its own modules can do"
                    , details =
                        [ "It uses that app's variant of UiId, itself or through a function it uses, so what it gives can act as that app's elements."
                        , "Use this app's own ids, or have the function take the id as an argument."
                        ]
                    }
