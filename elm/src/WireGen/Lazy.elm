module WireGen.Lazy exposing (TypeText, rewrite)

{-| The code generator for `Ui.lazy`, run on the source files before the codecs are
written (Generate.elm).

In elm/src, `Ui.lazy3 lazyCache f a b c` just calls `f a b c`. Here each such call
becomes a call to a function added to the end of its module, which builds `f a b c`
only when last frame's element (in `lazyCache`) had a different key:

    Ui.lazy3 lazyCache postView width index post

    -- becomes

    w3_lazy_HackerNews_PostView_742_46 lazyCache postView width index post

    w3_lazy_HackerNews_PostView_742_46 w3_cache _ w3_a1 w3_a2 w3_a3 =
        Ui.lazyKeyed w3_cache (UiId.Lazy (UiId.HackerNews_PostView_742_46 w3_a1 w3_a2 w3_a3)) (\() -> postView w3_a1 w3_a2 w3_a3)

The key is a variant of the one `LazyKey` type (in UiId.elm), which this replaces with
a variant for each call in any module (named after the module, the function, and the
line and column of the call), holding its arguments, plus `Restored`, what a saved
key comes back as (see Generate.elm: a key is never really saved, so changing the
arguments never needs a migration). The same module's UiId has one variant `Lazy
LazyKey` for them, written by hand, which is all its pattern matches ever see.

So `f` must be a function defined at the top level of this or an imported project module, with a type
annotation. The arguments of type `Ui.LazyCache _` are left out of the key; the others'
types are written fully qualified in UiId.elm, which imports their modules, so those
modules can't import UiId: an app keeps such types in `<App>/Types.elm`. Generate.elm
checks that they hold no functions (`==` would crash on them).

Only the `Ui.lazy...` name is replaced in a call, so the rest of it, and the line
numbers of everything after it, stay as they were. In UiId.elm the new `LazyKey` is
written where the old variants were, followed by as many line breaks as they spanned,
but the imports it needs are added as lines of their own.

-}

import Dict exposing (Dict)
import Set exposing (Set)
import WireGen.Syntax as Syntax exposing (Declaration(..), Exposing(..), Expression(..), File, Import, LetDeclaration(..), Location, Node(..), Range, TopLevelExpose(..), TypeAnnotation(..))


type alias SourceFile =
    { path : String, source : String }


{-| A call of `Ui.lazy...`, or a mention of it that isn't one.
-}
type alias Use =
    { range : Range
    , arity : Int

    -- The cache and the function, if it was called with them.
    , cache : Maybe (Node Expression)
    , function : Maybe (Node Expression)

    -- What the call passes the function.
    , arguments : List (Node Expression)
    }


type alias Edit =
    { range : Range, text : String }


{-| What Lazy needs from Generate.elm: the text of a type that the module `caller`
writes as `annotation`, as the module with the `LazyKey` writes it (`qualifier`
gives what it calls each module), and the modules it names; or why it can't be a key.
-}
type alias TypeText =
    { caller : String, qualifier : String -> String }
    -> Node TypeAnnotation
    -> Result String { text : String, modules : List String }


{-| The files `rewrite` changed: every module that calls `Ui.lazy...`, and the one
with the `LazyKey` type.
-}
rewrite : TypeText -> List ( SourceFile, File ) -> Result (List String) (List SourceFile)
rewrite typeText files =
    let
        callers =
            files
                |> List.filter (\( sourceFile, _ ) -> String.contains "lazy" sourceFile.source)
                |> List.filterMap
                    (\( sourceFile, file ) ->
                        let
                            ui =
                                uiNames file
                        in
                        case List.concatMap (declarationUses ui) file.declarations of
                            [] ->
                                Nothing

                            uses ->
                                Just { sourceFile = sourceFile, file = file, ui = ui, uses = uses }
                    )

        -- Not the frozen copies of UiId (Evergreen.V<n>.UiId, see Freeze.elm), whose
        -- `LazyKey` is never filled in.
        keyModules =
            List.filter
                (\( _, file ) -> lazyKeyType file /= Nothing && not (String.startsWith "Evergreen." (moduleName file)))
                files
    in
    if List.isEmpty callers then
        Ok []

    else
        case keyModules of
            [ ( keySource, keyFile ) ] ->
                rewriteAll typeText files ( keySource, keyFile ) callers

            [] ->
                Err
                    [ "Ui.lazy is called, so some module (UiId.elm) needs a `type LazyKey = LazyKey Never`, which the code generator fills in, and a variant `Lazy LazyKey` in its UiId type" ]

            several ->
                Err
                    [ "only one module can have a `type LazyKey`, but these do: "
                        ++ String.join ", " (List.map (\( s, _ ) -> s.path) several)
                    ]


type alias Caller =
    { sourceFile : SourceFile, file : File, ui : UiNames, uses : List Use }


moduleName : File -> String
moduleName file =
    String.join "." (Syntax.moduleName (Syntax.value file.moduleDefinition))


lazyKeyType : File -> Maybe Syntax.Type
lazyKeyType file =
    List.filterMap
        (\decl ->
            case Syntax.value decl of
                CustomTypeDeclaration t ->
                    if Syntax.value t.name == "LazyKey" then
                        Just t

                    else
                        Nothing

                _ ->
                    Nothing
        )
        file.declarations
        |> List.head


{-| The variant (of the module's custom type) that holds a `LazyKey`.
-}
lazyVariant : File -> Maybe String
lazyVariant file =
    List.concatMap
        (\decl ->
            case Syntax.value decl of
                CustomTypeDeclaration t ->
                    List.filterMap
                        (\(Node _ c) ->
                            case List.map Syntax.value c.arguments of
                                [ Typed (Node _ ( [], "LazyKey" )) [] ] ->
                                    Just (Syntax.value c.name)

                                _ ->
                                    Nothing
                        )
                        t.constructors

                _ ->
                    []
        )
        file.declarations
        |> List.head


{-| What `file` calls the module `name`, or Nothing if it doesn't import it.
-}
importedAs : File -> String -> Maybe String
importedAs file name =
    file.imports
        |> List.map Syntax.value
        |> List.filter (\i -> String.join "." (Syntax.value i.moduleName) == name)
        |> List.head
        |> Maybe.map (\i -> Maybe.map (Syntax.value >> String.join ".") i.moduleAlias |> Maybe.withDefault name)


{-| How `from` imports `to`: the modules on the shortest way there, both included.
-}
importPath : Dict String (List String) -> String -> String -> List String
importPath graph from to =
    let
        -- Breadth first, each path kept last module first.
        go queue seen =
            case queue of
                [] ->
                    [ from, to ]

                path :: rest ->
                    case path of
                        [] ->
                            go rest seen

                        last :: _ ->
                            if last == to then
                                List.reverse path

                            else
                                let
                                    next =
                                        Dict.get last graph
                                            |> Maybe.withDefault []
                                            |> List.filter (\m -> not (Set.member m seen))
                                in
                                go (rest ++ List.map (\m -> m :: path) next) (Set.union seen (Set.fromList next))
    in
    go [ [ from ] ] (Set.singleton from)


{-| The text of `source` in `range` (WireGen.Syntax counts rows and columns from 1).
-}
sourceAt : String -> Range -> String
sourceAt source range =
    String.lines source
        |> List.drop (range.start.row - 1)
        |> List.take (range.end.row - range.start.row + 1)
        |> List.indexedMap
            (\i line ->
                let
                    end =
                        if i == range.end.row - range.start.row then
                            range.end.column - 1

                        else
                            String.length line

                    start =
                        if i == 0 then
                            range.start.column - 1

                        else
                            0
                in
                String.slice start end line
            )
        |> String.join " "
        |> String.words
        |> String.join " "


{-| Each string once, in the order they first come.
-}
unique : List String -> List String
unique items =
    List.foldl
        (\item ( seen, kept ) ->
            if Set.member item seen then
                ( seen, kept )

            else
                ( Set.insert item seen, item :: kept )
        )
        ( Set.empty, [] )
        items
        |> Tuple.second
        |> List.reverse


{-| The modules `name` imports, at any depth.
-}
importsOf : Dict String (List String) -> String -> Set String
importsOf graph name =
    let
        go queue seen =
            case queue of
                [] ->
                    seen

                next :: rest ->
                    if Set.member next seen then
                        go rest seen

                    else
                        go
                            (Dict.get next graph |> Maybe.withDefault [] |> (\more -> more ++ rest))
                            (Set.insert next seen)
    in
    go (Dict.get name graph |> Maybe.withDefault []) Set.empty


rewriteAll :
    TypeText
    -> List ( SourceFile, File )
    -> ( SourceFile, File )
    -> List Caller
    -> Result (List String) (List SourceFile)
rewriteAll typeText files ( keySource, keyFile ) callers =
    let
        keyModule =
            moduleName keyFile

        modules =
            Dict.fromList (List.map (\( src, file ) -> ( moduleName file, ( src, file ) )) files)

        graph =
            files
                |> List.map
                    (\( _, file ) ->
                        ( moduleName file
                        , List.map (\i -> String.join "." (Syntax.value (Syntax.value i).moduleName)) file.imports
                        )
                    )
                |> Dict.fromList

        -- The key's own module's types, such as UiId when an argument is a `Ui.Model UiId`,
        -- are written there without a qualifier ("").
        keyQualifier m =
            if m == keyModule then
                ""

            else
                importedAs keyFile m |> Maybe.withDefault m

        generated =
            List.map
                (\caller -> ( caller, List.map (generate modules typeText keyModule keyQualifier caller) caller.uses ))
                callers

        errors =
            List.concatMap
                (\( _, results ) ->
                    List.filterMap
                        (\r ->
                            case r of
                                Err e ->
                                    Just e

                                Ok _ ->
                                    Nothing
                        )
                        results
                )
                generated

        calls =
            List.map (\( caller, results ) -> ( caller, List.filterMap Result.toMaybe results )) generated

        -- The modules the key's arguments need, which mustn't import the key's module.
        needed =
            calls
                |> List.concatMap (\( _, gs ) -> List.concatMap .modules gs)
                |> Set.fromList
                |> Set.remove keyModule
                |> Set.toList

        -- Each argument whose type needs a module that imports the key's: the key's
        -- module would have to import it back.
        cycles =
            calls
                |> List.concatMap (\( _, gs ) -> List.concatMap .needs gs)
                |> List.filterMap
                    (\need ->
                        if need.module_ /= keyModule && Set.member keyModule (importsOf graph need.module_) then
                            Just
                                (report need.sourceFile
                                    need.range
                                    (need.argument
                                        ++ " can't be in a Ui.lazy key: "
                                        ++ need.function
                                        ++ "'s type annotation says it's a `"
                                        ++ need.typeText
                                        ++ "`, which needs module "
                                        ++ need.module_
                                        ++ ", and "
                                        ++ need.module_
                                        ++ " imports "
                                        ++ keyModule
                                        ++ "."
                                    )
                                    ("Ui.lazy keeps each call's arguments in "
                                        ++ keyModule
                                        ++ ".LazyKey, to compare them with last frame's, so "
                                        ++ keyModule
                                        ++ " would have to import "
                                        ++ need.module_
                                        ++ ". That would be an import cycle:\n\n    "
                                        ++ String.join " imports " (importPath graph need.module_ keyModule)
                                        ++ ", and "
                                        ++ keyModule
                                        ++ " would import "
                                        ++ need.module_
                                        ++ "\n\nPass a value whose type is in a module that doesn't import "
                                        ++ keyModule
                                        ++ " (such as "
                                        ++ String.replace "." "/" need.module_
                                        ++ "/Types.elm, or a package type such as `SeqDict String String`), or only the part of it that "
                                        ++ need.function
                                        ++ " uses."
                                    )
                                )

                        else
                            Nothing
                    )
                |> unique
    in
    if not (List.isEmpty (errors ++ cycles)) then
        Err (errors ++ cycles)

    else
        case ( lazyKeyType keyFile, lazyVariant keyFile ) of
            ( _, Nothing ) ->
                Err [ keySource.path ++ ": its UiId type needs a variant `Lazy LazyKey`" ]

            ( Nothing, _ ) ->
                Err [ keySource.path ++ ": no LazyKey" ]

            ( Just keyType, Just _ ) ->
                if not (List.isEmpty keyType.generics) then
                    Err [ keySource.path ++ ": LazyKey can't have type variables" ]

                else
                    case writeKey keySource keyFile keyType (List.concatMap (\( _, gs ) -> gs) calls) needed of
                        Err e ->
                            Err [ e ]

                        Ok keyFileText ->
                            calls
                                |> List.filter (\( caller, _ ) -> caller.sourceFile.path /= keySource.path)
                                |> List.map
                                    (\( caller, gs ) ->
                                        { path = caller.sourceFile.path
                                        , source = writeCaller caller.sourceFile.source gs
                                        }
                                    )
                                |> (\others ->
                                        case
                                            List.filter
                                                (\( caller, _ ) -> caller.sourceFile.path == keySource.path)
                                                calls
                                        of
                                            ( _, gs ) :: _ ->
                                                Ok
                                                    ({ path = keySource.path, source = writeCaller keyFileText gs }
                                                        :: others
                                                    )

                                            [] ->
                                                Ok ({ path = keySource.path, source = keyFileText } :: others)
                                   )


