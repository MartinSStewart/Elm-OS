module OnlyOwnUiIds exposing (rule)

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
import Elm.Syntax.Declaration as Declaration exposing (Declaration)
import Elm.Syntax.Expression as Expression exposing (Expression)
import Elm.Syntax.ModuleName exposing (ModuleName)
import Elm.Syntax.Node as Node exposing (Node(..))
import Elm.Syntax.Range exposing (Range)
import Elm.Syntax.Type
import Elm.Syntax.TypeAnnotation as TypeAnnotation
import Review.ModuleNameLookupTable as ModuleNameLookupTable exposing (ModuleNameLookupTable)
import Review.Rule as Rule exposing (Rule)
import Set exposing (Set)


{-| Takes the modules that make ids that aren't an app's, each with the variants it makes.
-}
rule : List { moduleName : String, variants : List String } -> Rule
rule systemIds =
    Rule.newProjectRuleSchema "OnlyOwnUiIds" initialProject
        |> Rule.withModuleVisitor
            (\schema ->
                schema
                    |> Rule.withDeclarationEnterVisitor (\node context -> ( [], declarationVisitor node context ))
                    |> Rule.withExpressionEnterVisitor (expressionVisitor systemIds)
            )
        |> Rule.withModuleContextUsingContextCreator
            { fromProjectToModule = fromProjectToModule
            , fromModuleToProject = fromModuleToProject
            , foldProjectContexts = foldProjectContexts
            }
        |> Rule.withContextFromImportedModules
        |> Rule.fromProjectRuleSchema


type alias ProjectContext =
    { -- The apps: UiId's variants that hold the ids of the app they are named after.
      apps : Set String

    -- The constructors of UiId.elm's other types (`UiId.CodeApp`), which aren't ids.
    , notIds : Set String

    -- The functions and values that make apps' ids, themselves or through what they use, with
    -- those apps.
    , makes : Dict ( ModuleName, String ) (Set String)
    }


type alias Context =
    { lookupTable : ModuleNameLookupTable
    , moduleName : ModuleName
    , project : ProjectContext

    -- The top level declaration being visited.
    , current : String

    -- This module's top level declarations, by name.
    , declarations : Dict String Uses
    }


{-| What a declaration uses: the apps it makes ids of, and the names it uses from its own
module.
-}
type alias Uses =
    { makes : Set String, names : Set String }


initialProject : ProjectContext
initialProject =
    { apps = Set.empty, notIds = Set.empty, makes = Dict.empty }


foldProjectContexts : ProjectContext -> ProjectContext -> ProjectContext
foldProjectContexts a b =
    { apps = Set.union a.apps b.apps
    , notIds = Set.union a.notIds b.notIds
    , makes = Dict.union a.makes b.makes
    }


fromProjectToModule : Rule.ContextCreator ProjectContext Context
fromProjectToModule =
    Rule.initContextCreator
        (\lookupTable moduleName project ->
            { lookupTable = lookupTable
            , moduleName = moduleName
            , project = project
            , current = ""
            , declarations = Dict.empty
            }
        )
        |> Rule.withModuleNameLookupTable
        |> Rule.withModuleName


fromModuleToProject : Rule.ContextCreator Context ProjectContext
fromModuleToProject =
    Rule.initContextCreator
        (\context ->
            { apps = context.project.apps
            , notIds = context.project.notIds

            -- Only this module's: a module that uses it can't use what it imports without
            -- importing that too.
            , makes =
                Dict.foldl
                    (\name uses soFar ->
                        if Set.isEmpty uses.makes then
                            soFar

                        else
                            Dict.insert ( context.moduleName, name ) uses.makes soFar
                    )
                    Dict.empty
                    (followNames context.declarations)
            }
        )


{-| Adds to each declaration what the ones it uses make, until there is nothing to add.
-}
followNames : Dict String Uses -> Dict String Uses
followNames declarations =
    let
        next : Dict String Uses
        next =
            Dict.map
                (\_ uses ->
                    { uses
                        | makes =
                            Set.foldl
                                (\name soFar ->
                                    case Dict.get name declarations of
                                        Just used ->
                                            Set.union used.makes soFar

                                        Nothing ->
                                            soFar
                                )
                                uses.makes
                                uses.names
                    }
                )
                declarations
    in
    if next == declarations then
        declarations

    else
        followNames next


{-| The module every id's type is in.
-}
uiIdModule : ModuleName
uiIdModule =
    [ "UiId" ]



-- VISITING


declarationVisitor : Node Declaration -> Context -> Context
declarationVisitor (Node _ declaration) context =
    case declaration of
        Declaration.FunctionDeclaration function ->
            { context | current = Node.value (Node.value function.declaration).name }

        Declaration.CustomTypeDeclaration customType ->
            if context.moduleName == uiIdModule then
                { context | project = addType customType context.project }

            else
                context

        Declaration.AliasDeclaration _ ->
            context

        Declaration.PortDeclaration _ ->
            context

        Declaration.InfixDeclaration _ ->
            context

        Declaration.Destructuring _ _ ->
            context