{-| What a call site generates: the new name for `Ui.lazy...`, the key's variant, the
function that goes at the end of the module, and the modules the variant names.
-}
type alias Generated =
    { edit : Edit, variant : String, helper : String, modules : List String, needs : List Need }


{-| A module the key needs for one of the call's arguments, and how to point at that
argument in an error (where the call is, and which argument it is).
-}
type alias Need =
    { module_ : String
    , sourceFile : SourceFile
    , range : Range
    , argument : String
    , function : String
    , typeText : String
    }


generate :
    Dict String ( SourceFile, File )
    -> TypeText
    -> String
    -> (String -> String)
    -> Caller
    -> Use
    -> Result String Generated
generate modules typeText keyModule keyQualifier caller use =
    let
        callerModule =
            moduleName caller.file

        lazy =
            "Ui." ++ lazyName use.arity

        problem range summary hint =
            Err (report caller.sourceFile range summary hint)

        -- How to write a call, and where the cache comes from.
        takes =
            lazy ++ " takes the lazy cache first, then the function to call, then the function's arguments"

        cacheFrom =
            "lazyCache is the Ui.LazyCache UiId.UiId that Main keeps in Model.lazyCache and passes down to the views that use Ui.lazy (see HackerNews.view)."

        shape =
            takes
                ++ ":\n\n    "
                ++ lazy
                ++ " lazyCache view "
                ++ String.join " " (List.map (\i -> "arg" ++ String.fromInt i) (List.range 1 use.arity))
                ++ "\n\n"
                ++ cacheFrom

        definition qualifier =
            if List.isEmpty qualifier then
                Just ( caller.sourceFile, caller.file )

            else
                caller.file.imports
                    |> List.map Syntax.value
                    |> List.filter
                        (\i ->
                            Maybe.map Syntax.value i.moduleAlias
                                |> Maybe.withDefault (Syntax.value i.moduleName)
                                |> (==) qualifier
                        )
                    |> List.head
                    |> Maybe.andThen (\i -> Dict.get (String.join "." (Syntax.value i.moduleName)) modules)

        functions file =
            List.filterMap
                (\decl ->
                    case Syntax.value decl of
                        FunctionDeclaration f ->
                            Just ( Syntax.value (Syntax.value f.declaration).name, f )

                        _ ->
                            Nothing
                )
                file.declarations
    in
    case use.function of
        Nothing ->
            problem use.range (lazy ++ " needs the lazy cache and the function right after it.") shape

        Just (Node fRange (FunctionOrValue qualifier name)) ->
            let
                fName =
                    String.join "." (qualifier ++ [ name ])

                lookup ( src, file ) =
                    functions file
                        |> List.filter (\( n, _ ) -> n == name)
                        |> List.head
                        |> Maybe.map (\( _, f ) -> ( src, file, f ))
            in
            case definition qualifier |> Maybe.andThen lookup of
                Nothing ->
                    case use.cache of
                        Just (Node cacheRange (FunctionOrValue [] cacheName)) ->
                            if List.any (\( n, _ ) -> n == cacheName) (functions caller.file) then
                                -- Html.lazy's way, with no cache: what's taken for the
                                -- function is its first argument.
                                problem cacheRange
                                    ("This "
                                        ++ lazy
                                        ++ " call has no lazy cache: the function "
                                        ++ cacheName
                                        ++ " is where the cache goes."
                                    )
                                    (takes
                                        ++ ". Here that's:\n\n    "
                                        ++ lazy
                                        ++ " lazyCache "
                                        ++ String.join
                                            " "
                                            (List.map
                                                (\(Node r _) -> sourceAt caller.sourceFile.source r)
                                                (cacheNode use
                                                    ++ List.filterMap identity [ use.function ]
                                                    ++ use.arguments
                                                )
                                            )
                                        ++ "\n\n"
                                        ++ cacheFrom
                                    )

                            else
                                problem fRange (notAFunction lazy fName) shape

                        _ ->
                            problem fRange (notAFunction lazy fName) shape

                Just ( src, file, f ) ->
                    case f.signature of
                        Nothing ->
                            problem fRange
                                (fName ++ " needs a type annotation.")
                                (lazy
                                    ++ " reads the types of "
                                    ++ fName
                                    ++ "'s arguments from it, to keep them in the key it compares with last frame's."
                                )

                        Just (Node _ signature) ->
                            let
                                keyPrefix =
                                    if callerModule == keyModule then
                                        Just ""

                                    else
                                        importedAs caller.file keyModule |> Maybe.map (\q -> q ++ ".")
                            in
                            case keyPrefix of
                                Just prefix ->
                                    generateFor
                                        src
                                        file
                                        typeText
                                        keyQualifier
                                        caller
                                        use
                                        fRange
                                        fName
                                        prefix
                                        (functionArgs signature.typeAnnotation)

                                Nothing ->
                                    problem use.range
                                        ("A module that calls Ui.lazy must import " ++ keyModule ++ ".")
                                        ("The call is replaced by one that builds a "
                                            ++ keyModule
                                            ++ ".LazyKey, so this module needs `import "
                                            ++ keyModule
                                            ++ "`."
                                        )

        Just (Node fRange _) ->
            problem fRange
                (lazy ++ "'s second argument must be the name of a function, not an expression.")
                ("Define the function at the top level of this module or an imported project module, with a type annotation, and pass its name. "
                    ++ shape
                )