{-| Notes the variants of one of UiId.elm's types.
-}
addType : Elm.Syntax.Type.Type -> ProjectContext -> ProjectContext
addType customType project =
    let
        constructors : List Elm.Syntax.Type.ValueConstructor
        constructors =
            List.map Node.value customType.constructors
    in
    if Node.value customType.name == "UiId" then
        { project | apps = List.filter isApps constructors |> List.map constructorName |> Set.fromList }

    else
        { project | notIds = Set.union (Set.fromList (List.map constructorName constructors)) project.notIds }


constructorName : Elm.Syntax.Type.ValueConstructor -> String
constructorName constructor =
    Node.value constructor.name


{-| Whether a variant holds the ids of the app it is named after: `Paint Paint.Types.UiId`.
-}
isApps : Elm.Syntax.Type.ValueConstructor -> Bool
isApps constructor =
    case constructor.arguments of
        [ Node _ (TypeAnnotation.Typed (Node _ ( app :: _, "UiId" )) []) ] ->
            app == constructorName constructor

        _ ->
            False


expressionVisitor : List { moduleName : String, variants : List String } -> Node Expression -> Context -> ( List (Rule.Error {}), Context )
expressionVisitor systemIds (Node range expression) context =
    case expression of
        Expression.FunctionOrValue written name ->
            let
                moduleName : ModuleName
                moduleName =
                    -- Nothing is a name its module doesn't have, such as one that is only
                    -- there once tools/wire has written the codecs (`UiId.w3_decode_UiId`).
                    ModuleNameLookupTable.moduleNameAt context.lookupTable range |> Maybe.withDefault written
            in
            if moduleName == [] || moduleName == context.moduleName then
                ( [], addUses { makes = Set.empty, names = Set.singleton name } context )

            else if moduleName == uiIdModule then
                if Set.member name context.project.notIds then
                    ( [], context )

                else
                    useId systemIds range name context

            else
                case Dict.get ( moduleName, name ) context.project.makes of
                    Just apps ->
                        ( case Set.toList (Set.filter (\app -> not (isPartOf app context.moduleName)) apps) of
                            [] ->
                                []

                            others ->
                                [ indirectError range (String.join "." (moduleName ++ [ name ])) others ]
                        , addUses { makes = apps, names = Set.empty } context
                        )

                    Nothing ->
                        ( [], context )

        _ ->
            ( [], context )


addUses : Uses -> Context -> Context
addUses uses context =
    { context
        | declarations =
            Dict.update context.current
                (\maybe ->
                    case maybe of
                        Just soFar ->
                            Just { makes = Set.union uses.makes soFar.makes, names = Set.union uses.names soFar.names }

                        Nothing ->
                            Just uses
                )
                context.declarations
    }


{-| Whether a module is an app's: `Paint` and `Paint.Canvas` are Paint's.
-}
isPartOf : String -> ModuleName -> Bool
isPartOf app moduleName =
    List.head moduleName == Just app


{-| A use of one of UiId's variants, or of anything else UiId.elm has that can make one.
-}
useId : List { moduleName : String, variants : List String } -> Range -> String -> Context -> ( List (Rule.Error {}), Context )
useId systemIds range name context =
    if Set.member name context.project.apps then
        ( if isPartOf name context.moduleName then
            []

          else
            [ Rule.error
                { message = "`UiId." ++ name ++ "` makes an id of the " ++ name ++ " app, which only its own modules can do"
                , details =
                    [ "An element with another app's id acts as that app's element: a click on it does what a click in the other app does."
                    , "Use this app's own ids, or take the id as an argument."
                    ]
                }
                range
            ]
        , addUses { makes = Set.singleton name, names = Set.empty } context
        )

    else
        let
            makers : List ModuleName
            makers =
                List.filter (\{ variants } -> List.member name variants) systemIds
                    |> List.map (\maker -> String.split "." maker.moduleName)
        in
        ( if List.member context.moduleName makers then
            []

          else
            [ Rule.error
                { message = "`UiId." ++ name ++ "` isn't one of this module's own ids"
                , details =
                    [ "It is the system's, and an element with it acts as the system's element, wherever it is shown."
                    , "Use this app's own ids, or take the id as an argument. A part of the system that needs it is added to OnlyOwnUiIds in elm/review/src/ReviewConfig.elm."
                    ]
                }
                range
            ]
        , -- One that an app's module makes (DebugInfo's volume buttons) is that app's.
          addUses
            { makes = Set.intersect context.project.apps (Set.fromList (List.filterMap List.head makers))
            , names = Set.empty
            }
            context
        )


indirectError : Range -> String -> List String -> Rule.Error {}
indirectError range function apps =
    Rule.error
        { message = "`" ++ function ++ "` makes ids of another app (" ++ String.join ", " apps ++ "), which only its own modules can do"
        , details =
            [ "It uses that app's variant of UiId, itself or through a function it uses, so what it gives can act as that app's elements."
            , "Use this app's own ids, or have the function take the id as an argument."
            ]
        }
        range