{-| The cache argument of a call, as a list (empty when there's none).
-}
cacheNode : Use -> List (Node Expression)
cacheNode use =
    List.filterMap identity [ use.cache ]


{-| Why `fName`, the second argument of a `Ui.lazy...` call, can't be what it calls.
-}
notAFunction : String -> String -> String
notAFunction lazy fName =
    lazy
        ++ "'s second argument must be the function it calls, defined at the top level of this module or an imported project module, and "
        ++ fName
        ++ " isn't one."


{-| An error about the code at `range`, laid out the way the compiler's are: where, what's
wrong, the line with the part in question marked under it, and what to do.
-}
report : SourceFile -> Range -> String -> String -> String
report sourceFile range summary hint =
    let
        line =
            String.lines sourceFile.source |> List.drop (range.start.row - 1) |> List.head |> Maybe.withDefault ""

        indent =
            String.length line - String.length (String.trimLeft line)

        gutter =
            String.fromInt range.start.row ++ "| "

        endColumn =
            if range.end.row == range.start.row then
                range.end.column

            else
                String.length line + 1
    in
    sourceFile.path
        ++ ":"
        ++ String.fromInt range.start.row
        ++ ": "
        ++ summary
        ++ "\n\n"
        ++ gutter
        ++ String.trimLeft line
        ++ "\n"
        ++ String.repeat (String.length gutter + range.start.column - 1 - indent) " "
        ++ String.repeat (max 1 (endColumn - range.start.column)) "^"
        ++ "\n\n"
        ++ hint
        ++ "\n"


{-| `lazy` for 1 argument, `lazy2` for 2, and so on.
-}
lazyName : Int -> String
lazyName arity =
    if arity == 1 then
        "lazy"

    else
        "lazy" ++ String.fromInt arity


{-| "1st", "2nd", "3rd", "4th"...
-}
ordinal : Int -> String
ordinal n =
    String.fromInt n
        ++ (if n == 1 then
                "st"

            else if n == 2 then
                "nd"

            else if n == 3 then
                "rd"

            else
                "th"
           )


generateFor :
    SourceFile
    -> File
    -> TypeText
    -> (String -> String)
    -> Caller
    -> Use
    -> Range
    -> String
    -> String
    -> List (Node TypeAnnotation)
    -> Result String Generated
generateFor src file typeText keyQualifier caller use fRange fName keyPrefix argTypes =
    if List.length argTypes < use.arity then
        Err
            (report caller.sourceFile
                fRange
                (fName
                    ++ " takes "
                    ++ String.fromInt (List.length argTypes)
                    ++ " arguments, by its type annotation, but Ui."
                    ++ lazyName use.arity
                    ++ " passes it "
                    ++ String.fromInt use.arity
                    ++ "."
                )
                "Use the Ui.lazy... for its number of arguments: Ui.lazy for 1, Ui.lazy2 for 2, and so on."
            )

    else
        let
            callerModule =
                moduleName caller.file

            args =
                List.take use.arity argTypes
                    |> List.indexedMap
                        (\i t ->
                            { var = "w3_a" ++ String.fromInt (i + 1)
                            , inKey = not (isLazyCache (uiNames file) (Syntax.value t))
                            , ty = t
                            , range =
                                List.drop i use.arguments
                                    |> List.head
                                    |> Maybe.map Syntax.range
                                    |> Maybe.withDefault use.range
                            , description =
                                "The " ++ ordinal (i + 1) ++ " argument of " ++ fName
                            , typeText = sourceAt src.source (Syntax.range t)
                            }
                        )

            keyArgs =
                List.filter .inKey args

            typeTexts =
                List.map (\a -> typeText { caller = moduleName file, qualifier = keyQualifier } a.ty) keyArgs

            problems =
                List.map2
                    (\a r ->
                        case r of
                            Err e ->
                                Just
                                    (report caller.sourceFile
                                        a.range
                                        (a.description
                                            ++ " can't be in a Ui.lazy key: "
                                            ++ fName
                                            ++ "'s type annotation says it's a `"
                                            ++ a.typeText
                                            ++ "`, and "
                                            ++ e
                                            ++ "."
                                        )
                                        "Ui.lazy keeps each call's arguments, to compare them with last frame's with ==, so they can't hold functions, and their types must be ones tools/wire can name."
                                    )

                            Ok _ ->
                                Nothing
                    )
                    keyArgs
                    typeTexts
                    |> List.filterMap identity

            variant =
                String.replace "." "_" callerModule
                    ++ "_"
                    ++ capitalise (String.replace "." "_" fName)
                    ++ "_"
                    ++ String.fromInt use.range.start.row
                    ++ "_"
                    ++ String.fromInt use.range.start.column

            helperName =
                "w3_lazy_" ++ variant

            vars =
                List.map .var args
        in
        case problems of
            problem :: _ ->
                Err problem

            [] ->
                let
                    texts =
                        List.filterMap Result.toMaybe typeTexts
                in
                Ok
                    { edit = { range = use.range, text = helperName }
                    , variant = String.join " " (variant :: List.map (.text >> parenthesise) texts)
                    , modules = List.concatMap .modules texts
                    , needs =
                        List.map2
                            (\a r ->
                                case r of
                                    Ok t ->
                                        List.map
                                            (\m ->
                                                { module_ = m
                                                , sourceFile = caller.sourceFile
                                                , range = a.range
                                                , argument = a.description
                                                , function = fName
                                                , typeText = a.typeText
                                                }
                                            )
                                            t.modules

                                    Err _ ->
                                        []
                            )
                            keyArgs
                            typeTexts
                            |> List.concat
                    , helper =
                        helperName
                            ++ " w3_cache _ "
                            ++ String.join " " vars
                            ++ " =\n    "
                            ++ String.join "." (caller.ui.qualifier ++ [ "lazyKeyed" ])
                            ++ " w3_cache ("
                            ++ keyPrefix
                            ++ "Lazy "
                            ++ parenthesise (String.join " " ((keyPrefix ++ variant) :: List.map .var keyArgs))
                            ++ ") (\\() -> "
                            ++ String.join " " (fName :: vars)
                            ++ ")"
                    }


{-| The module with `LazyKey`, with its variants written, and the modules they need
imported.
-}
writeKey : SourceFile -> File -> Syntax.Type -> List Generated -> List String -> Result String String
writeKey keySource keyFile keyType gs needed =
    case ( List.head keyType.constructors, List.head (List.reverse keyType.constructors) ) of
        ( Just (Node first _), Just (Node last _) ) ->
            let
                range =
                    { start = first.start, end = last.end }

                nameRow =
                    (Syntax.range keyType.name).start.row

                keyEdit =
                    { range = range
                    , text =
                        String.join " | " ("Restored" :: List.map .variant gs)
                            ++ String.repeat (range.end.row - nameRow) "\n"
                    }

                -- `type LazyKey =` on one line, as Generate.isLazyKey looks for.
                typeLineEdit =
                    { range = { start = (Syntax.range keyType.name).start, end = range.start }
                    , text = "LazyKey = "
                    }

                newImports =
                    List.filter (\m -> importedAs keyFile m == Nothing) needed

                -- The other modules' calls need its variants.
                exposeEdit =
                    case Syntax.exposingList (Syntax.value keyFile.moduleDefinition) of
                        Explicit items ->
                            List.filterMap
                                (\(Node itemRange item) ->
                                    case item of
                                        TypeOrAliasExpose "LazyKey" ->
                                            Just { range = itemRange, text = "LazyKey(..)" }

                                        _ ->
                                            Nothing
                                )
                                items

                        All _ ->
                            []

                edited =
                    applyEdits (keyEdit :: typeLineEdit :: exposeEdit) keySource.source
            in
            Ok (addImports keyFile newImports edited)

        _ ->
            Err (keySource.path ++ ": LazyKey needs a variant, such as `LazyKey Never`")


{-| Imports after the last one (so the lines after them move down).
-}
addImports : File -> List String -> String -> String
addImports file modules source =
    if List.isEmpty modules then
        source

    else
        let
            afterRow =
                file.imports
                    |> List.map (Syntax.range >> .end >> .row)
                    |> List.maximum
                    |> Maybe.withDefault (Syntax.range file.moduleDefinition).end.row

            lines =
                String.lines source
        in
        String.join
            "\n"
            (List.take afterRow lines ++ List.map (\m -> "import " ++ m) modules ++ List.drop afterRow lines)


writeCaller : String -> List Generated -> String
writeCaller source gs =
    applyEdits (List.map .edit gs) source
        ++ "\n\n\n"
        ++ String.join "\n\n\n" (List.map .helper gs)
        ++ "\n"


{-| How the module refers to the Ui module's values: its qualifier, and whether
`lazy...` and `LazyCache` can be written without it.
-}
type alias UiNames =
    { qualifier : List String
    , exposed : String -> Bool
    }


uiNames : File -> UiNames
uiNames file =
    let
        uiImport =
            file.imports
                |> List.map Syntax.value
                |> List.filter (\i -> Syntax.value i.moduleName == [ "Ui" ])
                |> List.head
    in
    case uiImport of
        Nothing ->
            { qualifier = [ "Ui" ], exposed = \_ -> False }

        Just i ->
            { qualifier = Maybe.map Syntax.value i.moduleAlias |> Maybe.withDefault [ "Ui" ]
            , exposed =
                \name ->
                    case Maybe.map Syntax.value i.exposingList of
                        Just (All _) ->
                            True

                        Just (Explicit items) ->
                            List.any
                                (\item ->
                                    case Syntax.value item of
                                        FunctionExpose n ->
                                            n == name

                                        TypeOrAliasExpose n ->
                                            n == name

                                        TypeExpose t ->
                                            t.name == name

                                        InfixExpose _ ->
                                            False
                                )
                                items

                        Nothing ->
                            False
            }


isUi : UiNames -> List String -> String -> Bool
isUi ui qualifier name =
    qualifier == ui.qualifier || (qualifier == [] && ui.exposed name)


{-| How many arguments `lazy`, `lazy2`, `lazy3`... take after the cache and function.
-}
lazyArity : String -> Maybe Int
lazyArity name =
    if name == "lazy" then
        Just 1

    else if String.startsWith "lazy" name then
        String.toInt (String.dropLeft 4 name)
            |> Maybe.andThen
                (\n ->
                    if n >= 2 then
                        Just n

                    else
                        Nothing
                )

    else
        Nothing


declarationUses : UiNames -> Node Declaration -> List Use
declarationUses ui decl =
    case Syntax.value decl of
        FunctionDeclaration f ->
            expressionUses ui (Syntax.value f.declaration).expression

        AliasDeclaration _ ->
            []

        CustomTypeDeclaration _ ->
            []

        PortDeclaration _ ->
            []


expressionUses : UiNames -> Node Expression -> List Use
expressionUses ui (Node range expression) =
    let
        many =
            List.concatMap (expressionUses ui)
    in
    case expression of
        Application ((Node headRange (FunctionOrValue qualifier name)) :: args) ->
            case ( lazyArity name, isUi ui qualifier name ) of
                ( Just arity, True ) ->
                    { range = headRange
                    , arity = arity
                    , cache = List.head args
                    , arguments = List.drop 2 args
                    , function =
                        case args of
                            _ :: f :: _ ->
                                Just f

                            _ ->
                                Nothing
                    }
                        :: many args

                _ ->
                    many args

        Application items ->
            many items

        FunctionOrValue qualifier name ->
            case ( lazyArity name, isUi ui qualifier name ) of
                ( Just arity, True ) ->
                    [ { range = range, arity = arity, cache = Nothing, function = Nothing, arguments = [] } ]

                _ ->
                    []

        ParenthesizedExpression a ->
            expressionUses ui a

        LetExpression block ->
            List.concatMap
                (\(Node _ d) ->
                    case d of
                        LetFunction f ->
                            expressionUses ui (Syntax.value f.declaration).expression

                        LetDestructuring e ->
                            expressionUses ui e
                )
                block.declarations
                ++ expressionUses ui block.expression

        Other items ->
            many items


functionArgs : Node TypeAnnotation -> List (Node TypeAnnotation)
functionArgs (Node _ annotation) =
    case annotation of
        FunctionTypeAnnotation a b ->
            a :: functionArgs b

        _ ->
            []


isLazyCache : UiNames -> TypeAnnotation -> Bool
isLazyCache ui annotation =
    case annotation of
        Typed (Node _ ( qualifier, "LazyCache" )) _ ->
            isUi ui qualifier "LazyCache"

        _ ->
            False


parenthesise : String -> String
parenthesise text =
    if
        String.contains " " text
            && not (String.startsWith "(" text && String.endsWith ")" text)
            && not (String.startsWith "{" text)
    then
        "(" ++ text ++ ")"

    else
        text


capitalise : String -> String
capitalise name =
    String.toUpper (String.left 1 name) ++ String.dropLeft 1 name



-- TEXT


{-| Where each line starts in the text.
-}
lineStarts : String -> List Int
lineStarts source =
    String.lines source
        |> List.foldl (\line ( start, acc ) -> ( start + String.length line + 1, start :: acc )) ( 0, [] )
        |> Tuple.second
        |> List.reverse


offset : List Int -> { row : Int, column : Int } -> Int
offset starts location =
    (List.drop (location.row - 1) starts |> List.head |> Maybe.withDefault 0) + location.column - 1


{-| Edits that don't overlap.
-}
applyEdits : List Edit -> String -> String
applyEdits edits source =
    let
        starts =
            lineStarts source

        sorted =
            edits
                |> List.map (\e -> ( offset starts e.range.start, offset starts e.range.end, e.text ))
                |> List.sortBy (\( from, _, _ ) -> from)

        ( last, pieces ) =
            List.foldl
                (\( from, to, text ) ( at, acc ) -> ( to, text :: String.slice at from source :: acc ))
                ( 0, [] )
                sorted
    in
    String.concat (List.reverse (String.dropLeft last source :: pieces))
