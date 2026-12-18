module WireGen.Generate exposing (Options, Parsed, SourceFile, freeze, freezeLocal, generate, isLocalCopyPath, isLocalPath, placeholder)

{-| Writes encoders and decoders for the types the Model is made of (the Msg isn't saved:
the host logs its own messages, see elm/src/Persist.elm),
in the style of Lamdera's Wire: each module that defines such a type `T` gets
`w3_encode_T` and `w3_decode_T` added to the end of it, and exposed, so the
functions can see the type's variants even when the module keeps them to itself.

The source files themselves are left alone: this works on a copy (see tools/wire/cli/WireCli.elm),
and only ever adds to a line or replaces a blank one, so the line numbers in the
compiler's errors are those of the original files.

The format is Lamdera's Wire3, the same bytes Lamdera's own generated codecs write
(elm/src/Wire.elm describes it), so the codecs also talk to Lamdera apps: record
fields are written in the order of their names, and a custom type's variants are
numbered in the order of theirs, rather than in the order the type lists them.

So the data doesn't say which field is which, and `shape` describes every type the
codecs cover: data saved with a different shape mustn't be decoded with these.

-}

import Dict exposing (Dict)
import Set exposing (Set)
import WireGen.Freeze as Freeze
import WireGen.Lazy as Lazy
import WireGen.Source as Source
import WireGen.Syntax as Syntax exposing (Declaration(..), Exposing(..), Expression(..), File, Import, LetDeclaration(..), Location, Node(..), Range, TopLevelExpose(..), TypeAnnotation(..))


type alias Options =
    { -- The module to write, which has `main` and `codecs`.
      entry : String

    -- The Persist.Config value, as "Module.name".
    , config : String
    , model : String
    , msg : String

    -- Build even when the Model's types have changed since the newest frozen version
    -- (`make run`, `make test`): see `draftVersion`.
    , draft : Bool

    -- The paths of the source files that are asset modules (elm/assets, see `assetsIn`),
    -- and the keys the last run of AssetGen.elm gave their values, by "Module.name".
    , assets : Set String
    , assetKeys : Dict String String
    }


{-| A path relative to the source directory, and the file's text.
-}
type alias SourceFile =
    { path : String, source : String }


{-| Modules parsed before, by path: the text each was parsed from, and what it parsed
to, so a module that hasn't changed needn't be parsed again (tools/wire keeps them in a
file between runs). The copies of modules that call `Ui.lazy` that Lazy.elm rewrote
are kept under `lazy:` and their path.
-}
type alias Parsed =
    Dict String ( String, File )


type alias Key =
    ( String, String )


type Ty
    = TVar String
    | TUnit
    | TTuple (List Ty)
    | TRecord (List ( String, Ty ))
    | TNamed Key (List Ty)
    | TFunction
    | TExtensibleRecord
    | TUnknown String


type Body
    = Custom (List ( String, List Ty ))
    | Alias Ty


type alias Def =
    { moduleName : String
    , name : String
    , generics : List String
    , body : Body
    }


type alias Module =
    { name : String
    , path : String
    , source : String
    , file : File
    , types : Dict String ( List String, Body )

    -- The types each module in the source directory exposes (packages' modules
    -- aren't in it).
    , exposures : Dict String (Set String)
    }


type alias Builtin =
    { encode : String, decode : String, dataArgs : List Int }


builtins : Dict Key Builtin
builtins =
    Dict.fromList
        [ ( ( "Basics", "Int" ), Builtin "Wire.encodeInt" "Wire.decodeInt" [] )
        , ( ( "Basics", "Float" ), Builtin "Wire.encodeFloat" "Wire.decodeFloat" [] )
        , ( ( "Basics", "Bool" ), Builtin "Wire.encodeBool" "Wire.decodeBool" [] )
        , ( ( "Basics", "Never" ), Builtin "never" "Wire.fail" [] )
        , ( ( "Basics", "Order" ), Builtin "Wire.encodeOrder" "Wire.decodeOrder" [] )
        , ( ( "String", "String" ), Builtin "Wire.encodeString" "Wire.decodeString" [] )
        , ( ( "Char", "Char" ), Builtin "Wire.encodeChar" "Wire.decodeChar" [] )
        , ( ( "Bytes", "Bytes" ), Builtin "Wire.encodeBytes" "Wire.decodeBytes" [] )
        , ( ( "LargeData", "LargeData" ), Builtin "Wire.encodeLargeData" "Wire.decodeLargeData" [ 0 ] )
        , ( ( "List", "List" ), Builtin "Wire.encodeList" "Wire.decodeList" [ 0 ] )
        , ( ( "Array", "Array" ), Builtin "Wire.encodeArray" "Wire.decodeArray" [ 0 ] )
        , ( ( "Set", "Set" ), Builtin "Wire.encodeSet" "Wire.decodeSet" [ 0 ] )
        , ( ( "Dict", "Dict" ), Builtin "Wire.encodeDict" "Wire.decodeDict" [ 0, 1 ] )
        , ( ( "SeqSet", "SeqSet" ), Builtin "Wire.encodeSeqSet" "Wire.decodeSeqSet" [ 0 ] )
        , ( ( "SeqDict", "SeqDict" ), Builtin "Wire.encodeSeqDict" "Wire.decodeSeqDict" [ 0, 1 ] )
        , ( ( "Kv", "Kv" ), Builtin "Wire.encodeKv" "Wire.decodeKv" [ 0, 1 ] )
        , ( ( "Maybe", "Maybe" ), Builtin "Wire.encodeMaybe" "Wire.decodeMaybe" [ 0 ] )
        , ( ( "Result", "Result" ), Builtin "Wire.encodeResult" "Wire.decodeResult" [ 0, 1 ] )
        , ( ( "Quantity", "Quantity" ), Builtin "Wire.encodeQuantity" "Wire.decodeQuantity" [ 0 ] )
        , ( ( "Date", "Date" ), Builtin "Wire.encodeDate" "Wire.decodeDate" [] )
        , ( ( "Time", "Posix" ), Builtin "Wire.encodePosix" "Wire.decodePosix" [] )
        , ( ( "Json.Encode", "Value" ), Builtin "Wire.encodeJson" "Wire.decodeJson" [] )
        , ( ( "Json.Decode", "Value" ), Builtin "Wire.encodeJson" "Wire.decodeJson" [] )
        ]


{-| Type aliases that packages define, as what they stand for. tools/wire only reads
this program's modules, not the packages', so it sees `Duration` as a name it doesn't
know unless it is told here that it is a `Quantity Float Duration.Seconds`, which it
can save. Each is written out in full wherever it is named, frozen modules included.
-}
packageAliases : Dict Key Ty
packageAliases =
    let
        quantityFloat : String -> String -> Ty
        quantityFloat moduleName units =
            TNamed ( "Quantity", "Quantity" ) [ TNamed ( "Basics", "Float" ) [], TNamed ( moduleName, units ) [] ]
    in
    Dict.fromList
        [ ( ( "Duration", "Duration" ), quantityFloat "Duration" "Seconds" )
        , ( ( "Length", "Length" ), quantityFloat "Length" "Meters" )
        , ( ( "Angle", "Angle" ), quantityFloat "Angle" "Radians" )
        , ( ( "Mass", "Mass" ), quantityFloat "Mass" "Kilograms" )
        ]


{-| The modules every Elm module imports without saying so, and the types they expose.
-}
defaultImports : List { name : String, alias : Maybe String, types : List String }
defaultImports =
    [ { name = "Basics", alias = Nothing, types = [ "Int", "Float", "Bool", "Never", "Order" ] }
    , { name = "List", alias = Nothing, types = [ "List" ] }
    , { name = "Maybe", alias = Nothing, types = [ "Maybe" ] }
    , { name = "Result", alias = Nothing, types = [ "Result" ] }
    , { name = "String", alias = Nothing, types = [ "String" ] }
    , { name = "Char", alias = Nothing, types = [ "Char" ] }
    , { name = "Tuple", alias = Nothing, types = [] }
    , { name = "Debug", alias = Nothing, types = [] }
    , { name = "Platform", alias = Nothing, types = [ "Program" ] }
    , { name = "Platform.Cmd", alias = Just "Cmd", types = [ "Cmd" ] }
    , { name = "Platform.Sub", alias = Just "Sub", types = [ "Sub" ] }
    ]


{-| The files to write, and the warnings to show (a draft build's).
-}
generate : Options -> Parsed -> List SourceFile -> ( Parsed, Result (List String) { files : List SourceFile, warnings : List String } )
generate options parsed files =
    withModules options
        parsed
        files
        (\options2 modules modelKey msgKey configKey ->
            -- Each element told where it was made (Source.elm). Lines stay where they
            -- were, so `file` still says where everything is, apart from columns.
            generateWith options2 (Dict.map (\_ m -> { m | source = Source.rewrite m.file m.source }) modules) modelKey msgKey configKey
                |> Result.map
                    (\result ->
                        -- SourceCode.elm holding every module's text, as it was written,
                        -- but Generated/ModelTree.elm as written here: the Code app shows
                        -- the program's sources as it was built, and a build made on the
                        -- computer (host/init/src/build.rs) brings this one back to it.
                        -- The asset modules (elm/assets) aren't among them: a build on the
                        -- computer goes by the modules tools/wire wrote for them, as they
                        -- were built (`assetFiles`), and the assets that were made then.
                        let
                            inSrcPath path =
                                if String.startsWith (assetsPrefix ++ "/") path then
                                    assetsInSrc ++ path

                                else
                                    path

                            builtText s =
                                if s.path == modelTreePath || isAssetOutput s.path then
                                    List.filter (\f -> f.path == inSrcPath s.path) result.files
                                        |> List.head
                                        |> Maybe.map .source
                                        |> Maybe.withDefault s.source

                                else
                                    s.source

                            programFiles =
                                List.filter (\s -> not (Set.member s.path options.assets)) files

                            assetOutputs =
                                result.files
                                    |> List.filter (\f -> (String.startsWith assetsInSrc f.path || f.path == assetKeysModule ++ ".elm") && not (List.any (\s -> inSrcPath s.path == f.path) programFiles))
                                    |> List.map (\f -> { f | path = String.replace assetsInSrc "" f.path })
                        in
                        { result
                            | files =
                                List.map
                                    (\f ->
                                        if f.path == "SourceCode.elm" then
                                            { f | source = Source.sourceCodeModule (List.map (\s -> ( s.path, builtText s )) programFiles ++ List.map (\a -> ( a.path, a.source )) assetOutputs) }

                                        else
                                            f
                                    )
                                    result.files
                        }
                    )
        )


{-| What to write when `generate` fails: the source files as they are, and an entry
module whose codecs do nothing. So the compiler can still be run on it, and give its
own errors, which are often the cause of wire's (a type it couldn't find, say) and
say exactly where the problem is. It mustn't be run: its Model can't be saved.
-}
placeholder : Options -> List SourceFile -> List SourceFile
placeholder options files =
    let
        modulePart full =
            Maybe.map Tuple.first (splitName full) |> Maybe.withDefault full

        imports =
            [ modulePart options.config, modulePart options.model, modulePart options.msg, "Bytes.Decode", "Bytes.Encode", "Persist" ]
                |> Set.fromList
                |> Set.toList
                |> List.map (\i -> "import " ++ i)

        failing =
            "Bytes.Decode.fail"
    in
    files
        ++ [ { path = String.replace "." "/" options.entry ++ ".elm"
             , source =
                String.join "\n"
                    ([ "module " ++ options.entry ++ " exposing (codecs, main)"
                     , ""
                     , "{-| Written by tools/wire when it failed, so the compiler's errors can be seen:"
                     , "the codecs are placeholders, and this mustn't be run."
                     , "-}"
                     , ""
                     ]
                        ++ imports
                        ++ [ ""
                           , ""
                           , "main : Program () (Persist.Process " ++ options.model ++ " " ++ options.msg ++ ") (Persist.Msg " ++ options.msg ++ ")"
                           , "main ="
                           , "    Persist.program " ++ options.config ++ " codecs"
                           , ""
                           , ""
                           , "codecs : Persist.Codecs " ++ options.model
                           , "codecs ="
                           , "    { encodeModel = \\_ -> Bytes.Encode.sequence []"
                           , "    , modelDecoder = " ++ failing
                           , "    , version = 0"
                           , "    , modelShape = \"\""
                           , "    , versionShape = \\_ -> Nothing"
                           , "    , migrate = \\_ _ -> Nothing"
                           , "    , local = Nothing"
                           , "    }"
                           , ""
                           ]
                    )
             }
           ]


{-| Parses the files, and gives `next` the modules and the Model's, Msg's and
config's names.
-}
withModules : Options -> Parsed -> List SourceFile -> (Options -> Dict String Module -> Key -> Key -> Key -> Result (List String) a) -> ( Parsed, Result (List String) a )
withModules options before files next =
    case parseModulesWith before "" files of
        Err problems ->
            ( before, Err problems )

        Ok parsed ->
            let
                known =
                    parsedOf "" parsed.files
            in
            -- `Ui.lazy`'s calls rewritten (Lazy.elm), and the files it changed parsed again.
            case Lazy.rewrite (lazyTypeText parsed.modules) parsed.files of
                Err problems ->
                    ( known, Err problems )

                Ok [] ->
                    ( known, withLazyKeys options parsed.modules next )

                Ok changed ->
                    case parseModulesWith before "lazy:" changed of
                        Err problems ->
                            ( known, Err problems )

                        Ok reparsed ->
                            ( Dict.union known (parsedOf "lazy:" reparsed.files)
                            , withLazyKeys options (Dict.union reparsed.modules parsed.modules) next
                            )


parsedOf : String -> List ( SourceFile, File ) -> Parsed
parsedOf prefix files =
    files
        |> List.map (\( sourceFile, file ) -> ( prefix ++ sourceFile.path, ( sourceFile.source, file ) ))
        |> Dict.fromList


{-| The files parsed, and their modules by name.
-}
parseModules : List SourceFile -> Result (List String) { files : List ( SourceFile, File ), modules : Dict String Module }
parseModules =
    parseModulesWith Dict.empty ""


{-| `parseModules`, taking what's in `before` (under `prefix` and the path) for a file
with the same text.
-}
parseModulesWith : Parsed -> String -> List SourceFile -> Result (List String) { files : List ( SourceFile, File ), modules : Dict String Module }
parseModulesWith before prefix files =
    let
        parsedFiles =
            List.map
                (\sourceFile ->
                    case Dict.get (prefix ++ sourceFile.path) before of
                        Just ( text, file ) ->
                            if text == sourceFile.source then
                                Ok ( sourceFile, file )

                            else
                                parseFile sourceFile

                        Nothing ->
                            parseFile sourceFile
                )
                files

        -- Which types each of our own modules exposes, so that an `exposing (..)`
        -- import only counts for the types its module really exposes.
        exposures =
            parsedFiles
                |> List.filterMap Result.toMaybe
                |> List.map (\( _, file ) -> moduleExposes file)
                |> Dict.fromList

        parseErrors =
            List.filterMap
                (\r ->
                    case r of
                        Err e ->
                            Just e

                        Ok _ ->
                            Nothing
                )
                parsedFiles
    in
    if not (List.isEmpty parseErrors) then
        Err parseErrors

    else
        let
            ok =
                List.filterMap Result.toMaybe parsedFiles
        in
        Ok
            { files = ok
            , modules =
                ok
                    |> List.map (toModule exposures >> (\m -> ( m.name, m )))
                    |> Dict.fromList
            }


{-| How the module with `LazyKey` writes a type that the module `caller` writes as
`annotation` (Lazy.elm): every name qualified, apart from the ones every module sees.
-}
lazyTypeText : Dict String Module -> Lazy.TypeText
lazyTypeText modules { caller, qualifier } annotation =
    case Dict.get caller modules of
        Nothing ->
            Err ("there is no module " ++ caller)

        Just m ->
            let
                ty =
                    canonical m (Syntax.value annotation)

                named t =
                    case t of
                        TNamed key args ->
                            key :: List.concatMap named args

                        TTuple items ->
                            List.concatMap named items

                        TRecord fields ->
                            List.concatMap (Tuple.second >> named) fields

                        _ ->
                            []

                problems t =
                    case t of
                        TVar v ->
                            [ "it has a type variable (" ++ v ++ ")" ]

                        TFunction ->
                            [ "a function can't be compared (put its result in the argument instead)" ]

                        TExtensibleRecord ->
                            [ "an extensible record ({ r | ... }) can't be written in the key; use a plain record" ]

                        TUnknown name ->
                            [ "can't tell which type " ++ name ++ " is" ]

                        TNamed ( moduleName, name ) args ->
                            (case Dict.get moduleName m.exposures of
                                Just exposed ->
                                    if Set.member name exposed then
                                        []

                                    else
                                        [ moduleName ++ " doesn't expose " ++ name ]

                                Nothing ->
                                    []
                            )
                                ++ List.concatMap problems args

                        TTuple items ->
                            List.concatMap problems items

                        TRecord fields ->
                            List.concatMap (Tuple.second >> problems) fields

                        TUnit ->
                            []

                ref ( moduleName, name ) =
                    if List.member moduleName bareModules || qualifier moduleName == "" then
                        name

                    else
                        qualifier moduleName ++ "." ++ name
            in
            case problems ty of
                problem :: _ ->
                    Err problem

                [] ->
                    Ok
                        { text = renderTy ref False ty
                        , modules =
                            named ty
                                |> List.map Tuple.first
                                |> List.filter (\moduleName -> not (List.member moduleName bareModules))
                        }


{-| Each `LazyKey` that Lazy.elm wrote is checked for what can't be compared, then
seen by the rest of wire as just `type LazyKey = Restored` (see `isLazyKey`).
-}
withLazyKeys : Options -> Dict String Module -> (Options -> Dict String Module -> Key -> Key -> Key -> Result (List String) a) -> Result (List String) a
withLazyKeys options written next =
    let
        lazyKeys =
            Dict.values written |> List.filter (\m -> isLazyKey m "LazyKey")

        lazyErrors =
            let
                defs =
                    allDefs written
            in
            List.concatMap
                (\m ->
                    reach defs (usedParams defs) [ ( ( m.name, "LazyKey" ), "the arguments of a Ui.lazy call (" ++ m.name ++ ".LazyKey)" ) ] Set.empty []
                        |> Tuple.second
                        |> List.reverse
                        |> List.map (String.replace "can't be saved" "can't be compared, so it can't be a Ui.lazy argument (put the function's result in it instead)")
                )
                lazyKeys

        -- LargeData's kernel drops the values that a snapshot didn't reach (Persist,
        -- LargeData.afterSnapshot), so none may be kept where snapshots don't look: in
        -- the caches that are never saved.
        unsavedLargeData =
            let
                defs =
                    allDefs written

                caches =
                    Dict.values written
                        |> List.concatMap
                            (\m ->
                                Dict.keys m.types
                                    |> List.filter (\name -> unsavedCache ( m.name, name ) /= Nothing)
                                    |> List.map (\name -> ( ( m.name, name ), m.name ++ "." ++ name ))
                            )
            in
            List.concatMap
                (\( key, path ) ->
                    reach defs (usedParams defs) [ ( key, path ) ] Set.empty []
                        |> Tuple.first
                        |> Set.toList
                        |> List.filter (\reached -> Dict.get reached defs |> Maybe.map (.body >> bodyMentionsLargeData) |> Maybe.withDefault False)
                        |> List.map (\reached -> path ++ " is never saved, but " ++ keyName reached ++ " in it holds a LargeData, which only stays in memory while a snapshot reaches it: keep it in the Model instead")
                )
                caches

        -- A worker's answer (Workers.Answer) can't hold a LargeData: the worker would store
        -- its file, which only the answer's bytes name, and the host can't read them, so a
        -- restart before the next snapshot would delete it. A big answer is kept in a file
        -- by the host anyway (workers.rs), so return the plain value.
        answerLargeData =
            let
                defs =
                    allDefs written
            in
            if Dict.member ( "Workers", "Answer" ) defs then
                reach defs (usedParams defs) [ ( ( "Workers", "Answer" ), "Workers.Answer" ) ] Set.empty []
                    |> Tuple.first
                    |> Set.toList
                    |> List.filter (\reached -> Dict.get reached defs |> Maybe.map (.body >> bodyMentionsLargeData) |> Maybe.withDefault False)
                    |> List.map (\reached -> "Workers.Answer can't hold a LargeData (" ++ keyName reached ++ " does): return the plain value, and LargeData.set it where the answer comes in")

            else
                []

        -- A LargeData inside another can't be saved yet: once the outer one is stored,
        -- snapshots don't run its encoder again, so they don't reach the inner ones, whose
        -- files would be deleted at the next start (see eco's LargeDataExports.cpp).
        nestedLargeData =
            let
                defs =
                    allDefs written

                nested ( key, def ) =
                    bodyTypes def.body
                        |> List.concatMap largeDataItems
                        |> List.filterMap
                            (\item ->
                                if mentionsLargeData item then
                                    Just (keyName key ++ " has a LargeData inside a LargeData")

                                else
                                    reach defs (usedParams defs) (List.map (\k -> ( k, keyName k )) (namedIn item)) Set.empty []
                                        |> Tuple.first
                                        |> Set.toList
                                        |> List.filter (\reached -> Dict.get reached defs |> Maybe.map (.body >> bodyMentionsLargeData) |> Maybe.withDefault False)
                                        |> List.head
                                        |> Maybe.map (\inner -> keyName key ++ " has a LargeData whose value holds another LargeData (in " ++ keyName inner ++ ")")
                            )
            in
            Dict.toList defs
                |> List.concatMap nested
                |> List.map (\problem -> problem ++ ": LargeData can't be nested yet")

        modules =
            Dict.map
                (\_ m ->
                    { m
                        | types =
                            Dict.map
                                (\name ( generics, body ) ->
                                    if unsavedValue m name /= Nothing then
                                        ( generics, unsavedBody name )

                                    else
                                        ( generics, body )
                                )
                                m.types
                    }
                )
                written
    in
    case ( splitName options.model, splitName options.msg, splitName options.config ) of
        ( Just modelKey, Just msgKey, Just configKey ) ->
            if List.isEmpty lazyErrors && List.isEmpty unsavedLargeData && List.isEmpty nestedLargeData && List.isEmpty answerLargeData then
                next options modules modelKey msgKey configKey

            else
                Err (lazyErrors ++ unsavedLargeData ++ nestedLargeData ++ answerLargeData)

        _ ->
            Err [ "--model, --msg and --config must each be Module.name" ]


generateWith : Options -> Dict String Module -> Key -> Key -> Key -> Result (List String) { files : List SourceFile, warnings : List String }
generateWith options modules modelKey msgKey configKey =
    let
        defs =
            allDefs modules

        used =
            usedParams defs

        versions =
            frozenVersions modules modelKey

        -- The running build's types frozen on the computer, for a one-off migration
        -- (`freezeLocal`), if there are.
        local =
            if Dict.member (localKey modelKey) defs then
                Just (localKey modelKey)

            else
                Nothing

        frozenRoots =
            List.map (\k -> ( frozenKey k modelKey, keyName (frozenKey k modelKey) )) versions
                ++ (Maybe.map (\k -> [ ( k, keyName k ), ( localNewKey modelKey, keyName (localNewKey modelKey) ) ]) local |> Maybe.withDefault [])

        rootErrors =
            [ ( "--model", modelKey ), ( "--msg", msgKey ) ]
                |> List.filterMap
                    (\( flag, key ) ->
                        case Dict.get key defs of
                            Nothing ->
                                Just (flag ++ ": there is no type " ++ keyName key ++ " in the source files")

                            Just def ->
                                if List.isEmpty def.generics then
                                    Nothing

                                else
                                    Just (flag ++ ": " ++ keyName key ++ " can't have type variables")
                    )

        stubs =
            codecStubs modules

        stubRoots =
            stubs
                |> List.concatMap
                    (\( m, stub ) ->
                        walk defs used (m.name ++ "." ++ stub.name) stub.ty ( [], [] ) |> Tuple.first
                    )

        stubErrors =
            stubs
                |> List.concatMap
                    (\( m, stub ) ->
                        (walk defs used (m.name ++ "." ++ stub.name) stub.ty ( [], [] ) |> Tuple.second)
                            ++ (if stub.kind == Unknown then
                                    [ m.name ++ "." ++ stub.name ++ ": a function in " ++ codecsModule ++ " must be a `T -> Wire.Value` or a `Wire.Decoder T`" ]

                                else
                                    []
                               )
                    )

        -- The Model's types get codecs for snapshots, and the codecs module's get
        -- Lamdera's: a type in both gets both.
        ( snapshotReached, snapshotErrors ) =
            reach defs used (( modelKey, keyName modelKey ) :: frozenRoots) Set.empty stubErrors

        ( lamderaReached, reachErrors ) =
            reach defs used stubRoots Set.empty snapshotErrors

        reached =
            Set.union snapshotReached lamderaReached

        clashes =
            [ options.entry, largeDataModule, fuzzModule, assetGenModule ]
                |> List.filter (\name -> Dict.member name modules)
                |> List.map (\name -> "there is already a module called " ++ name ++ ", and tools/wire writes one with that name")

        ( assets, assetProblems ) =
            assetsIn options modules

        -- Without the asset modules, the types of the assets kept (see keptAssetErrors).
        rootAssets =
            if Set.isEmpty options.assets then
                List.map
                    (\( where_, ty, _ ) ->
                        { moduleName = String.dropLeft (String.length assetsPrefix + 1) (String.join "." (List.reverse (List.drop 1 (List.reverse (String.split "." where_)))))
                        , name = String.split "." where_ |> List.reverse |> List.head |> Maybe.withDefault where_
                        , ty = ty
                        }
                    )
                    (keptAssets modules)

            else
                assets

        assetRoots =
            List.concatMap (\a -> walk defs used (a.moduleName ++ "." ++ a.name) a.ty ( [], [] ) |> Tuple.first) rootAssets

        ( assetReached, assetErrors ) =
            reach defs used assetRoots Set.empty (List.concatMap (\a -> walk defs used (a.moduleName ++ "." ++ a.name) a.ty ( [], [] ) |> Tuple.second) rootAssets)

        keptErrors =
            if Set.isEmpty options.assets then
                keptAssetErrors modules defs used

            else
                []
    in
    if not (List.isEmpty (rootErrors ++ clashes ++ assetProblems ++ keptErrors)) then
        Err (rootErrors ++ clashes ++ assetProblems ++ keptErrors)

    else if not (List.isEmpty (reachErrors ++ assetErrors)) then
        Err (List.reverse reachErrors ++ List.reverse assetErrors)

    else if local /= Nothing && not (Dict.member localMigrationModule modules && Dict.member (localNewKey modelKey) defs) then
        Err [ "there are types frozen on the computer (Evergreen.Local), but no migration from them (" ++ localMigrationModule ++ ") or no copy of the new ones (Evergreen.LocalNew)." ]

    else
        case
            if local == Nothing then
                versionCheck options modules defs used modelKey versions

            else
                -- A build made on the computer with a migration of its own: its types
                -- needn't be the newest version's, and it is called that version still.
                Result.map (\_ -> []) (versionCheck { options | draft = True } modules defs used modelKey versions)
        of
            Err problems ->
                Err problems

            Ok warnings ->
                let
                    largeData =
                        largeDataPlan modules defs used modelKey versions local (not (List.isEmpty warnings)) snapshotReached
                in
                case largeData.errors of
                    (_ :: _) as problems ->
                        Err problems

                    [] ->
                        generateFiles options modules defs used modelKey msgKey configKey versions local warnings stubs (Set.union snapshotReached assetReached) lamderaReached largeData rootAssets


{-| The rest of `generateWith`, once the types are known to be savable.
-}
generateFiles :
    Options
    -> Dict String Module
    -> Dict Key Def
    -> Dict Key (List Bool)
    -> Key
    -> Key
    -> Key
    -> List Int
    -> Maybe Key
    -> List String
    -> List ( Module, Stub )
    -> Set Key
    -> Set Key
    -> LargeDataPlan
    -> List Asset
    -> Result (List String) { files : List SourceFile, warnings : List String }
generateFiles options modules defs used modelKey msgKey configKey versions local warnings stubs snapshotReached lamderaReached largeData assets =
    let
        reached =
            Set.union snapshotReached lamderaReached

        reachedDefs =
            reached |> Set.toList |> List.filterMap (\key -> Dict.get key defs)

        graph =
            reachedDefs
                |> List.map (\def -> ( ( def.moduleName, def.name ), userRefs defs (bodyTypes def.body) ))
                |> Dict.fromList

        ctx =
            { defs = defs
            , used = used
            , graph = graph
            , lamdera = False
            , formats = largeData.formats
            , loaders = Set.fromList (List.map .key largeData.loaders)
            }

        lamderaCtx =
            { ctx | lamdera = True }

        byModule =
            List.foldl
                (\def acc ->
                    let
                        key =
                            ( def.moduleName, def.name )

                        flavours =
                            (if Set.member key snapshotReached then
                                [ ( ctx, def ) ]

                             else
                                []
                            )
                                ++ (if Set.member key lamderaReached then
                                        [ ( lamderaCtx, def ) ]

                                    else
                                        []
                                   )
                    in
                    Dict.update def.moduleName (\ds -> Just (flavours ++ Maybe.withDefault [] ds)) acc
                )
                Dict.empty
                reachedDefs

        outputs =
            modules
                |> Dict.values
                |> List.map
                    (\m ->
                        if m.name == codecsModule then
                            { path = m.path, source = writeStubs lamderaCtx m (List.filterMap (\( sm, stub ) -> ifSame sm m stub) stubs) }

                        else
                            case Dict.get m.name byModule of
                                Just ds ->
                                    { path = m.path, source = addToModule m (List.sortBy (\( c, d ) -> ( d.name, codecPrefix c )) ds) }

                                Nothing ->
                                    { path = m.path, source = m.source }
                    )

        modelShape =
            rootShape defs used identity modelKey

        -- The entry module's shapes: the structure, which a snapshot must
        -- have (see Persist.elm), and the shape with names, which a
        -- snapshot made before there were structures must have.
        entryShape key rename =
            rootStructure defs used key ++ "\n" ++ rootShape defs used rename key

        frozenShapes =
            List.map (\k -> ( k, entryShape (frozenKey k modelKey) unfreezeAny )) versions

        shapes =
            { model = entryShape modelKey identity
            , named = modelShape
            , structure = rootStructure defs used modelKey
            , versions =
                if List.isEmpty warnings then
                    frozenShapes

                else
                    frozenShapes ++ [ ( draftVersion versions, entryShape modelKey identity ) ]
            , draft = not (List.isEmpty warnings)
            , local = Maybe.map (\k -> entryShape k unfreezeAny) local
            }

        -- Whether this build's types are the newest version's (they needn't be
        -- with a migration made on the computer): host/init/src/build.rs.
        typesChanged =
            case List.maximum versions of
                Just latest ->
                    rootStructure defs used modelKey /= rootStructure defs used (frozenKey latest modelKey)

                Nothing ->
                    True
    in
    Ok
        { files =
            List.filter (\f -> f.path /= modelTreePath && not (isAssetOutput f.path && not (List.isEmpty assets))) outputs
                ++ [ { path = modelTreePath, source = modelTreeModule modules defs used modelKey }
                   , { path = String.replace "." "/" options.entry ++ ".elm"
                     , source = entryModule options configKey modelKey msgKey shapes
                     }
                   , { path = largeDataModule ++ ".elm", source = largeDataFile largeData }
                   , { path = fuzzModule ++ ".elm", source = fuzzFile ctx modules snapshotReached versions modelKey }
                   ]
                ++ assetFiles options ctx modules (not (Set.isEmpty options.assets)) assets
                ++ [ { path = "model-shape", source = modelShapeFile shapes shapes.named }
                   , { path = "model-structure", source = modelShapeFile shapes shapes.structure }
                   , { path = "version-structures", source = versionStructuresFile (List.map (\k -> ( k, rootStructure defs used (frozenKey k modelKey) )) versions) }
                   ]
                ++ (case local of
                        Just k ->
                            [ { path = "local-structure", source = rootStructure defs used k ++ "\n" }
                            , { path = "types-changed"
                              , source =
                                    if typesChanged then
                                        "yes\n"

                                    else
                                        "no\n"
                              }
                            ]

                        Nothing ->
                            []
                   )
        , warnings = warnings
        }


type alias LargeDataPlan =
    { formats : LargeDataFormats
    , errors : List String

    -- For each LargeData value type of this build's types that older files can be of:
    -- each older format, with the steps that bring such a file up to this build's.
    , loaders : List { key : Key, formats : List ( Int, List LargeDataStep ) }
    }


{-| One version's migration of a LargeData value type, done on its encoded bytes: decoded
as `from` saves it, migrated by `migration`, encoded as `to` saves it.
-}
type alias LargeDataStep =
    { from : String, to : String, migration : String }


{-| What LargeData needs from the frozen versions. A LargeData's file names the format it
was written in (`moduleFormat`); a build reads an older one with the decoder of the
types that wrote it and the migrations since, one version at a time, when the value is
first used. A version whose copy of the value's type is the one before's (a shared
module) needs no step, nor does one whose type has the same structure as the one
before's and whose migration module has no function for it; otherwise its migration
module must expose the type's function (`make migration` writes it so). With a
migration made on the computer, the running build's types (Evergreen.Local) come after
the newest version, and its migration (Evergreen.Migrate.Local) is the last step. So a
LargeData's value type must be one of the program's types by name, or a type with none
of them in it (Bytes, say).
-}
largeDataPlan : Dict String Module -> Dict Key Def -> Dict Key (List Bool) -> Key -> List Int -> Maybe Key -> Bool -> Set Key -> LargeDataPlan
largeDataPlan modules defs used modelKey versions local draft snapshotReached =
    let
        formatOf key =
            formatHash (rootStructure defs used key)

        formats =
            { current = formatOf modelKey
            , local = Maybe.map formatOf local |> Maybe.withDefault 0
            , versions = versions |> List.map (\k -> ( k, formatOf (frozenKey k modelKey) )) |> Dict.fromList
            }

        items =
            snapshotReached
                |> Set.toList
                |> List.filter (\( moduleName, _ ) -> not (isFrozen moduleName))
                |> List.filterMap (\key -> Dict.get key defs |> Maybe.map (\def -> ( key, def )))
                |> List.concatMap (\( key, def ) -> bodyTypes def.body |> List.concatMap largeDataItems |> List.map (\item -> ( key, item )))
                |> List.filter (\( _, item ) -> not (List.isEmpty (programTypesIn defs item)))

        named =
            items
                |> List.filterMap
                    (\( _, item ) ->
                        case item of
                            TNamed key [] ->
                                if Maybe.map .generics (Dict.get key defs) == Just [] then
                                    Just key

                                else
                                    Nothing

                            _ ->
                                Nothing
                    )
                |> Set.fromList
                |> Set.toList

        errors =
            items
                |> List.filter
                    (\( _, item ) ->
                        case item of
                            TNamed key [] ->
                                not (List.member key named)

                            _ ->
                                True
                    )
                |> List.map
                    (\( key, item ) ->
                        keyName key
                            ++ " has a LargeData of "
                            ++ renderTy keyName False item
                            ++ ": a LargeData's value must be one of the program's types by name, with no type variables (a type alias or custom type), or a type with none of the program's types in it, so that its migrations can be found"
                    )

        reachedFrom root =
            reach defs used [ ( root, keyName root ) ] Set.empty [] |> Tuple.first

        homesFrom root =
            reachedFrom root
                |> Set.toList
                |> List.map (\( m, _ ) -> ( unfreezeAny m, m ))
                |> Dict.fromList

        -- The LargeData value types a version's Model has (by their current names):
        -- only those can have files of its format.
        largeDataIn root =
            reachedFrom root
                |> Set.toList
                |> List.filterMap (\key -> Dict.get key defs)
                |> List.concatMap (\def -> bodyTypes def.body |> List.concatMap largeDataItems)
                |> List.filterMap
                    (\item ->
                        case item of
                            TNamed ( moduleName, name ) [] ->
                                Just ( unfreezeAny moduleName, name )

                            _ ->
                                Nothing
                    )
                |> Set.fromList

        stage root format migration =
            { format = format, homes = homesFrom root, largeData = largeDataIn root, migration = migration }

        -- The types a file can have been written by, oldest first: each with its
        -- format, where it has each module, and the migration module that leads to it.
        stages =
            if List.isEmpty named then
                []

            else
                List.map (\k -> stage (frozenKey k modelKey) (Dict.get k formats.versions |> Maybe.withDefault 0) (Just (migrationModule k))) versions
                    ++ (case local of
                            Just localModel ->
                                [ stage localModel formats.local Nothing
                                , stage (localNewKey modelKey) formats.current (Just localMigrationModule)
                                ]

                            Nothing ->
                                []
                       )

        homeIn st ( moduleName, name ) =
            Dict.get moduleName st.homes
                |> Maybe.andThen
                    (\home ->
                        if Dict.member ( home, name ) defs then
                            Just home

                        else
                            Nothing
                    )

        -- The step into `stage` for `key`: Just Nothing when none is needed.
        stepInto key before into =
            case ( homeIn before key, homeIn into key ) of
                ( Just from, Just to ) ->
                    let
                        exposed =
                            into.migration
                                |> Maybe.andThen (\name -> Dict.get name modules)
                                |> Maybe.map (\mm -> exposesValue mm (migrateName key))
                                |> Maybe.withDefault False
                    in
                    if from == to then
                        Just Nothing

                    else if exposed then
                        Just (Just { from = from, to = to, migration = Maybe.withDefault "" into.migration ++ "." ++ migrateName key })

                    else if rootStructure defs used ( from, Tuple.second key ) == rootStructure defs used ( to, Tuple.second key ) then
                        Just Nothing

                    else
                        Nothing

                _ ->
                    Nothing

        -- From the newest stage back, while each can be brought up to the newest:
        -- each stage's format and steps.
        formatsOf key =
            let
                go later after acc =
                    case later of
                        into :: before :: rest ->
                            case stepInto key before into of
                                Just s ->
                                    let
                                        steps =
                                            List.filterMap identity [ s ] ++ after
                                    in
                                    go (before :: rest)
                                        steps
                                        (if Set.member key before.largeData then
                                            ( before.format, steps ) :: acc

                                         else
                                            acc
                                        )

                                Nothing ->
                                    acc

                        _ ->
                            acc

                newestFirst =
                    List.reverse stages

                own =
                    case newestFirst of
                        newest :: _ ->
                            if Set.member key newest.largeData && draft then
                                -- A draft reads the newest version's files as its own, as it
                                -- does that version's Model (see ElmOs.migrate).
                                [ ( newest.format, [] ) ]

                            else
                                []

                        [] ->
                            []
            in
            case newestFirst of
                newest :: _ ->
                    if homeIn newest key == Nothing then
                        []

                    else
                        (own ++ List.reverse (go newestFirst [] []))
                            |> List.filter (\( format, _ ) -> format /= formats.current)
                            |> dedupeFormats

                [] ->
                    []

        -- A step that is needed but missing: files of the versions before it couldn't be read.
        missingSteps =
            named
                |> List.concatMap
                    (\key ->
                        let
                            go earlier later =
                                case later of
                                    before :: into :: rest ->
                                        let
                                            hasFiles =
                                                List.any (\st -> Set.member key st.largeData) (before :: earlier)
                                        in
                                        (case ( hasFiles, homeIn before key, homeIn into key ) of
                                            ( True, Just _, Just _ ) ->
                                                if stepInto key before into == Nothing then
                                                    [ Maybe.withDefault "the migration" into.migration
                                                        ++ " must expose "
                                                        ++ migrateName key
                                                        ++ ": "
                                                        ++ keyName key
                                                        ++ " changed, and older versions' LargeData files of it are migrated by it when they are first read"
                                                    ]

                                                else
                                                    []

                                            _ ->
                                                []
                                        )
                                            ++ go (before :: earlier) (into :: rest)

                                    _ ->
                                        []
                        in
                        go [] stages
                    )
    in
    { formats = formats
    , errors = errors ++ missingSteps
    , loaders =
        named
            |> List.map (\key -> { key = key, formats = formatsOf key })
            |> List.filter (\loader -> not (List.isEmpty loader.formats))
    }


{-| The first of each format.
-}
dedupeFormats : List ( Int, a ) -> List ( Int, a )
dedupeFormats list =
    List.foldl
        (\( format, x ) ( seen, acc ) ->
            if Set.member format seen then
                ( seen, acc )

            else
                ( Set.insert format seen, ( format, x ) :: acc )
        )
        ( Set.empty, [] )
        list
        |> Tuple.second
        |> List.reverse


{-| The text of `largeDataModule`.
-}
largeDataFile : LargeDataPlan -> String
largeDataFile plan =
    let
        stepCode ( moduleName, name ) st =
            "Maybe.andThen (\\b -> Wire.fromBytes "
                ++ st.from
                ++ ".w3_decode_"
                ++ name
                ++ " b |> Maybe.map (\\v -> Wire.toBytes ("
                ++ st.to
                ++ ".w3_encode_"
                ++ name
                ++ " ("
                ++ st.migration
                ++ " v))))"

        loaderCode loader =
            loaderName loader.key
                ++ " : Int -> Maybe (Bytes -> Maybe Bytes)\n"
                ++ loaderName loader.key
                ++ " version =\n    case version of\n"
                ++ String.concat
                    (List.map
                        (\( k, steps ) ->
                            "        "
                                ++ String.fromInt k
                                ++ " ->\n            "
                                ++ (if List.isEmpty steps then
                                        "Just Just"

                                    else
                                        "Just (\\bytes -> Just bytes"
                                            ++ String.concat (List.map (\st -> " |> " ++ stepCode loader.key st) steps)
                                            ++ ")"
                                   )
                                ++ "\n\n"
                        )
                        loader.formats
                    )
                ++ "        _ ->\n            Nothing"

        names =
            List.map (.key >> loaderName) plan.loaders

        imported =
            plan.loaders
                |> List.concatMap (\l -> List.concatMap (\( _, steps ) -> List.concatMap (\st -> [ st.from, st.to, String.join "." (List.reverse (List.drop 1 (List.reverse (String.split "." st.migration)))) ]) steps) l.formats)
                |> Set.fromList
                |> Set.toList
    in
    String.join "\n"
        ([ "module " ++ largeDataModule ++ " exposing (" ++ String.join ", " ("none" :: names) ++ ")"
         , ""
         , "{-| Written by tools/wire: how to bring a LargeData file that an older version of the"
         , "Model's types wrote up to this version (Wire.decodeLargeData)."
         , "-}"
         , ""
         , "import Bytes exposing (Bytes)"
         ]
            ++ List.map (\m -> "import " ++ m) imported
            ++ [ "import Wire", "", "", "none : ()", "none =", "    ()" ]
            ++ List.concatMap (\l -> [ "", "", loaderCode l ]) plan.loaders
            ++ [ "" ]
        )



-- ASSETS


{-| A value of an asset module: a module in elm/assets, whose exposed values are made
when Elm OS is built, not when it runs. tools/wire writes `Assets.<Module>`, with each
as a `LargeData` of its type, which reads it from a file of the build's when it is
first used (Wire.asset), and AssetGen.elm, which `make` runs (in Node) to make the
values and write those files; the keys it gives are AssetKeys.elm's, the next time
tools/wire runs. So the values, and the code and files (AssetFiles) they are made
from, are never in the program itself.
-}
type alias Asset =
    { moduleName : String, name : String, ty : Ty }


assetsPrefix : String
assetsPrefix =
    "Assets"


assetGenModule : String
assetGenModule =
    "AssetGen"


assetKeysModule : String
assetKeysModule =
    "AssetKeys"


{-| The asset modules' exposed values, and what's wrong with them.
-}
assetsIn : Options -> Dict String Module -> ( List Asset, List String )
assetsIn options modules =
    let
        assetModules =
            modules |> Dict.values |> List.filter (\m -> Set.member m.path options.assets)

        names =
            Set.fromList (List.map .name assetModules)

        ofModule m =
            let
                exposed name =
                    case Syntax.exposingList (Syntax.value m.file.moduleDefinition) of
                        All _ ->
                            True

                        Explicit items ->
                            List.any (\item -> Syntax.value item == FunctionExpose name) items

                imports =
                    m.file.imports
                        |> List.map (\i -> String.join "." (Syntax.value (Syntax.value i).moduleName))
                        |> List.filter (\i -> String.startsWith (assetsPrefix ++ ".") i || i == assetKeysModule)
                        |> List.map (\i -> m.path ++ ": an asset module can't import " ++ i ++ ": assets are made before the program, from the program's other modules and elm/assets/files")

                values =
                    m.file.declarations
                        |> List.filterMap
                            (\decl ->
                                case Syntax.value decl of
                                    FunctionDeclaration f ->
                                        let
                                            name =
                                                Syntax.value (Syntax.value f.declaration).name

                                            where_ =
                                                m.name ++ "." ++ name
                                        in
                                        if not (exposed name) then
                                            Nothing

                                        else
                                            case f.signature of
                                                Nothing ->
                                                    Just (Err (where_ ++ ": an asset needs a type annotation"))

                                                Just sig ->
                                                    let
                                                        ty =
                                                            canonical m (Syntax.value (Syntax.value sig).typeAnnotation)
                                                    in
                                                    if not (Set.isEmpty (tyVars ty)) then
                                                        Just (Err (where_ ++ ": an asset's type can't have type variables"))

                                                    else if mentionsLargeData ty then
                                                        Just (Err (where_ ++ ": an asset is a LargeData already, so it can't have one in it"))

                                                    else
                                                        Just (Ok { moduleName = m.name, name = name, ty = ty })

                                    _ ->
                                        Nothing
                            )
            in
            ( List.filterMap Result.toMaybe values
            , imports
                ++ List.filterMap
                    (\r ->
                        case r of
                            Err e ->
                                Just e

                            Ok _ ->
                                Nothing
                    )
                    values
            )

        results =
            List.map ofModule assetModules
    in
    ( List.concatMap Tuple.first results
    , List.concatMap Tuple.second results
        ++ (if Set.member assetGenModule names || Set.member assetKeysModule names then
                [ "an asset module can't be called " ++ assetGenModule ++ " or " ++ assetKeysModule ]

            else
                []
           )
    )


{-| Where tools/wire writes elm/src's copies of the Assets.* modules (`assetFiles`), in its
output (tools/assets/step.sh copies them to elm/src).
-}
assetsInSrc : String
assetsInSrc =
    "AssetsInSrc/"


{-| Whether a file is one `assetFiles` writes: their copies in elm/src (checked in, like
ModelTree.elm, so elm-review and the Code app see them) are replaced.
-}
isAssetOutput : String -> Bool
isAssetOutput path =
    String.startsWith (assetsPrefix ++ "/") path || path == assetKeysModule ++ ".elm" || path == assetGenModule ++ ".elm"


{-| The keys in the AssetKeys.elm among the sources (elm/src's), by name: what a build
that doesn't run AssetGen.elm (the Code app's on the computer, when the assets haven't
changed) goes by.
-}
sourceAssetKeys : Dict String Module -> Dict String String
sourceAssetKeys modules =
    case Dict.get assetKeysModule modules of
        Just m ->
            m.source
                |> String.lines
                |> List.foldl
                    (\line ( pending, acc ) ->
                        case ( pending, String.words line ) of
                            ( _, [ name, "=" ] ) ->
                                ( Just name, acc )

                            ( Just name, [ literal ] ) ->
                                if String.startsWith "\"" literal && String.endsWith "\"" literal then
                                    ( Nothing, Dict.insert name (String.slice 1 -1 literal) acc )

                                else
                                    ( Nothing, acc )

                            _ ->
                                ( Nothing, acc )
                    )
                    ( Nothing, Dict.empty )
                |> Tuple.second

        Nothing ->
            Dict.empty


{-| A hash of an asset's type's structure (as `rootStructure`'s, so not of the names of
its types), which the module tools/wire writes for it records: a build without the asset
modules (the Code app's, on the computer) keeps the assets it was given, so their types
mustn't have changed (`keptAssetErrors`).
-}
assetStructure : Dict Key Def -> Dict Key (List Bool) -> Ty -> Int
assetStructure defs used ty =
    let
        order =
            structureOrder defs used (namedIn ty) Set.empty []

        index =
            order |> List.indexedMap (\i k -> ( k, "@" ++ String.fromInt i )) |> Dict.fromList

        name k =
            Dict.get k index |> Maybe.withDefault (keyName k)
    in
    formatHash
        (renderTy name False ty
            ++ ";"
            ++ String.join ";" (List.map (\k -> Dict.get k defs |> Maybe.map (shapeWith used name byName) |> Maybe.withDefault "?") order)
        )


{-| In a build without the asset modules, the assets' modules (Assets.*, as a build with
them wrote them) whose types have changed since: their files were made with the old ones.
-}
keptAssetErrors : Dict String Module -> Dict Key Def -> Dict Key (List Bool) -> List String
keptAssetErrors modules defs used =
    keptAssets modules
        |> List.filterMap
            (\( where_, ty, recorded ) ->
                if recorded == Just (assetStructure defs used ty) then
                    Nothing

                else
                    Just (where_ ++ ": its type has changed since the assets were made, which a build here can't do yet: build it on a computer (make)")
            )


{-| The assets of the Assets.* modules among the sources: where each is, its type, and
the structure of the type it was made with.
-}
keptAssets : Dict String Module -> List ( String, Ty, Maybe Int )
keptAssets modules =
    modules
        |> Dict.values
        |> List.filter (\m -> String.startsWith (assetsPrefix ++ ".") m.name)
        |> List.concatMap
            (\m ->
                m.file.declarations
                    |> List.filterMap
                        (\decl ->
                            case Syntax.value decl of
                                FunctionDeclaration f ->
                                    f.signature
                                        |> Maybe.andThen
                                            (\sig ->
                                                let
                                                    name =
                                                        Syntax.value (Syntax.value sig).name

                                                    recorded =
                                                        m.source
                                                            |> String.split ("." ++ name ++ " (structure ")
                                                            |> List.drop 1
                                                            |> List.head
                                                            |> Maybe.andThen (String.split ")" >> List.head)
                                                            |> Maybe.andThen String.toInt
                                                in
                                                case canonical m (Syntax.value (Syntax.value sig).typeAnnotation) of
                                                    TNamed ( "LargeData", "LargeData" ) [ ty ] ->
                                                        Just ( m.name ++ "." ++ name, ty, recorded )

                                                    _ ->
                                                        Nothing
                                            )

                                _ ->
                                    Nothing
                        )
            )


tyVars : Ty -> Set String
tyVars ty =
    case ty of
        TVar v ->
            Set.singleton v

        TTuple items ->
            List.foldl (\t acc -> Set.union (tyVars t) acc) Set.empty items

        TRecord fields ->
            List.foldl (\( _, t ) acc -> Set.union (tyVars t) acc) Set.empty fields

        TNamed _ args ->
            List.foldl (\t acc -> Set.union (tyVars t) acc) Set.empty args

        _ ->
            Set.empty


{-| The name of an asset's key in AssetKeys.elm.
-}
assetKeyName : Asset -> String
assetKeyName a =
    "k_" ++ String.replace "." "_" a.moduleName ++ "_" ++ a.name


{-| `Assets.<Module>` for each asset module, AssetKeys.elm and AssetGen.elm (see `Asset`);
nothing when there are no assets. With `fresh` False, the assets are the ones elm/src's
Assets.* modules keep (`keptAssets`): no AssetGen.elm, as they aren't made again.

Each Assets.<Module> is written twice: as the program uses it, reading its values with
their types' decoders, and, under `assetsInSrc`, as elm/src's copy of it (checked in, so
the Code app's type checker and elm-review see the assets), which reads them with
`Wire.fail`, since those decoders are only in what tools/wire writes. Elm/src's copy is
never built: tools/wire always writes the program's from it.
-}
assetFiles : Options -> Ctx -> Dict String Module -> Bool -> List Asset -> List SourceFile
assetFiles options ctx modules fresh assets =
    if List.isEmpty assets then
        []

    else
        let
            candidates =
                Dict.keys modules ++ packageModules

            -- A module with no imports of its own, so `qualify` writes full names.
            writer name =
                Dict.values modules
                    |> List.head
                    |> Maybe.map
                        (\m ->
                            let
                                file =
                                    m.file
                            in
                            { m | name = name, file = { file | imports = [] } }
                        )

            byModule =
                assets
                    |> List.foldr (\a acc -> Dict.update a.moduleName (\l -> Just (a :: Maybe.withDefault [] l)) acc) Dict.empty
                    |> Dict.toList

            assetModule inSrc ( moduleName, values ) =
                let
                    name =
                        assetsPrefix ++ "." ++ moduleName

                    doc a =
                        "{-| elm/assets' "
                            ++ moduleName
                            ++ "."
                            ++ a.name
                            ++ " (structure "
                            ++ String.fromInt (assetStructure ctx.defs ctx.used a.ty)
                            ++ ").\n-}\n"

                    value a =
                        case writer name of
                            Just m ->
                                a.name
                                    ++ " : LargeData "
                                    ++ renderTy packageRef True a.ty
                                    ++ "\n"
                                    ++ a.name
                                    ++ " =\n    Wire.asset "
                                    ++ stringLiteral (largeDataTypeName a.ty)
                                    ++ " "
                                    ++ (if inSrc then
                                            "Wire.fail"

                                        else
                                            decFn ctx m ( name, "" ) 2 a.ty
                                       )
                                    ++ " "
                                    ++ assetKeysModule
                                    ++ "."
                                    ++ assetKeyName a

                            Nothing ->
                                ""

                    code =
                        String.join "\n\n\n" (List.map value values)

                    body =
                        String.join "\n\n\n" (List.map (\a -> doc a ++ value a) values)
                in
                { path =
                    (if inSrc then
                        assetsInSrc

                     else
                        ""
                    )
                        ++ String.replace "." "/" name
                        ++ ".elm"
                , source =
                    String.join "\n"
                        ([ "module " ++ name ++ " exposing (" ++ String.join ", " (List.map .name values) ++ ")"
                         , ""
                         , "{-| Written by tools/wire: the values of elm/assets' " ++ moduleName ++ ", made when the program was"
                         , "built, each read from its file the first time it is used."
                         , "-}"
                         , ""
                         ]
                            ++ List.map
                                (\i ->
                                    if i == "LargeData" then
                                        "import LargeData exposing (LargeData)"

                                    else
                                        "import " ++ i
                                )
                                (List.sort (Set.toList (Set.fromList ([ assetKeysModule, "LargeData", "Wire" ] ++ importsIn code candidates))))
                            ++ [ "", "", body, "" ]
                        )
                }

            fromSource =
                sourceAssetKeys modules

            keyOf a =
                case Dict.get (a.moduleName ++ "." ++ a.name) options.assetKeys of
                    Just key ->
                        key

                    Nothing ->
                        Dict.get (assetKeyName a) fromSource |> Maybe.withDefault ""

            keysFile =
                { path = assetKeysModule ++ ".elm"
                , source =
                    String.join "\n"
                        ([ "module " ++ assetKeysModule ++ " exposing (" ++ String.join ", " (List.map assetKeyName assets) ++ ")"
                         , ""
                         , "{-| Written by tools/wire: the keys of the assets' files, as AssetGen.elm gave them"
                         , "(empty before it has run)."
                         , "-}"
                         ]
                            ++ List.concatMap
                                (\a ->
                                    [ ""
                                    , ""
                                    , assetKeyName a ++ " : String"
                                    , assetKeyName a ++ " ="
                                    , "    " ++ stringLiteral (keyOf a)
                                    ]
                                )
                                assets
                            ++ [ "" ]
                        )
                }

            genLine a =
                case writer assetGenModule of
                    Just m ->
                        stringLiteral (a.moduleName ++ "." ++ a.name ++ " ")
                            ++ " ++ Wire.assetKey "
                            ++ stringLiteral (largeDataTypeName a.ty)
                            ++ " "
                            ++ String.fromInt (moduleFormat ctx m)
                            ++ " "
                            ++ encFn ctx m 2 a.ty
                            ++ " "
                            ++ decFn ctx m ( assetGenModule, "" ) 2 a.ty
                            ++ " "
                            ++ a.moduleName
                            ++ "."
                            ++ a.name

                    Nothing ->
                        ""

            genBody =
                "keys : List String\nkeys =\n    [ " ++ String.join "\n    , " (List.map genLine assets) ++ "\n    ]"

            genFile =
                { path = assetGenModule ++ ".elm"
                , source =
                    String.join "\n"
                        ([ "port module " ++ assetGenModule ++ " exposing (main)"
                         , ""
                         , "{-| Written by tools/wire: makes the values of the asset modules (elm/assets) and"
                         , "writes each to its file, in $ECO_LARGE_DATA_DIR (LargeData.store), then sends their"
                         , "keys, a line each (tools/assets/run.js, which `make` runs in Node)."
                         , "-}"
                         , ""
                         ]
                            ++ List.map (\i -> "import " ++ i) (List.sort (Set.toList (Set.fromList ("Wire" :: importsIn genBody (candidates ++ List.map .moduleName assets)))))
                            ++ [ ""
                               , ""
                               , "port assetKeys : String -> Cmd msg"
                               , ""
                               , ""
                               , "main : Program () () ()"
                               , "main ="
                               , "    Platform.worker"
                               , "        { init = \\_ -> ( (), assetKeys (String.join \"\\n\" keys) )"
                               , "        , update = \\_ model -> ( model, Cmd.none )"
                               , "        , subscriptions = \\_ -> Sub.none"
                               , "        }"
                               , ""
                               , ""
                               , genBody
                               , ""
                               ]
                        )
                }
        in
        List.map (assetModule False) byModule
            ++ List.map (assetModule True) byModule
            ++ keysFile
            :: (if fresh then
                    [ genFile ]

                else
                    []
               )



-- FUZZING


{-| The module tools/wire writes with random saved Models, as bytes, of this build's
types and of every frozen version's (`fuzzFile`), for elm/tests/WireFuzzTest.elm.
-}
fuzzModule : String
fuzzModule =
    "WireFuzz"


{-| The text of `fuzzModule`. For each type a Model is made of, `fz_<Module>_<Name> depth`
is a fuzzer of what its encoder writes, made without the type's values (so without its
constructors): the bytes are written the way the codecs write them, in the canonical
form a decoder and encoder give back unchanged (Dicts and Sets of at most one entry,
floats that aren't NaN, a LargeData as a key to a file of its value's bytes in a format
no version writes, so it is only passed on, never read). Past `fuzzDepth` levels, lists
are empty and a custom type picks only variants that don't lead back to it.
-}
fuzzFile : Ctx -> Dict String Module -> Set Key -> List Int -> Key -> String
fuzzFile ctx modules snapshotReached versions modelKey =
    let
        defs =
            snapshotReached
                |> Set.toList
                |> List.filterMap (\key -> Dict.get key ctx.defs)

        roots =
            List.map (\k -> ( Just k, frozenKey k modelKey )) versions ++ [ ( Nothing, modelKey ) ]

        projected =
            projections ctx versions modelKey

        imported =
            roots
                |> List.map (Tuple.second >> Tuple.first)
                |> Set.fromList
                |> Set.toList

        versionEntry ( version, ( moduleName, name ) ) =
            "    , { version = "
                ++ (case version of
                        Just k ->
                            "Just " ++ String.fromInt k

                        Nothing ->
                            "Nothing"
                   )
                ++ ", model = "
                ++ fuzzName ( moduleName, name )
                ++ " 0, roundTrip = \\saved -> Wire.fromBytes "
                ++ moduleName
                ++ ".w3_decode_"
                ++ name
                ++ " saved |> Maybe.map (\\v -> Wire.toBytes ("
                ++ moduleName
                ++ ".w3_encode_"
                ++ name
                ++ " v)), project = "
                ++ (case Maybe.andThen (\k -> Dict.get k projected.byVersion) version of
                        Just fn ->
                            "Just (\\saved -> Wire.fromBytes " ++ fn ++ " saved |> Maybe.map Wire.toBytes)"

                        Nothing ->
                            "Nothing"
                   )
                ++ " }"
    in
    String.join "\n"
        ([ "module " ++ fuzzModule ++ " exposing (Version, versions)"
         , ""
         , "{-| Written by tools/wire: random saved Models, as bytes (elm/tests/WireFuzzTest.elm)."
         , "-}"
         , ""
         , "import Bytes exposing (Bytes)"
         , "import Bytes.Decode"
         , "import Bytes.Encode"
         , "import Date"
         , "import Fuzz exposing (Fuzzer)"
         , "import Json.Encode"
         , "import LargeData"
         , "import Quantity"
         , "import Time"
         , "import Wire"
         ]
            ++ List.map (\m -> "import " ++ m) imported
            ++ [ ""
               , ""
               , "{-| A version's Model (`version` Nothing: this build's), its decoder and encoder one"
               , "after the other, and, when the next version only adds to its types, what brings"
               , "a Model of the next version back to it (leaving out what was added)."
               , "-}"
               , "type alias Version ="
               , "    { version : Maybe Int, model : Fuzzer Bytes.Encode.Encoder, roundTrip : Bytes -> Maybe Bytes, project : Maybe (Bytes -> Maybe Bytes) }"
               , ""
               , ""
               , "versions : List Version"
               , "versions ="
               , "    [ " ++ String.dropLeft 6 (String.join "\n" (List.map versionEntry roots))
               , "    ]"
               , ""
               , ""
               , "fuzzDepth : Int"
               , "fuzzDepth ="
               , "    " ++ String.fromInt 3
               , ""
               , ""
               , "decodeAll : List (Bytes.Decode.Decoder a) -> Bytes.Decode.Decoder (List a)"
               , "decodeAll decoders ="
               , "    List.foldr (Bytes.Decode.map2 (::)) (Bytes.Decode.succeed []) decoders"
               , ""
               , ""
               , "{-| Up to `most` items, none past `fuzzDepth`."
               , "-}"
               , "upTo : Int -> Int -> Fuzzer a -> Fuzzer (List a)"
               , "upTo depth most item ="
               , "    if depth >= fuzzDepth then"
               , "        Fuzz.constant []"
               , ""
               , "    else"
               , "        Fuzz.listOfLengthBetween 0 most item"
               , ""
               , ""
               , "items : Int -> Int -> Fuzzer Bytes.Encode.Encoder -> Fuzzer Bytes.Encode.Encoder"
               , "items depth most item ="
               , "    Fuzz.map (Wire.encodeList identity) (upTo depth most item)"
               , ""
               , ""
               , "{-| A type argument's fuzzer: Nothing when the type is used with Never there, so"
               , "nothing can be made of it."
               , "-}"
               , "present : Maybe (Fuzzer Bytes.Encode.Encoder) -> Fuzzer Bytes.Encode.Encoder"
               , "present fuzzer ="
               , "    Maybe.withDefault (Fuzz.invalid \"a value of type Never\") fuzzer"
               , ""
               , ""
               , "{-| `fuzzer`, unless one of `needs` is Nothing (a Never)."
               , "-}"
               , "when : List (Maybe (Fuzzer Bytes.Encode.Encoder)) -> Fuzzer Bytes.Encode.Encoder -> Maybe (Fuzzer Bytes.Encode.Encoder)"
               , "when needs fuzzer ="
               , "    case needs of"
               , "        [] ->"
               , "            Just fuzzer"
               , ""
               , "        (Just _) :: rest ->"
               , "            when rest fuzzer"
               , ""
               , "        Nothing :: _ ->"
               , "            Nothing"
               , ""
               , ""
               , "maybe : Int -> Fuzzer Bytes.Encode.Encoder -> Fuzzer Bytes.Encode.Encoder"
               , "maybe depth item ="
               , "    if depth >= fuzzDepth then"
               , "        Fuzz.constant (Wire.encodeMaybe identity Nothing)"
               , ""
               , "    else"
               , "        Fuzz.oneOf [ Fuzz.constant (Wire.encodeMaybe identity Nothing), Fuzz.map (Just >> Wire.encodeMaybe identity) item ]"
               , ""
               , ""
               , "result : Fuzzer Bytes.Encode.Encoder -> Fuzzer Bytes.Encode.Encoder -> Fuzzer Bytes.Encode.Encoder"
               , "result error value ="
               , "    Fuzz.oneOf [ Fuzz.map (Err >> Wire.encodeResult identity identity) error, Fuzz.map (Ok >> Wire.encodeResult identity identity) value ]"
               , ""
               , ""
               , "int : Fuzzer Int"
               , "int ="
               , "    Fuzz.oneOf [ Fuzz.intRange -1000 1000, Fuzz.intRange -1099511627776 1099511627776 ]"
               , ""
               , ""
               , "string : Fuzzer String"
               , "string ="
               , "    Fuzz.oneOf [ Fuzz.asciiStringOfLengthBetween 0 6, Fuzz.oneOfValues [ \"\", \"é\", \"日本\", \"😀 x\" ] ]"
               , ""
               , ""
               , "char : Fuzzer Char"
               , "char ="
               , "    Fuzz.oneOf [ Fuzz.asciiChar, Fuzz.oneOfValues [ 'é', '日', '😀' ] ]"
               , ""
               , ""
               , "bytes : Fuzzer Bytes"
               , "bytes ="
               , "    Fuzz.listOfLengthBetween 0 4 (Fuzz.intRange 0 255) |> Fuzz.map (List.map Bytes.Encode.unsignedInt8 >> Bytes.Encode.sequence >> Bytes.Encode.encode)"
               , ""
               , ""
               , "{-| A key to a file of `value`'s bytes, in format 1, which no version's types write:"
               , "the codecs only pass it on, without reading it."
               , "-}"
               , "largeData : Bytes.Encode.Encoder -> Bytes.Encode.Encoder"
               , "largeData value ="
               , "    let"
               , "        encoded ="
               , "            Bytes.Encode.encode value"
               , ""
               , "        key ="
               , "            LargeData.store \"WireFuzz\" 1 identity (Bytes.Decode.bytes (Bytes.width encoded)) (LargeData.set encoded)"
               , "    in"
               , "    Wire.encodeString (String.left 64 key ++ \"-u-0@1\")"
               ]
            ++ List.concatMap (\def -> [ "", "", fuzzDef ctx modules def ]) defs
            ++ List.concatMap (\fn -> [ "", "", fn ]) projected.functions
            ++ [ "" ]
        )


{-| For each frozen version whose next version only adds to its types (record fields,
variants), a decoder of the next version's saved Model that writes this version's: it
leaves out what was added, and fails on a value of an added variant. A migration that
only adds must give back everything it was given, so this brings its result back to its
input (elm/tests/WireFuzzTest.elm). Versions whose next changes a type otherwise have
none. Each pair of types is the old and new type of one name (`unfreezeAny`).
-}
projections : Ctx -> List Int -> Key -> { functions : List String, byVersion : Dict Int String }
projections ctx versions modelKey =
    let
        pairs =
            List.map2 Tuple.pair versions (List.drop 1 versions)
                |> List.filterMap
                    (\( old, new ) ->
                        let
                            oldKey =
                                frozenKey old modelKey

                            newKey =
                                frozenKey new modelKey
                        in
                        if additive ctx.defs [] (TNamed oldKey []) (TNamed newKey []) then
                            Just ( old, ( oldKey, newKey ) )

                        else
                            Nothing
                    )

        needed =
            pairs
                |> List.foldl (\( _, ( o, n ) ) acc -> projectionPairs ctx.defs ( o, n ) acc) []
    in
    { functions = List.map (projectionDef ctx) needed
    , byVersion = pairs |> List.map (\( old, keys ) -> ( old, projectionName keys )) |> Dict.fromList
    }


projectionName : ( Key, Key ) -> String
projectionName ( old, new ) =
    "pj_" ++ String.replace "." "_" (Tuple.first old) ++ "_" ++ Tuple.second old ++ "__" ++ String.replace "." "_" (Tuple.first new)


{-| Whether `new` holds everything `old` does: the same type, or the same name's type
with more record fields or variants (and each of the old ones' parts so too). `seen`:
the pairs being checked already (a recursive type).
-}
additive : Dict Key Def -> List ( Key, Key ) -> Ty -> Ty -> Bool
additive defs seen old new =
    case ( old, new ) of
        ( TVar a, TVar b ) ->
            a == b

        ( TUnit, TUnit ) ->
            True

        ( TTuple xs, TTuple ys ) ->
            List.length xs == List.length ys && List.all identity (List.map2 (additive defs seen) xs ys)

        ( TRecord xs, TRecord ys ) ->
            List.all
                (\( f, t ) ->
                    case List.filter (\( g, _ ) -> g == f) ys of
                        [ ( _, u ) ] ->
                            additive defs seen t u

                        _ ->
                            False
                )
                xs

        ( TNamed ok oargs, TNamed nk nargs ) ->
            List.length oargs
                == List.length nargs
                && List.all identity (List.map2 (additive defs seen) oargs nargs)
                && (if ok == nk || List.member ( ok, nk ) seen then
                        True

                    else
                        case ( Dict.get ok defs, Dict.get nk defs ) of
                            ( Just od, Just nd ) ->
                                unfreezeAny od.moduleName
                                    == unfreezeAny nd.moduleName
                                    && od.name
                                    == nd.name
                                    && od.generics
                                    == nd.generics
                                    && (case ( od.body, nd.body ) of
                                            ( Custom ovs, Custom nvs ) ->
                                                List.all
                                                    (\( c, ts ) ->
                                                        case List.filter (\( d, _ ) -> d == c) nvs of
                                                            [ ( _, us ) ] ->
                                                                List.length ts == List.length us && List.all identity (List.map2 (additive defs (( ok, nk ) :: seen)) ts us)

                                                            _ ->
                                                                False
                                                    )
                                                    ovs

                                            ( Alias ot, Alias nt ) ->
                                                additive defs (( ok, nk ) :: seen) ot nt

                                            _ ->
                                                False
                                       )

                            _ ->
                                False
                   )

        _ ->
            False


{-| The pairs of named types (old, new) a projection of `pair` needs, added to `acc`.
-}
projectionPairs : Dict Key Def -> ( Key, Key ) -> List ( Key, Key ) -> List ( Key, Key )
projectionPairs defs pair acc =
    if List.member pair acc then
        acc

    else
        case ( Dict.get (Tuple.first pair) defs, Dict.get (Tuple.second pair) defs ) of
            ( Just od, Just nd ) ->
                let
                    tyPairs =
                        case ( od.body, nd.body ) of
                            ( Custom ovs, Custom nvs ) ->
                                List.concatMap
                                    (\( c, ts ) ->
                                        List.filter (\( d, _ ) -> d == c) nvs
                                            |> List.concatMap (\( _, us ) -> List.map2 Tuple.pair ts us)
                                    )
                                    ovs

                            ( Alias ot, Alias nt ) ->
                                [ ( ot, nt ) ]

                            _ ->
                                []
                in
                List.foldl (\( t, u ) a -> List.foldl (projectionPairs defs) a (namedPairs t u)) (pair :: acc) tyPairs

            _ ->
                pair :: acc


{-| The pairs of named program types at the same places in `old` and `new`.
-}
namedPairs : Ty -> Ty -> List ( Key, Key )
namedPairs old new =
    case ( old, new ) of
        ( TTuple xs, TTuple ys ) ->
            List.concat (List.map2 namedPairs xs ys)

        ( TRecord xs, TRecord ys ) ->
            List.concatMap
                (\( g, u ) ->
                    case List.filter (\( f, _ ) -> f == g) xs of
                        [ ( _, t ) ] ->
                            namedPairs t u

                        _ ->
                            -- Added: read as it is, to be left out.
                            namedPairs u u
                )
                ys

        ( TNamed ok oargs, TNamed nk nargs ) ->
            (if Dict.member ok builtins then
                []

             else
                [ ( ok, nk ) ]
            )
                ++ List.concat (List.map2 namedPairs oargs nargs)

        _ ->
            []


projectionDef : Ctx -> ( Key, Key ) -> String
projectionDef ctx ( oldKey, newKey ) =
    case ( Dict.get oldKey ctx.defs, Dict.get newKey ctx.defs ) of
        ( Just od, Just nd ) ->
            let
                params =
                    usedOf ctx od

                name =
                    projectionName ( oldKey, newKey )

                signature =
                    name
                        ++ " : "
                        ++ String.concat (List.map (\_ -> "Bytes.Decode.Decoder Bytes.Encode.Encoder -> ") params)
                        ++ "Bytes.Decode.Decoder Bytes.Encode.Encoder"

                body =
                    case ( od.body, nd.body ) of
                        ( Custom ovs, Custom nvs ) ->
                            "Bytes.Decode.unsignedInt8\n        |> Bytes.Decode.andThen\n            (\\tag ->\n                case tag of\n"
                                ++ String.concat
                                    (List.map
                                        (\( c, us ) ->
                                            let
                                                newTag =
                                                    tagOf nvs c
                                            in
                                            case List.filter (\( d, _ ) -> d == c) ovs of
                                                [ ( _, ts ) ] ->
                                                    "                    "
                                                        ++ String.fromInt newTag
                                                        ++ " ->\n                        Bytes.Decode.map (Wire.encodeCustom "
                                                        ++ String.fromInt (tagOf ovs c)
                                                        ++ ") (decodeAll [ "
                                                        ++ String.join ", " (List.map2 (projTy ctx) ts us)
                                                        ++ " ])\n\n"

                                                _ ->
                                                    "                    "
                                                        ++ String.fromInt newTag
                                                        ++ " ->\n                        -- "
                                                        ++ c
                                                        ++ " was added.\n                        Bytes.Decode.fail\n\n"
                                        )
                                        nvs
                                    )
                                ++ "                    _ ->\n                        Bytes.Decode.fail\n            )"

                        ( Alias ot, Alias nt ) ->
                            projTy ctx ot nt

                        _ ->
                            "Bytes.Decode.fail"
            in
            signature ++ "\n" ++ name ++ String.concat (List.map (\g -> " pj_p_" ++ g) params) ++ " =\n    " ++ body

        _ ->
            ""


{-| A decoder of a saved `new` that writes it as a saved `old`.
-}
projTy : Ctx -> Ty -> Ty -> String
projTy ctx old new =
    let
        dec name =
            builtinCodec ctx name

        copy decode encode =
            "(Bytes.Decode.map " ++ encode ++ " " ++ decode ++ ")"
    in
    case ( old, new ) of
        ( TVar v, _ ) ->
            "pj_p_" ++ v

        ( TUnit, _ ) ->
            "(Bytes.Decode.succeed (Wire.encodeUnit ()))"

        ( TTuple xs, TTuple ys ) ->
            "(Bytes.Decode.map Bytes.Encode.sequence (decodeAll [ " ++ String.join ", " (List.map2 (projTy ctx) xs ys) ++ " ]))"

        ( TRecord xs, TRecord ys ) ->
            "(Bytes.Decode.map (List.filterMap identity >> Wire.encodeRecord) (decodeAll [ "
                ++ String.join ", "
                    (List.map
                        (\( g, u ) ->
                            case List.filter (\( f, _ ) -> f == g) xs of
                                [ ( _, t ) ] ->
                                    "Bytes.Decode.map Just " ++ projTy ctx t u

                                _ ->
                                    -- Added: read, and left out.
                                    "Bytes.Decode.map (\\_ -> Nothing) " ++ projTy ctx u u
                        )
                        (byName ys)
                    )
                ++ " ]))"

        ( TNamed ( "LargeData", "LargeData" ) _, _ ) ->
            copy "Wire.decodeString" "Wire.encodeString"

        ( TNamed ok oargs, TNamed nk nargs ) ->
            let
                pairs =
                    List.map2 Tuple.pair (dataArgs ctx.used ok oargs) (dataArgs ctx.used nk nargs)

                args =
                    List.map (\( t, u ) -> projTy ctx t u) pairs

                one =
                    List.head args |> Maybe.withDefault "Bytes.Decode.fail"
            in
            case ok of
                ( "Basics", "Int" ) ->
                    copy (dec "Wire.decodeInt") (dec "Wire.encodeInt")

                ( "Basics", "Float" ) ->
                    copy "Wire.decodeFloat" "Wire.encodeFloat"

                ( "Basics", "Bool" ) ->
                    copy "Wire.decodeBool" "Wire.encodeBool"

                ( "Basics", "Order" ) ->
                    copy "Wire.decodeOrder" "Wire.encodeOrder"

                ( "Basics", "Never" ) ->
                    "Bytes.Decode.fail"

                ( "String", "String" ) ->
                    copy "Wire.decodeString" "Wire.encodeString"

                ( "Char", "Char" ) ->
                    copy "Wire.decodeChar" "Wire.encodeChar"

                ( "Bytes", "Bytes" ) ->
                    copy "Wire.decodeBytes" "Wire.encodeBytes"

                ( "Date", "Date" ) ->
                    copy (dec "Wire.decodeDate") (dec "Wire.encodeDate")

                ( "Time", "Posix" ) ->
                    copy (dec "Wire.decodePosix") (dec "Wire.encodePosix")

                ( "Json.Encode", "Value" ) ->
                    copy "Wire.decodeJson" "Wire.encodeJson"

                ( "Json.Decode", "Value" ) ->
                    copy "Wire.decodeJson" "Wire.encodeJson"

                ( "Quantity", "Quantity" ) ->
                    case dataArgs ctx.used ok oargs of
                        [ TNamed ( "Basics", "Int" ) [] ] ->
                            copy ("(Wire.decodeQuantity " ++ dec "Wire.decodeInt" ++ ")") ("(Wire.encodeQuantity " ++ dec "Wire.encodeInt" ++ ")")

                        _ ->
                            copy "(Wire.decodeQuantity Wire.decodeFloat)" "(Wire.encodeQuantity Wire.encodeFloat)"

                ( "List", "List" ) ->
                    copy ("(Wire.decodeList " ++ one ++ ")") "(Wire.encodeList identity)"

                ( "Array", "Array" ) ->
                    copy ("(Wire.decodeList " ++ one ++ ")") "(Wire.encodeList identity)"

                ( "Set", "Set" ) ->
                    copy ("(Wire.decodeList " ++ one ++ ")") "(Wire.encodeList identity)"

                ( "SeqSet", "SeqSet" ) ->
                    copy ("(Wire.decodeList " ++ one ++ ")") "(Wire.encodeList identity)"

                ( "Dict", "Dict" ) ->
                    copy ("(Wire.decodeList (Bytes.Decode.map Bytes.Encode.sequence (decodeAll [ " ++ String.join ", " args ++ " ])))") "(Wire.encodeList identity)"

                ( "SeqDict", "SeqDict" ) ->
                    copy ("(Wire.decodeList (Bytes.Decode.map Bytes.Encode.sequence (decodeAll [ " ++ String.join ", " args ++ " ])))") "(Wire.encodeList identity)"

                ( "Kv", "Kv" ) ->
                    copy ("(Wire.decodeList (Bytes.Decode.map Bytes.Encode.sequence (decodeAll [ " ++ String.join ", " args ++ " ])))") "(Wire.encodeList identity)"

                ( "Maybe", "Maybe" ) ->
                    copy ("(Wire.decodeMaybe " ++ one ++ ")") "(Wire.encodeMaybe identity)"

                ( "Result", "Result" ) ->
                    case args of
                        [ e, a ] ->
                            copy ("(Wire.decodeResult " ++ e ++ " " ++ a ++ ")") "(Wire.encodeResult identity identity)"

                        _ ->
                            "Bytes.Decode.fail"

                _ ->
                    "(Bytes.Decode.succeed () |> Bytes.Decode.andThen (\\() -> " ++ projectionName ( ok, nk ) ++ String.concat (List.map (\a -> " " ++ a) args) ++ "))"

        _ ->
            "Bytes.Decode.fail"


fuzzName : Key -> String
fuzzName ( moduleName, name ) =
    "fz_" ++ String.replace "." "_" moduleName ++ "_" ++ name


fuzzDef : Ctx -> Dict String Module -> Def -> String
fuzzDef ctx modules def =
    let
        key =
            ( def.moduleName, def.name )

        params =
            usedOf ctx def

        signature =
            fuzzName key
                ++ " : Int -> "
                ++ String.concat (List.map (\_ -> "Maybe (Fuzzer Bytes.Encode.Encoder) -> ") params)
                ++ "Fuzzer Bytes.Encode.Encoder"

        unsaved =
            Dict.get def.moduleName modules
                |> Maybe.map (\m -> unsavedValue m def.name /= Nothing)
                |> Maybe.withDefault False

        -- Whether `ty` leads back to this type other than through something that can
        -- be empty (a list, a Maybe...).
        leadsBack ty =
            Set.toList (directRefs ty) |> List.any (\k -> k == key || Set.member key (reachableFrom ctx.graph k))

        body =
            case def.body of
                Custom variants ->
                    if unsaved then
                        "Fuzz.constant (Wire.encodeCustom 0 [])"

                    else
                        let
                            fuzzer ( ctor, tys ) =
                                if List.isEmpty tys then
                                    "Fuzz.constant (Wire.encodeCustom " ++ String.fromInt (tagOf variants ctor) ++ " [])"

                                else
                                    "Fuzz.map (Wire.encodeCustom " ++ String.fromInt (tagOf variants ctor) ++ ") (Fuzz.sequence [ " ++ String.join ", " (List.map (fuzzTy ctx) tys) ++ " ])"

                            -- A variant that holds a Never (such as `Lazy lazy` in an
                            -- `ElementFull Int Never`) has no values, so it is left out.
                            anyNeeds =
                                List.any (\( _, tys ) -> not (List.isEmpty (List.concatMap fuzzNeeds tys))) variants

                            variant ( ctor, tys ) =
                                if anyNeeds then
                                    case List.concatMap fuzzNeeds tys of
                                        [] ->
                                            "Just (" ++ fuzzer ( ctor, tys ) ++ ")"

                                        needs ->
                                            "when [ " ++ String.join ", " needs ++ " ] (" ++ fuzzer ( ctor, tys ) ++ ")"

                                else
                                    fuzzer ( ctor, tys )

                            oneOf list =
                                if anyNeeds then
                                    "Fuzz.oneOf (List.filterMap identity [ " ++ String.join ", " (List.map variant list) ++ " ])"

                                else
                                    "Fuzz.oneOf [ " ++ String.join ", " (List.map variant list) ++ " ]"

                            base =
                                List.filter (\( _, tys ) -> not (List.any leadsBack tys)) variants
                        in
                        if List.isEmpty base || List.length base == List.length variants then
                            oneOf variants

                        else
                            "if depth >= fuzzDepth then\n        "
                                ++ oneOf base
                                ++ "\n\n    else\n        "
                                ++ oneOf variants

                Alias ty ->
                    fuzzTy ctx ty
    in
    signature ++ "\n" ++ fuzzName key ++ " depth" ++ String.concat (List.map (\g -> " fz_p_" ++ g) params) ++ " =\n    " ++ body


{-| The program's types `ty` holds other than inside something that can be empty.
-}
directRefs : Ty -> Set Key
directRefs ty =
    case ty of
        TTuple items ->
            List.foldl (\t acc -> Set.union (directRefs t) acc) Set.empty items

        TRecord fields ->
            List.foldl (\( _, t ) acc -> Set.union (directRefs t) acc) Set.empty fields

        TNamed key args ->
            if List.member key emptyable then
                Set.empty

            else if Dict.member key builtins then
                List.foldl (\t acc -> Set.union (directRefs t) acc) Set.empty args

            else
                List.foldl (\t acc -> Set.union (directRefs t) acc) (Set.singleton key) args

        _ ->
            Set.empty


emptyable : List Key
emptyable =
    [ ( "List", "List" ), ( "Array", "Array" ), ( "Set", "Set" ), ( "Dict", "Dict" ), ( "SeqSet", "SeqSet" ), ( "SeqDict", "SeqDict" ), ( "Kv", "Kv" ), ( "Maybe", "Maybe" ) ]


reachableFrom : Dict Key (Set Key) -> Key -> Set Key
reachableFrom graph start =
    let
        go queue seen =
            case queue of
                [] ->
                    seen

                k :: rest ->
                    if Set.member k seen then
                        go rest seen

                    else
                        go (Set.toList (Dict.get k graph |> Maybe.withDefault Set.empty) ++ rest) (Set.insert k seen)
    in
    go (Set.toList (Dict.get start graph |> Maybe.withDefault Set.empty)) Set.empty


{-| What a value of `ty` can't be made without, as expressions of type
`Maybe (Fuzzer Bytes.Encode.Encoder)`: `Nothing` for a Never, and the fuzzer of each type
variable it holds (Nothing when the type is used with Never there). A List, a Maybe and
the like can be empty, and the program's own types are taken to have a variant without
it, so what they hold isn't counted.
-}
fuzzNeeds : Ty -> List String
fuzzNeeds ty =
    case ty of
        TVar v ->
            [ "fz_p_" ++ v ]

        TTuple items ->
            List.concatMap fuzzNeeds items

        TRecord fields ->
            List.concatMap (Tuple.second >> fuzzNeeds) fields

        TNamed ( "Basics", "Never" ) _ ->
            [ "Nothing" ]

        TNamed key args ->
            if List.member key emptyable then
                []

            else if Dict.member key builtins then
                List.concatMap fuzzNeeds args

            else
                []

        _ ->
            []


{-| A type argument passed on to a type's fuzzer: Nothing for a Never.
-}
fuzzArg : Ctx -> Ty -> String
fuzzArg ctx ty =
    case ty of
        TVar v ->
            "fz_p_" ++ v

        TNamed ( "Basics", "Never" ) _ ->
            "Nothing"

        _ ->
            "(Just " ++ fuzzTy ctx ty ++ ")"


{-| A fuzzer of what the codecs write for a `ty`, as an expression (with `depth` in scope).
-}
fuzzTy : Ctx -> Ty -> String
fuzzTy ctx ty =
    let
        enc name =
            builtinCodec ctx name

        args key list =
            dataArgs ctx.used key list

        -- A List, Maybe... of something that has no values is always empty.
        orEmpty items empty fuzzer =
            case List.concatMap fuzzNeeds items of
                [] ->
                    fuzzer

                needs ->
                    "(Maybe.withDefault (Fuzz.constant " ++ empty ++ ") (when [ " ++ String.join ", " needs ++ " ] " ++ fuzzer ++ "))"

        emptyList =
            "(Wire.encodeList identity [])"
    in
    case ty of
        TVar v ->
            "(present fz_p_" ++ v ++ ")"

        TNamed ( "Basics", "Never" ) _ ->
            "(present Nothing)"

        TUnit ->
            "(Fuzz.constant (Wire.encodeUnit ()))"

        TTuple items ->
            "(Fuzz.map Bytes.Encode.sequence (Fuzz.sequence [ " ++ String.join ", " (List.map (fuzzTy ctx) items) ++ " ]))"

        TRecord fields ->
            "(Fuzz.map Wire.encodeRecord (Fuzz.sequence [ " ++ String.join ", " (List.map (Tuple.second >> fuzzTy ctx) (byName fields)) ++ " ]))"

        TNamed ( "LargeData", "LargeData" ) [ item ] ->
            "(Fuzz.map largeData " ++ fuzzTy ctx item ++ ")"

        TNamed key list ->
            case ( key, args key list ) of
                ( ( "Basics", "Int" ), _ ) ->
                    "(Fuzz.map " ++ enc "Wire.encodeInt" ++ " int)"

                ( ( "Basics", "Float" ), _ ) ->
                    "(Fuzz.map Wire.encodeFloat Fuzz.niceFloat)"

                ( ( "Basics", "Bool" ), _ ) ->
                    "(Fuzz.map Wire.encodeBool Fuzz.bool)"

                ( ( "Basics", "Order" ), _ ) ->
                    "(Fuzz.map Wire.encodeOrder (Fuzz.oneOfValues [ LT, EQ, GT ]))"

                ( ( "String", "String" ), _ ) ->
                    "(Fuzz.map Wire.encodeString string)"

                ( ( "Char", "Char" ), _ ) ->
                    "(Fuzz.map Wire.encodeChar char)"

                ( ( "Bytes", "Bytes" ), _ ) ->
                    "(Fuzz.map Wire.encodeBytes bytes)"

                ( ( "Date", "Date" ), _ ) ->
                    "(Fuzz.map (Date.fromRataDie >> " ++ enc "Wire.encodeDate" ++ ") (Fuzz.intRange 1 800000))"

                ( ( "Time", "Posix" ), _ ) ->
                    "(Fuzz.map (Time.millisToPosix >> " ++ enc "Wire.encodePosix" ++ ") (Fuzz.intRange 0 4000000000000))"

                ( ( "Json.Encode", "Value" ), _ ) ->
                    "(Fuzz.map Wire.encodeJson (Fuzz.oneOfValues [ Json.Encode.null, Json.Encode.int 3, Json.Encode.string \"x\" ]))"

                ( ( "Json.Decode", "Value" ), _ ) ->
                    "(Fuzz.map Wire.encodeJson (Fuzz.oneOfValues [ Json.Encode.null, Json.Encode.int 3, Json.Encode.string \"x\" ]))"

                ( ( "Quantity", "Quantity" ), [ TNamed ( "Basics", "Int" ) [] ] ) ->
                    "(Fuzz.map (Quantity.unsafe >> Wire.encodeQuantity " ++ enc "Wire.encodeInt" ++ ") int)"

                ( ( "Quantity", "Quantity" ), _ ) ->
                    "(Fuzz.map (Quantity.unsafe >> Wire.encodeQuantity Wire.encodeFloat) Fuzz.niceFloat)"

                ( ( "List", "List" ), [ item ] ) ->
                    orEmpty [ item ] emptyList ("(items depth 2 " ++ fuzzTy ctx item ++ ")")

                ( ( "Array", "Array" ), [ item ] ) ->
                    orEmpty [ item ] emptyList ("(items depth 2 " ++ fuzzTy ctx item ++ ")")

                ( ( "Set", "Set" ), [ item ] ) ->
                    orEmpty [ item ] emptyList ("(items depth 1 " ++ fuzzTy ctx item ++ ")")

                ( ( "SeqSet", "SeqSet" ), [ item ] ) ->
                    orEmpty [ item ] emptyList ("(items depth 1 " ++ fuzzTy ctx item ++ ")")

                ( ( "Dict", "Dict" ), [ k, v ] ) ->
                    orEmpty [ k, v ] emptyList ("(items depth 1 (Fuzz.map Bytes.Encode.sequence (Fuzz.sequence [ " ++ fuzzTy ctx k ++ ", " ++ fuzzTy ctx v ++ " ])))")

                ( ( "SeqDict", "SeqDict" ), [ k, v ] ) ->
                    orEmpty [ k, v ] emptyList ("(items depth 1 (Fuzz.map Bytes.Encode.sequence (Fuzz.sequence [ " ++ fuzzTy ctx k ++ ", " ++ fuzzTy ctx v ++ " ])))")

                ( ( "Kv", "Kv" ), [ k, v ] ) ->
                    orEmpty [ k, v ] emptyList ("(items depth 1 (Fuzz.map Bytes.Encode.sequence (Fuzz.sequence [ " ++ fuzzTy ctx k ++ ", " ++ fuzzTy ctx v ++ " ])))")

                ( ( "Maybe", "Maybe" ), [ item ] ) ->
                    orEmpty [ item ] "(Wire.encodeMaybe identity Nothing)" ("(maybe depth " ++ fuzzTy ctx item ++ ")")

                ( ( "Result", "Result" ), [ e, a ] ) ->
                    "(result " ++ fuzzTy ctx e ++ " " ++ fuzzTy ctx a ++ ")"

                ( _, dataTys ) ->
                    if Dict.member key ctx.defs then
                        "(Fuzz.lazy (\\() -> " ++ fuzzName key ++ " (depth + 1)" ++ String.concat (List.map (\t -> " " ++ fuzzArg ctx t) dataTys) ++ "))"

                    else
                        "(Fuzz.invalid " ++ stringLiteral ("no fuzzer for " ++ keyName key) ++ ")"

        _ ->
            "(Fuzz.invalid \"a type that can't be saved\")"


{-| The text of `model-shape`, next to the generated modules: the version of the Model
this build saves (a draft's is the one after the newest frozen version) and the shape of
its types, one per line. Elm OS keeps it with each build (/etc/elmos/model-shape), so
a build made on the device (host/init/src/build.rs) can be refused when its Model isn't
of the same types as the running one's.

`model-structure` is the same with `rootStructure` in place of the shape. Builds made
before there was one have only `model-shape`, whose text (and what an Elm OS made
then expects of it) stays as it was. A build is refused only when its structure isn't
the running one's, so a type can move to another module.
-}
modelShapeFile : { a | versions : List ( Int, String ) } -> String -> String
modelShapeFile shapes shape =
    String.fromInt (List.map Tuple.first shapes.versions |> List.maximum |> Maybe.withDefault 0)
        ++ "\n"
        ++ shape
        ++ "\n"


{-| The text of `version-structures`: each frozen version's number and the structure of
its Model's types (`rootStructure`), a line each. host/init/src/build.rs reads it to tell
that a build made on the computer can carry the running build's Model over by the
frozen versions' migrations (the running build's types are those of a version here),
so it needs no migration made on the computer.
-}
versionStructuresFile : List ( Int, String ) -> String
versionStructuresFile versions =
    String.concat (List.map (\( k, structure ) -> String.fromInt k ++ " " ++ structure ++ "\n") versions)


allDefs : Dict String Module -> Dict Key Def
allDefs modules =
    modules
        |> Dict.values
        |> List.concatMap
            (\m ->
                m.types
                    |> Dict.toList
                    |> List.map
                        (\( name, ( generics, body ) ) ->
                            ( ( m.name, name ), { moduleName = m.name, name = name, generics = generics, body = body } )
                        )
            )
        |> Dict.fromList


splitName : String -> Maybe Key
splitName full =
    case List.reverse (String.split "." full) of
        name :: ((_ :: _) as moduleParts) ->
            Just ( String.join "." (List.reverse moduleParts), name )

        _ ->
            Nothing


keyName : Key -> String
keyName ( m, n ) =
    m ++ "." ++ n


{-| Whether `name` is a `LazyKey` that Lazy.elm wrote for `Ui.lazy`. Its arguments
are never saved: it is saved as `Restored`, the only variant the rest of wire sees, so
changing a `Ui.lazy` call never changes the Model's shape or needs a migration.
-}
isLazyKey : Module -> String -> Bool
isLazyKey m name =
    -- The first contains is a quick check on the source as it is: the second, on its
    -- words joined back up, is very slow in eco on a long module.
    name == "LazyKey" && String.contains "Restored" m.source && String.contains "type LazyKey = Restored" (String.join " " (String.words m.source))


{-| Types that are never saved, and what they come back as: `Ui.lazy`'s keys (see
`isLazyKey`), Ui's `LazyCache`, last frame's lazy elements, which would be big and
are only a cache, and `ImageCache.ImageCache`, where image chunks are in the image
texture, which is empty after a reboot. The rest of wire sees each as a type with one variant and nothing in
it (`unsavedBody`), so it has a fixed shape.
-}
unsavedValue : Module -> String -> Maybe String
unsavedValue m name =
    if isLazyKey m name then
        Just "Restored"

    else
        unsavedCache ( m.name, name )


{-| The caches that are never saved, and the empty one each starts as.
-}
unsavedCache : Key -> Maybe String
unsavedCache ( moduleName, name ) =
    if unfreezeAny moduleName == "Ui" && name == "LazyCache" then
        Just "noLazyCache"

    else if unfreezeAny moduleName == "ImageCache" && name == "ImageCache" then
        Just "empty"

    else if unfreezeAny moduleName == "TypeCheck" && name == "TypeCheckCache" then
        Just "emptyCache"

    else
        Nothing


bodyMentionsLargeData : Body -> Bool
bodyMentionsLargeData body =
    case body of
        Custom variants ->
            List.any (\( _, args ) -> List.any mentionsLargeData args) variants

        Alias ty ->
            mentionsLargeData ty


{-| The value types of the LargeData in a type.
-}
largeDataItems : Ty -> List Ty
largeDataItems ty =
    case ty of
        TNamed ( "LargeData", "LargeData" ) args ->
            args ++ List.concatMap largeDataItems args

        TNamed _ args ->
            List.concatMap largeDataItems args

        TTuple items ->
            List.concatMap largeDataItems items

        TRecord fields ->
            List.concatMap (Tuple.second >> largeDataItems) fields

        TVar _ ->
            []

        TUnit ->
            []

        TFunction ->
            []

        TExtensibleRecord ->
            []

        TUnknown _ ->
            []


{-| The named types a type mentions.
-}
namedIn : Ty -> List Key
namedIn ty =
    case ty of
        TNamed key args ->
            key :: List.concatMap namedIn args

        TTuple items ->
            List.concatMap namedIn items

        TRecord fields ->
            List.concatMap (Tuple.second >> namedIn) fields

        TVar _ ->
            []

        TUnit ->
            []

        TFunction ->
            []

        TExtensibleRecord ->
            []

        TUnknown _ ->
            []


{-| The program's own types (not packages') that a type mentions.
-}
programTypesIn : Dict Key Def -> Ty -> List Key
programTypesIn defs ty =
    namedIn ty |> List.filter (\key -> Dict.member key defs)


{-| The name a LargeData's value type is saved under (LargeData.store): files of the
same bytes but of other types are other values.
-}
largeDataTypeName : Ty -> String
largeDataTypeName ty =
    renderTy keyName False ty


{-| The module tools/wire writes with, for each LargeData value type of this build's
types, how to bring a file an older version wrote up to this version (`largeDataFile`).
-}
largeDataModule : String
largeDataModule =
    "WireLargeData"


loaderName : Key -> String
loaderName ( moduleName, name ) =
    "upgrade_" ++ String.replace "." "_" moduleName ++ "_" ++ name


mentionsLargeData : Ty -> Bool
mentionsLargeData ty =
    case ty of
        TNamed ( "LargeData", "LargeData" ) _ ->
            True

        TNamed _ args ->
            List.any mentionsLargeData args

        TTuple items ->
            List.any mentionsLargeData items

        TRecord fields ->
            List.any (Tuple.second >> mentionsLargeData) fields

        TVar _ ->
            False

        TUnit ->
            False

        TFunction ->
            False

        TExtensibleRecord ->
            False

        TUnknown _ ->
            False


unsavedBody : String -> Body
unsavedBody name =
    if name == "LazyCache" || name == "ImageCache" || name == "TypeCheckCache" then
        Custom [ ( "Empty", [] ) ]

    else
        Custom [ ( "Restored", [] ) ]



-- PARSING


parseFile : SourceFile -> Result String ( SourceFile, File )
parseFile sourceFile =
    case Syntax.parse sourceFile.source of
        Err at ->
            Err (sourceFile.path ++ ": couldn't parse it (line " ++ String.fromInt at.row ++ ", column " ++ String.fromInt at.column ++ ")")

        Ok file ->
            Ok ( sourceFile, file )


{-| A module's name, and the types it exposes.
-}
moduleExposes : File -> ( String, Set String )
moduleExposes file =
    let
        definition =
            Syntax.value file.moduleDefinition

        declared =
            file.declarations
                |> List.filterMap
                    (\decl ->
                        case Syntax.value decl of
                            CustomTypeDeclaration t ->
                                Just (Syntax.value t.name)

                            AliasDeclaration a ->
                                Just (Syntax.value a.name)

                            _ ->
                                Nothing
                    )
    in
    ( String.join "." (Syntax.moduleName definition)
    , case Syntax.exposingList definition of
        All _ ->
            Set.fromList declared

        Explicit items ->
            items
                |> List.filterMap
                    (\item ->
                        case Syntax.value item of
                            TypeOrAliasExpose n ->
                                Just n

                            TypeExpose t ->
                                Just t.name

                            _ ->
                                Nothing
                    )
                |> Set.fromList
    )


toModule : Dict String (Set String) -> ( SourceFile, File ) -> Module
toModule exposures ( { path, source }, file ) =
    let
        -- Resolving a name only needs to know which names the module's own
        -- types have, so they come first.
        names =
            file.declarations
                |> List.filterMap
                    (\decl ->
                        case Syntax.value decl of
                            CustomTypeDeclaration t ->
                                Just ( Syntax.value t.name, ( [], Custom [] ) )

                            AliasDeclaration a ->
                                Just ( Syntax.value a.name, ( [], Custom [] ) )

                            _ ->
                                Nothing
                    )
                |> Dict.fromList

        withNames =
            { name = String.join "." (Syntax.moduleName (Syntax.value file.moduleDefinition))
            , path = path
            , source = source
            , file = file
            , types = names
            , exposures = exposures
            }

        types =
            file.declarations
                |> List.filterMap
                    (\decl ->
                        case Syntax.value decl of
                            CustomTypeDeclaration t ->
                                Just
                                    ( Syntax.value t.name
                                    , ( List.map Syntax.value t.generics
                                      , Custom
                                            (List.map
                                                (\c ->
                                                    ( Syntax.value (Syntax.value c).name
                                                    , List.map (Syntax.value >> canonical withNames) (Syntax.value c).arguments
                                                    )
                                                )
                                                t.constructors
                                            )
                                      )
                                    )

                            AliasDeclaration a ->
                                Just
                                    ( Syntax.value a.name
                                    , ( List.map Syntax.value a.generics
                                      , Alias (canonical withNames (Syntax.value a.typeAnnotation))
                                      )
                                    )

                            _ ->
                                Nothing
                    )
                |> Dict.fromList
    in
    { withNames | types = types }


canonical : Module -> TypeAnnotation -> Ty
canonical m annotation =
    case annotation of
        GenericType v ->
            TVar v

        Unit ->
            TUnit

        Tupled items ->
            TTuple (List.map (Syntax.value >> canonical m) items)

        Record fields ->
            TRecord (List.map (\f -> ( Syntax.value (Tuple.first (Syntax.value f)), canonical m (Syntax.value (Tuple.second (Syntax.value f))) )) fields)

        GenericRecord _ _ ->
            TExtensibleRecord

        FunctionTypeAnnotation _ _ ->
            TFunction

        Typed nameNode args ->
            let
                ( qualifier, name ) =
                    Syntax.value nameNode

                written =
                    String.join "." (qualifier ++ [ name ])
            in
            case resolve m qualifier name of
                Just moduleName ->
                    case Dict.get ( moduleName, name ) packageAliases of
                        Just ty ->
                            ty

                        Nothing ->
                            TNamed ( moduleName, name ) (List.map (Syntax.value >> canonical m) args)

                Nothing ->
                    TUnknown written


{-| The module that defines the type the module `m` calls `qualifier.name`.
-}
resolve : Module -> List String -> String -> Maybe String
resolve m qualifier name =
    let
        imports =
            List.map Syntax.value m.file.imports
    in
    if List.isEmpty qualifier then
        if Dict.member name m.types then
            Just m.name

        else
            firstJust
                [ \() ->
                    imports
                        |> List.filter (\i -> exposesType m.exposures name (String.join "." (Syntax.value i.moduleName)) (Maybe.map Syntax.value i.exposingList))
                        |> List.head
                        |> Maybe.map (\i -> String.join "." (Syntax.value i.moduleName))
                , \() ->
                    defaultImports
                        |> List.filter (\i -> List.member name i.types)
                        |> List.head
                        |> Maybe.map .name
                ]

    else
        let
            written =
                String.join "." qualifier
        in
        firstJust
            [ \() ->
                imports
                    |> List.filter
                        (\i ->
                            case i.moduleAlias of
                                Just a ->
                                    String.join "." (Syntax.value a) == written

                                Nothing ->
                                    String.join "." (Syntax.value i.moduleName) == written
                        )
                    |> List.head
                    |> Maybe.map (\i -> String.join "." (Syntax.value i.moduleName))
            , \() ->
                defaultImports
                    |> List.filter (\i -> i.name == written || i.alias == Just written)
                    |> List.head
                    |> Maybe.map .name
            ]


{-| Whether an import's `exposing` list names the type. For `exposing (..)` it's
whether the module exposes it; a package's module (one we don't have the source
of) counts as yes, as the compiler checks the name means something.
-}
exposesType : Dict String (Set String) -> String -> String -> Maybe Exposing -> Bool
exposesType exposures name moduleName exposing_ =
    case exposing_ of
        Nothing ->
            False

        Just (All _) ->
            case Dict.get moduleName exposures of
                Just exposed ->
                    Set.member name exposed

                Nothing ->
                    True

        Just (Explicit items) ->
            List.any
                (\item ->
                    case Syntax.value item of
                        TypeOrAliasExpose n ->
                            n == name

                        TypeExpose t ->
                            t.name == name

                        _ ->
                            False
                )
                items


firstJust : List (() -> Maybe a) -> Maybe a
firstJust tries =
    case tries of
        [] ->
            Nothing

        try :: rest ->
            case try () of
                Just a ->
                    Just a

                Nothing ->
                    firstJust rest



-- WHICH TYPE VARIABLES HOLD DATA


{-| For each type, which of its type variables are values in it, rather than only
labels such as the `units` of a `Quantity Int units`. A codec only needs codecs for
the first kind, which spares types like `UiPixels` from needing one.
-}
usedParams : Dict Key Def -> Dict Key (List Bool)
usedParams defs =
    let
        step current =
            Dict.map
                (\_ def ->
                    let
                        vars =
                            List.foldl (\ty acc -> Set.union (dataVars current ty) acc) Set.empty (bodyTypes def.body)
                    in
                    List.map (\g -> Set.member g vars) def.generics
                )
                defs

        loop current =
            let
                next =
                    step current
            in
            if next == current then
                current

            else
                loop next
    in
    loop (Dict.map (\_ def -> List.map (\_ -> False) def.generics) defs)


dataVars : Dict Key (List Bool) -> Ty -> Set String
dataVars used ty =
    case ty of
        TVar v ->
            Set.singleton v

        TTuple items ->
            List.foldl (\t acc -> Set.union (dataVars used t) acc) Set.empty items

        TRecord fields ->
            List.foldl (\( _, t ) acc -> Set.union (dataVars used t) acc) Set.empty fields

        TNamed key args ->
            dataArgs used key args
                |> List.foldl (\t acc -> Set.union (dataVars used t) acc) Set.empty

        _ ->
            Set.empty


{-| The arguments of a type that hold data.
-}
dataArgs : Dict Key (List Bool) -> Key -> List Ty -> List Ty
dataArgs used key args =
    case Dict.get key builtins of
        Just b ->
            args |> List.indexedMap Tuple.pair |> List.filter (\( i, _ ) -> List.member i b.dataArgs) |> List.map Tuple.second

        Nothing ->
            case Dict.get key used of
                Just flags ->
                    List.map2 Tuple.pair flags args |> List.filter Tuple.first |> List.map Tuple.second

                Nothing ->
                    args


bodyTypes : Body -> List Ty
bodyTypes body =
    case body of
        Custom variants ->
            List.concatMap Tuple.second variants

        Alias ty ->
            [ ty ]



-- WHICH TYPES ARE NEEDED


{-| Why a type's name means nothing, and where a type of that name is. This is a
mistake the compiler would also stop at; tools/wire just runs first.
-}
unknownTypeError : Dict Key Def -> String -> String
unknownTypeError defs written =
    let
        name =
            List.reverse (String.split "." written) |> List.head |> Maybe.withDefault written

        candidates =
            Dict.keys defs
                |> List.filter (\( _, n ) -> n == name)
                |> List.map Tuple.first
    in
    "can't tell which type "
        ++ written
        ++ " is: the module that uses it doesn't define it, and none of its imports expose it"
        ++ (case candidates of
                [] ->
                    ""

                _ ->
                    ". "
                        ++ String.join " and " candidates
                        ++ " "
                        ++ (if List.length candidates == 1 then
                                "defines"

                            else
                                "define"
                           )
                        ++ " a "
                        ++ name
                        ++ (case candidates of
                                [ only ] ->
                                    ": write " ++ only ++ "." ++ name ++ ", or import " ++ only ++ " exposing (" ++ name ++ ")"

                                _ ->
                                    ""
                           )
           )


reach : Dict Key Def -> Dict Key (List Bool) -> List ( Key, String ) -> Set Key -> List String -> ( Set Key, List String )
reach defs used queue seen errors =
    case queue of
        [] ->
            ( seen, errors )

        ( key, path ) :: rest ->
            if Set.member key seen then
                reach defs used rest seen errors

            else
                case Dict.get key defs of
                    Nothing ->
                        reach defs used rest seen errors

                    Just def ->
                        let
                            ( found, newErrors ) =
                                case def.body of
                                    Custom variants ->
                                        variants
                                            |> List.concatMap (\( name, args ) -> List.indexedMap (\i t -> ( path ++ " (" ++ name ++ ", argument " ++ String.fromInt (i + 1) ++ ")", t )) args)
                                            |> List.foldl (\( p, t ) acc -> walk defs used p t acc) ( [], [] )

                                    Alias ty ->
                                        walk defs used path ty ( [], [] )
                        in
                        reach defs used (rest ++ List.reverse found) (Set.insert key seen) (newErrors ++ errors)


{-| The named types a type needs codecs for, each with how it was reached (for
errors), and what can't be saved.
-}
walk : Dict Key Def -> Dict Key (List Bool) -> String -> Ty -> ( List ( Key, String ), List String ) -> ( List ( Key, String ), List String )
walk defs used path ty ( found, errors ) =
    case ty of
        TVar _ ->
            ( found, errors )

        TUnit ->
            ( found, errors )

        TTuple items ->
            List.foldl (\t acc -> walk defs used path t acc) ( found, errors ) items

        TRecord fields ->
            List.foldl (\( f, t ) acc -> walk defs used (path ++ "." ++ f) t acc) ( found, errors ) fields

        TNamed key args ->
            let
                inner =
                    List.foldl (\t acc -> walk defs used path t acc) ( found, errors ) (dataArgs used key args)
            in
            if Dict.member key builtins then
                inner

            else if Dict.member key defs then
                Tuple.mapFirst (\f -> ( key, keyName key ) :: f) inner

            else
                ( found, (path ++ ": " ++ missingOrPackageError defs key) :: errors )

        TFunction ->
            ( found, (path ++ ": a function can't be saved") :: errors )

        TExtensibleRecord ->
            ( found, (path ++ ": an extensible record ({ r | ... }) can't be saved; use a plain record") :: errors )

        TUnknown name ->
            ( found, (path ++ ": " ++ unknownTypeError defs name) :: errors )


{-| A type that has no definition: either the module is ours and doesn't define
it (the reference is stale, e.g. the type moved), or it comes from a package.
-}
missingOrPackageError : Dict Key Def -> Key -> String
missingOrPackageError defs ( moduleName, name ) =
    if Dict.keys defs |> List.any (\( m, _ ) -> m == moduleName) then
        keyName ( moduleName, name )
            ++ " not found: "
            ++ moduleName
            ++ " doesn't define a type "
            ++ name
            ++ (case Dict.keys defs |> List.filter (\( _, n ) -> n == name) |> List.map keyName of
                    [] ->
                        ""

                    candidates ->
                        "; did you mean " ++ String.join " or " candidates ++ "?"
               )

    else
        keyName ( moduleName, name ) ++ " comes from a package, and tools/wire doesn't know how to save it"


userRefs : Dict Key Def -> List Ty -> Set Key
userRefs defs types =
    let
        go ty acc =
            case ty of
                TTuple items ->
                    List.foldl go acc items

                TRecord fields ->
                    List.foldl (\( _, t ) a -> go t a) acc fields

                TNamed key args ->
                    List.foldl go
                        (if Dict.member key defs then
                            Set.insert key acc

                         else
                            acc
                        )
                        args

                _ ->
                    acc
    in
    List.foldl go Set.empty types


{-| Whether `from` leads back to `to`, so a decoder for `to` that uses `from`'s needs
`Wire.lazy` (the types are recursive).
-}
leadsTo : Dict Key (Set Key) -> Key -> Key -> Bool
leadsTo graph to from =
    let
        go stack seen =
            case stack of
                [] ->
                    False

                k :: rest ->
                    if k == to then
                        True

                    else if Set.member k seen then
                        go rest seen

                    else
                        go (Set.toList (Maybe.withDefault Set.empty (Dict.get k graph)) ++ rest) (Set.insert k seen)
    in
    go [ from ] Set.empty



-- CODECS FOR OTHER CODE


{-| The module whose functions are codecs for types other than the Model: what a
program sends to a server and gets back, say. In elm/src each is a placeholder that
compiles (any body will do, such as `Wire.fail`); tools/wire writes the real codec in
its place, from its type: a `T -> Wire.Value` encodes a `T`, and a `Wire.Decoder T`
decodes one. So other code calls them as `WireCodecs.name` and gets Wire3.
-}
codecsModule : String
codecsModule =
    "WireCodecs"


type StubKind
    = Encode
    | Decode
    | Unknown


type alias Stub =
    { name : String, kind : StubKind, ty : Ty }


codecStubs : Dict String Module -> List ( Module, Stub )
codecStubs modules =
    case Dict.get codecsModule modules of
        Nothing ->
            []

        Just m ->
            m.file.declarations
                |> List.filterMap
                    (\decl ->
                        case Syntax.value decl of
                            FunctionDeclaration f ->
                                f.signature
                                    |> Maybe.map
                                        (\sig ->
                                            let
                                                name =
                                                    Syntax.value (Syntax.value sig).name

                                                annotation =
                                                    Syntax.value (Syntax.value sig).typeAnnotation
                                            in
                                            ( m, stubOf m name annotation )
                                        )

                            _ ->
                                Nothing
                    )


stubOf : Module -> String -> TypeAnnotation -> Stub
stubOf m name annotation =
    let
        isWire typeName node =
            case canonical m (Typed node []) of
                TNamed ( "Wire", n ) _ ->
                    n == typeName

                _ ->
                    False
    in
    case annotation of
        FunctionTypeAnnotation arg result ->
            case Syntax.value result of
                Typed node [] ->
                    if isWire "Value" node then
                        { name = name, kind = Encode, ty = canonical m (Syntax.value arg) }

                    else
                        { name = name, kind = Unknown, ty = TUnit }

                _ ->
                    { name = name, kind = Unknown, ty = TUnit }

        Typed node [ arg ] ->
            if isWire "Decoder" node then
                { name = name, kind = Decode, ty = canonical m (Syntax.value arg) }

            else
                { name = name, kind = Unknown, ty = TUnit }

        _ ->
            { name = name, kind = Unknown, ty = TUnit }


ifSame : Module -> Module -> Stub -> Maybe Stub
ifSame a b stub =
    if a.name == b.name then
        Just stub

    else
        Nothing


{-| The codecs module with every placeholder replaced: its header and imports as
they are, then each function, written from its type.
-}
writeStubs : Ctx -> Module -> List Stub -> String
writeStubs ctx m stubs =
    let
        lastImportRow =
            m.file.imports
                |> List.map (Syntax.range >> .end >> .row)
                |> List.maximum
                |> Maybe.withDefault (Syntax.range m.file.moduleDefinition).end.row

        header =
            m.source |> String.lines |> List.take lastImportRow

        self =
            ( m.name, "" )

        function stub =
            case stub.kind of
                Encode ->
                    stub.name ++ " : " ++ renderSig stub ++ "\n" ++ stub.name ++ " =\n    " ++ unwrap (encFn ctx m 1 stub.ty)

                Decode ->
                    stub.name ++ " : " ++ renderSig stub ++ "\n" ++ stub.name ++ " =\n    " ++ unwrap (decFn ctx m self 1 stub.ty)

                Unknown ->
                    ""

        renderSig stub =
            case List.filter (\decl -> declName decl == Just stub.name) m.file.declarations |> List.head of
                Just decl ->
                    signatureText m decl

                Nothing ->
                    ""
    in
    String.join "\n" header
        ++ "\n\n\n-- Written by tools/wire from the placeholders in elm/src.\n\n\n"
        ++ String.join "\n\n\n" (List.map function stubs)
        ++ "\n"


declName : Node Declaration -> Maybe String
declName decl =
    case Syntax.value decl of
        FunctionDeclaration f ->
            Just (Syntax.value (Syntax.value f.declaration).name)

        _ ->
            Nothing


{-| A function's type, as the source has it.
-}
signatureText : Module -> Node Declaration -> String
signatureText m decl =
    case Syntax.value decl of
        FunctionDeclaration f ->
            case f.signature of
                Just sig ->
                    let
                        range =
                            Syntax.range (Syntax.value sig).typeAnnotation

                        lines =
                            String.lines m.source |> List.drop (range.start.row - 1) |> List.take (range.end.row - range.start.row + 1)
                    in
                    case lines of
                        [ one ] ->
                            String.slice (range.start.column - 1) (range.end.column - 1) one

                        first :: rest ->
                            String.join "\n"
                                (String.dropLeft (range.start.column - 1) first
                                    :: List.reverse
                                        (case List.reverse rest of
                                            last :: middle ->
                                                String.left (range.end.column - 1) last :: middle

                                            [] ->
                                                []
                                        )
                                )

                        [] ->
                            ""

                Nothing ->
                    ""

        _ ->
            ""



-- WRITING THE CODE


{-| `lamdera`: the codecs are for talking to a Lamdera app (WireCodecs), so their Ints
are exactly Lamdera's, which writes one past 32 bits as a 64-bit float. Otherwise
they are for snapshots, whose Ints past 32 bits are 64-bit integers, as eco's are
(Wire.encodeSnapshotInt). The two only differ there, but each kind gets its own
functions: `w3_encode_T` for snapshots and `w3l_encode_T` for Lamdera.
-}
type alias Ctx =
    { defs : Dict Key Def
    , used : Dict Key (List Bool)
    , graph : Dict Key (Set Key)
    , lamdera : Bool

    -- The format numbers of LargeData files (`largeDataFormats`).
    , formats : LargeDataFormats

    -- The LargeData value types (by their current names) that the loaders module
    -- (`largeDataModule`) can read from older versions.
    , loaders : Set Key
    }


type alias LargeDataFormats =
    { current : Int, local : Int, versions : Dict Int Int }


{-| The format of the LargeData files that a module's codecs write (Wire.encodeLargeData):
a number for the Model's types they belong to, the hash of their structure
(`rootStructure`), which no two versions share (a version is made only when the
structure changes). A frozen version's module has its version's; a module shared by
later versions too is that first one's, which the later ones read the same way. The
types frozen on the computer (Evergreen.Local) are the running build's types, which
wrote files of their structure's format, as this build's types write theirs.
-}
moduleFormat : Ctx -> Module -> Int
moduleFormat ctx m =
    case String.split "." m.name of
        "Evergreen" :: v :: _ :: _ ->
            if v == "Local" then
                ctx.formats.local

            else if String.startsWith "V" v then
                String.toInt (String.dropLeft 1 v)
                    |> Maybe.andThen (\k -> Dict.get k ctx.formats.versions)
                    |> Maybe.withDefault ctx.formats.current

            else
                ctx.formats.current

        _ ->
            ctx.formats.current


{-| A hash of a structure as a format number: polynomial, modulo a prime under 2^31, so
it is the same in every backend.
-}
formatHash : String -> Int
formatHash text =
    String.foldl (\c h -> modBy 2147483647 (h * 31 + Char.toCode c)) 7 text


codecPrefix : Ctx -> String
codecPrefix ctx =
    if ctx.lamdera then
        "w3l_"

    else
        "w3_"


{-| The Wire function for a builtin type: Ints, and the types made of one (Posix, Date),
have their own for snapshots.
-}
builtinCodec : Ctx -> String -> String
builtinCodec ctx name =
    if ctx.lamdera then
        name

    else
        case name of
            "Wire.encodeInt" ->
                "Wire.encodeSnapshotInt"

            "Wire.decodeInt" ->
                "Wire.decodeSnapshotInt"

            "Wire.encodePosix" ->
                "Wire.encodeSnapshotPosix"

            "Wire.decodePosix" ->
                "Wire.decodeSnapshotPosix"

            "Wire.encodeDate" ->
                "Wire.encodeSnapshotDate"

            "Wire.decodeDate" ->
                "Wire.decodeSnapshotDate"

            _ ->
                name


addToModule : Module -> List ( Ctx, Def ) -> String
addToModule m defs =
    let
        names =
            List.concatMap (\( c, d ) -> [ codecPrefix c ++ "encode_" ++ d.name, codecPrefix c ++ "decode_" ++ d.name ]) defs

        code =
            List.concatMap (\( c, d ) -> [ encoder c m d, decoder c m d ]) defs

        joined =
            String.join "\n\n\n" code

        lines =
            m.source
                |> String.lines
                |> exposeNames m names
                |> addImport m
                |> (if String.contains (largeDataModule ++ ".") joined then
                        addImportAfter m ("import " ++ largeDataModule)

                    else
                        identity
                   )
    in
    String.join "\n" lines
        ++ "\n\n\n\n-- ENCODERS AND DECODERS, written by tools/wire (Persist.elm saves the Model with them)\n\n\n"
        ++ joined
        ++ "\n"


exposeNames : Module -> List String -> List String -> List String
exposeNames m names lines =
    let
        exposingNode =
            Syntax.exposingList (Syntax.value m.file.moduleDefinition)
    in
    case exposingNode of
        All _ ->
            lines

        Explicit items ->
            case List.reverse items of
                last :: _ ->
                    -- After the last name, on its own line, so nothing moves.
                    let
                        end =
                            (Syntax.range last).end
                    in
                    List.indexedMap
                        (\i line ->
                            if i == end.row - 1 then
                                String.left (end.column - 1) line
                                    ++ String.concat (List.map (\n -> ", " ++ n) names)
                                    ++ String.dropLeft (end.column - 1) line

                            else
                                line
                        )
                        lines

                [] ->
                    lines


{-| `import Wire`, after the last import, in place of the blank line after it when
there is one, so the lines below don't move.
-}
addImport : Module -> List String -> List String
addImport m lines =
    if List.any (\i -> Syntax.value (Syntax.value i).moduleName == [ "Wire" ]) m.file.imports then
        lines

    else
        addImportAfter m "import Wire" lines


addImportAfter : Module -> String -> List String -> List String
addImportAfter m line lines =
    let
        afterRow =
            case List.map (Syntax.range >> .end >> .row) m.file.imports |> List.maximum of
                Just row ->
                    row

                Nothing ->
                    let
                        moduleEnd =
                            (Syntax.range m.file.moduleDefinition).end.row

                        firstDecl =
                            m.file.declarations |> List.map (Syntax.range >> .start >> .row) |> List.minimum |> Maybe.withDefault 1000000000
                    in
                    m.file.comments
                        |> List.filter
                            (\c ->
                                String.startsWith "{-|" (Syntax.value c)
                                    && (Syntax.range c).start.row
                                    > moduleEnd
                                    && (Syntax.range c).start.row
                                    < firstDecl
                            )
                        |> List.map (Syntax.range >> .end >> .row)
                        |> List.head
                        |> Maybe.withDefault moduleEnd

        before =
            List.take afterRow lines

        after =
            List.drop afterRow lines
    in
    case after of
        next :: rest ->
            if String.trim next == "" then
                before ++ (line :: rest)

            else
                before ++ (line :: after)

        [] ->
            before ++ [ line ]


encoder : Ctx -> Module -> Def -> String
encoder ctx m def =
    let
        usedGenerics =
            usedOf ctx def

        name =
            codecPrefix ctx ++ "encode_" ++ def.name

        signature =
            name
                ++ " : "
                ++ String.concat (List.map (\g -> "(" ++ g ++ " -> Wire.Value) -> ") usedGenerics)
                ++ typeExpr def
                ++ " -> Wire.Value"

        args =
            String.concat (List.map (\g -> " w3_enc_" ++ g) usedGenerics)

        body =
            case def.body of
                Custom variants ->
                    if unsavedValue m def.name /= Nothing then
                        "    Wire.encodeCustom 0 []"

                    else
                        "    case w3_v of\n"
                            ++ String.join "\n\n"
                                (List.map
                                    (\( ctor, tys ) ->
                                        let
                                            vars =
                                                List.indexedMap (\j _ -> "w3_x" ++ String.fromInt j) tys
                                        in
                                        "        "
                                            ++ String.join " " (ctor :: vars)
                                            ++ " ->\n            "
                                            ++ layoutList 12 ("Wire.encodeCustom " ++ String.fromInt (tagOf variants ctor)) (List.map2 (encApply ctx m 1) tys vars)
                                    )
                                    variants
                                )

                Alias (TRecord fields) ->
                    "    " ++ layoutList 4 "Wire.encodeRecord" (List.map (\( f, t ) -> encApply ctx m 1 t ("w3_v." ++ f)) (byName fields))

                Alias ty ->
                    "    " ++ encApply ctx m 1 ty "w3_v"
    in
    signature ++ "\n" ++ name ++ args ++ " w3_v =\n" ++ body


decoder : Ctx -> Module -> Def -> String
decoder ctx m def =
    let
        usedGenerics =
            usedOf ctx def

        name =
            codecPrefix ctx ++ "decode_" ++ def.name

        self =
            ( def.moduleName, def.name )

        signature =
            name
                ++ " : "
                ++ String.concat (List.map (\g -> "Wire.Decoder " ++ g ++ " -> ") usedGenerics)
                ++ "Wire.Decoder "
                ++ (if List.isEmpty def.generics then
                        def.name

                    else
                        "(" ++ typeExpr def ++ ")"
                   )

        args =
            String.concat (List.map (\g -> " w3_dec_" ++ g) usedGenerics)

        body =
            case def.body of
                Alias (TRecord fields) ->
                    "    " ++ layoutPipeline 4 (decRecord ctx m self 1 fields)

                Alias ty ->
                    "    " ++ unwrap (decFn ctx m self 1 ty)

                Custom variants ->
                    case unsavedValue m def.name of
                        Just value ->
                            "    Wire.decodeCustom\n        (\\w3_tag ->\n            case w3_tag of\n                0 ->\n                    Wire.succeed "
                                ++ value
                                ++ "\n\n                _ ->\n                    Wire.fail\n        )"

                        Nothing ->
                            customDecoder variants

        customDecoder variants =
            "    Wire.decodeCustom\n        (\\w3_tag ->\n            case w3_tag of\n"
                ++ String.concat
                    (List.indexedMap
                        (\i ( ctor, tys ) ->
                            "                "
                                ++ String.fromInt i
                                ++ " ->\n                    "
                                ++ layoutPipeline 20 (decFields ctx m self 1 ctor tys)
                                ++ "\n\n"
                        )
                        (byName variants)
                    )
                ++ "                _ ->\n                    Wire.fail\n        )"
    in
    signature ++ "\n" ++ name ++ args ++ " =\n" ++ body


usedOf : Ctx -> Def -> List String
usedOf ctx def =
    case Dict.get ( def.moduleName, def.name ) ctx.used of
        Just flags ->
            List.map2 Tuple.pair flags def.generics |> List.filter Tuple.first |> List.map Tuple.second

        Nothing ->
            def.generics


typeExpr : Def -> String
typeExpr def =
    String.join " " (def.name :: def.generics)


{-| How module `m` refers to a value of module `moduleName`.
-}
qualify : Module -> String -> String -> String
qualify m moduleName value =
    if moduleName == m.name then
        value

    else
        let
            prefix =
                m.file.imports
                    |> List.map Syntax.value
                    |> List.filter (\i -> String.join "." (Syntax.value i.moduleName) == moduleName)
                    |> List.head
                    |> Maybe.andThen .moduleAlias
                    |> Maybe.map (Syntax.value >> String.join ".")
                    |> Maybe.withDefault moduleName
        in
        prefix ++ "." ++ value


{-| An expression for a function that encodes a `ty`. `depth` keeps the names of
nested lambdas apart, since Elm doesn't allow shadowing.
-}
encFn : Ctx -> Module -> Int -> Ty -> String
encFn ctx m depth ty =
    case ty of
        TVar v ->
            "w3_enc_" ++ v

        TUnit ->
            "Wire.encodeUnit"

        TTuple items ->
            "(Wire.encodeTuple" ++ String.fromInt (List.length items) ++ String.concat (List.map (\t -> " " ++ encFn ctx m depth t) items) ++ ")"

        TRecord fields ->
            let
                v =
                    "w3_r" ++ String.fromInt depth
            in
            "(\\" ++ v ++ " -> " ++ encRecord ctx m (depth + 1) fields v ++ ")"

        TNamed ( "LargeData", "LargeData" ) [ item ] ->
            -- Saved as the key LargeData.store gives (Wire.encodeLargeData), which also
            -- needs the value's decoder, to read it back once it has been dropped from
            -- memory. So the value's type can't have a type variable in it.
            "(Wire.encodeLargeData "
                ++ stringLiteral (largeDataTypeName item)
                ++ " "
                ++ String.fromInt (moduleFormat ctx m)
                ++ " "
                ++ encFn ctx m depth item
                ++ " "
                ++ decFn ctx m ( "LargeData", "LargeData" ) depth item
                ++ ")"

        TNamed key args ->
            let
                ( fn, argCodecs ) =
                    case Dict.get key builtins of
                        Just b ->
                            ( builtinCodec ctx b.encode, dataArgs ctx.used key args )

                        Nothing ->
                            ( qualify m (Tuple.first key) (codecPrefix ctx ++ "encode_" ++ Tuple.second key), dataArgs ctx.used key args )
            in
            if List.isEmpty argCodecs then
                fn

            else
                "(" ++ fn ++ String.concat (List.map (\t -> " " ++ encFn ctx m depth t) argCodecs) ++ ")"

        _ ->
            "never"


encRecord : Ctx -> Module -> Int -> List ( String, Ty ) -> String -> String
encRecord ctx m depth fields v =
    if List.isEmpty fields then
        "Wire.encodeRecord []"

    else
        "Wire.encodeRecord [ " ++ String.join ", " (List.map (\( f, t ) -> encApply ctx m depth t (v ++ "." ++ f)) (byName fields)) ++ " ]"


encApply : Ctx -> Module -> Int -> Ty -> String -> String
encApply ctx m depth ty value =
    case ty of
        TRecord fields ->
            encRecord ctx m depth fields value

        _ ->
            let
                fn =
                    encFn ctx m depth ty
            in
            if String.startsWith "(\\" fn || not (String.startsWith "(" fn) then
                fn ++ " " ++ value

            else
                String.dropRight 1 (String.dropLeft 1 fn) ++ " " ++ value


{-| Decodes the arguments of `ctor`, in order.
-}
decFields : Ctx -> Module -> Key -> Int -> String -> List Ty -> List String
decFields ctx m self depth ctor tys =
    ("Wire.succeed " ++ ctor)
        :: List.map (\t -> "|> Wire.andMap " ++ decFn ctx m self depth t) tys


{-| Decodes a record: its fields in the order of their names, as Wire3 writes them.
-}
decRecord : Ctx -> Module -> Key -> Int -> List ( String, Ty ) -> List String
decRecord ctx m self depth fields =
    let
        sorted =
            byName fields

        vars =
            List.indexedMap (\i _ -> "w3_f" ++ String.fromInt depth ++ "_" ++ String.fromInt i) sorted

        build =
            if List.isEmpty fields then
                "{}"

            else
                "(\\"
                    ++ String.join " " vars
                    ++ " -> { "
                    ++ String.join ", " (List.map2 (\( f, _ ) v -> f ++ " = " ++ v) sorted vars)
                    ++ " })"
    in
    decFields ctx m self (depth + 1) build (List.map Tuple.second sorted)


{-| Wire3 orders record fields, and numbers a custom type's variants, by their names
(Lamdera.Lexical: their bytes compared, which is how Elm compares Strings).
-}
byName : List ( String, a ) -> List ( String, a )
byName =
    List.sortBy Tuple.first


{-| The number Wire3 gives the variant `ctor`.
-}
tagOf : List ( String, a ) -> String -> Int
tagOf variants ctor =
    byName variants
        |> List.indexedMap (\i ( c, _ ) -> ( c, i ))
        |> List.filter (\( c, _ ) -> c == ctor)
        |> List.head
        |> Maybe.map Tuple.second
        |> Maybe.withDefault 0


{-| `f [ a, b ]`, on one line if it's short, otherwise one item per line.
-}
layoutList : Int -> String -> List String -> String
layoutList indent fn items =
    let
        oneLine =
            if List.isEmpty items then
                fn ++ " []"

            else
                fn ++ " [ " ++ String.join ", " items ++ " ]"
    in
    if String.length oneLine + indent <= 100 then
        oneLine

    else
        let
            pad =
                "\n" ++ String.repeat (indent + 4) " "
        in
        fn ++ pad ++ "[ " ++ String.join (pad ++ ", ") items ++ pad ++ "]"


{-| `a |> b |> c`, on one line if it's short, otherwise one step per line.
-}
layoutPipeline : Int -> List String -> String
layoutPipeline indent steps =
    let
        oneLine =
            String.join " " steps
    in
    if String.length oneLine + indent <= 100 then
        oneLine

    else
        String.join ("\n" ++ String.repeat (indent + 4) " ") steps


decFn : Ctx -> Module -> Key -> Int -> Ty -> String
decFn ctx m self depth ty =
    case ty of
        TVar v ->
            "w3_dec_" ++ v

        TUnit ->
            "Wire.decodeUnit"

        TTuple items ->
            "(Wire.decodeTuple" ++ String.fromInt (List.length items) ++ String.concat (List.map (\t -> " " ++ decFn ctx m self depth t) items) ++ ")"

        TRecord fields ->
            "(" ++ String.join " " (decRecord ctx m self depth fields) ++ ")"

        TNamed ( "LargeData", "LargeData" ) [ item ] ->
            -- A file an older version wrote is read with that version's decoder and the
            -- migrations since (`largeDataModule`), when this build's types are reading. A
            -- frozen version's codec (only migrations use them) can't read any.
            let
                older =
                    if isFrozen m.name then
                        "Nothing"

                    else if List.isEmpty (programTypesIn ctx.defs item) then
                        "(Just (\\_ -> Just Just))"

                    else
                        case item of
                            TNamed key [] ->
                                if Set.member key ctx.loaders then
                                    "(Just " ++ largeDataModule ++ "." ++ loaderName key ++ ")"

                                else
                                    "(Just (\\_ -> Nothing))"

                            _ ->
                                "(Just (\\_ -> Nothing))"
            in
            "(Wire.decodeLargeData "
                ++ stringLiteral (largeDataTypeName item)
                ++ " "
                ++ String.fromInt (moduleFormat ctx m)
                ++ " "
                ++ older
                ++ " "
                ++ decFn ctx m self depth item
                ++ ")"

        TNamed key args ->
            let
                ( fn, argCodecs ) =
                    case Dict.get key builtins of
                        Just b ->
                            ( builtinCodec ctx b.decode, dataArgs ctx.used key args )

                        Nothing ->
                            ( qualify m (Tuple.first key) (codecPrefix ctx ++ "decode_" ++ Tuple.second key), dataArgs ctx.used key args )

                call =
                    if List.isEmpty argCodecs then
                        fn

                    else
                        "(" ++ fn ++ String.concat (List.map (\t -> " " ++ decFn ctx m self depth t) argCodecs) ++ ")"
            in
            if not (Dict.member key builtins) && leadsTo ctx.graph self key then
                "(Wire.lazy (\\_ -> " ++ unwrap call ++ "))"

            else
                call

        _ ->
            "Wire.fail"


{-| Drops the parentheses around a whole expression, which every expression that
starts with one here has.
-}
unwrap : String -> String
unwrap expr =
    if String.startsWith "(" expr && String.endsWith ")" expr then
        String.slice 1 -1 expr

    else
        expr



-- SHAPE


{-| A description of every type a root type (the Model or the Msg) is made of. Two
builds whose shapes are the same read each other's data. Type variables are
numbered, and labels such as a Quantity's units are left out, since neither changes
the data. `rename` maps module names, so that a frozen version's shape (whose
modules are Evergreen.V<n>.\*) can be compared with the current one's.
-}
rootShape : Dict Key Def -> Dict Key (List Bool) -> (String -> String) -> Key -> String
rootShape defs used rename key =
    "root="
        ++ keyName (Tuple.mapFirst rename key)
        ++ ";"
        ++ String.join ";" (List.map (\( name, s ) -> name ++ "=" ++ s) (rootDefShapes defs used rename key))


{-| Each type a root type is made of, by name, and its shape, sorted by name.
-}
rootDefShapes : Dict Key Def -> Dict Key (List Bool) -> (String -> String) -> Key -> List ( String, String )
rootDefShapes defs used rename key =
    let
        ( reached, _ ) =
            reach defs used [ ( key, keyName key ) ] Set.empty []
    in
    reached
        |> Set.toList
        |> List.filterMap (\k -> Dict.get k defs)
        |> List.map (\def -> ( keyName ( rename def.moduleName, def.name ), defShape used rename def ))
        |> List.sortBy Tuple.first


defShape : Dict Key (List Bool) -> (String -> String) -> Def -> String
defShape used rename def =
    shapeWith used (\key -> keyName (Tuple.mapFirst rename key)) identity def


{-| A type's shape, with `name` naming the types in it, and `order` putting its record
fields and variants in order: `rootShape` keeps them in the source's order, and its
text mustn't change (snapshots keep a hash of it); `rootStructure` sorts them, as
Wire3 saves them (`byName`).
-}
shapeWith : Dict Key (List Bool) -> (Key -> String) -> (List ( String, String ) -> List ( String, String )) -> Def -> String
shapeWith used name order def =
    let
        vars =
            def.generics |> List.indexedMap (\i g -> ( g, i )) |> Dict.fromList

        tyShape ty =
            case ty of
                TVar v ->
                    "#" ++ (Dict.get v vars |> Maybe.map String.fromInt |> Maybe.withDefault v)

                TUnit ->
                    "()"

                TTuple items ->
                    "(" ++ String.join "," (List.map tyShape items) ++ ")"

                TRecord fields ->
                    "{" ++ String.join "," (order (List.map (\( f, t ) -> ( f, f ++ ":" ++ tyShape t )) fields) |> List.map Tuple.second) ++ "}"

                TNamed key args ->
                    name key
                        ++ (case dataArgs used key args of
                                [] ->
                                    ""

                                some ->
                                    "(" ++ String.join "," (List.map tyShape some) ++ ")"
                           )

                _ ->
                    "?"
    in
    case def.body of
        Alias ty ->
            tyShape ty

        Custom variants ->
            String.join "|" (order (List.map (\( c, tys ) -> ( c, String.join " " (c :: List.map tyShape tys) )) variants) |> List.map Tuple.second)


{-| What the root type's data is made of, with no type names in it: the types it is
made of are numbered in the order they are reached from it (`@0` is the root), and
their record fields and variants are sorted by name, as Wire3 saves them. So moving a
type to another module, renaming it, or reordering its fields or variants keeps the
structure, as it keeps the bytes a Model is saved as. Its first line is
`structure`, to tell it from `rootShape`'s.

Only the program's own types are numbered: the others (Int, List, SeqDict, ...) have
codecs of their own, and keep their names. Constructor and field names stay too, as
Wire3 numbers variants and orders fields by them.

-}
rootStructure : Dict Key Def -> Dict Key (List Bool) -> Key -> String
rootStructure defs used key =
    let
        order =
            structureOrder defs used [ key ] Set.empty []

        index =
            order |> List.indexedMap (\i k -> ( k, "@" ++ String.fromInt i )) |> Dict.fromList

        name k =
            Dict.get k index |> Maybe.withDefault (keyName k)
    in
    "structure;"
        ++ String.join ";"
            (List.indexedMap
                (\i k -> String.fromInt i ++ "=" ++ (Dict.get k defs |> Maybe.map (shapeWith used name byName) |> Maybe.withDefault "?"))
                order
            )


{-| The program's types reached from `queue`, breadth first, each type's in the order
`rootStructure` shows them (fields and variants by name).
-}
structureOrder : Dict Key Def -> Dict Key (List Bool) -> List Key -> Set Key -> List Key -> List Key
structureOrder defs used queue seen found =
    case queue of
        [] ->
            List.reverse found

        key :: rest ->
            if Set.member key seen then
                structureOrder defs used rest seen found

            else
                case Dict.get key defs of
                    Nothing ->
                        structureOrder defs used rest seen found

                    Just def ->
                        structureOrder defs used (rest ++ structureRefs defs used def.body) (Set.insert key seen) (key :: found)


structureRefs : Dict Key Def -> Dict Key (List Bool) -> Body -> List Key
structureRefs defs used body =
    let
        refs ty =
            case ty of
                TTuple items ->
                    List.concatMap refs items

                TRecord fields ->
                    List.concatMap (Tuple.second >> refs) (byName fields)

                TNamed key args ->
                    (if Dict.member key defs && not (Dict.member key builtins) then
                        [ key ]

                     else
                        []
                    )
                        ++ List.concatMap refs (dataArgs used key args)

                _ ->
                    []
    in
    case body of
        Alias ty ->
            refs ty

        Custom variants ->
            List.concatMap (Tuple.second >> List.concatMap refs) (byName variants)



-- THE PROGRAM


type alias Shapes =
    { -- The Model's structure and shape, a line each: Persist.elm reads them so.
      model : String

    -- model-shape's, as rootShape gives it, and model-structure's.
    , named : String
    , structure : String

    -- Each version's, as `model` is.
    , versions : List ( Int, String )

    -- A draft build: the last of `versions` is the current types, not frozen.
    , draft : Bool

    -- The shape of the types frozen on the computer (Evergreen.Local), as `model` is.
    , local : Maybe String
    }


entryModule : Options -> Key -> Key -> Key -> Shapes -> String
entryModule options configKey modelKey msgKey shapes =
    let
        modelType =
            keyName modelKey

        msgType =
            keyName msgKey

        latest =
            List.map Tuple.first shapes.versions |> List.maximum |> Maybe.withDefault 0

        -- The oldest version: there's no migration to it (Models saved by older ones
        -- aren't read, see Persist.elm).
        first =
            List.map Tuple.first shapes.versions |> List.minimum |> Maybe.withDefault 0

        -- The versions in elm/src/Evergreen (a draft build's own isn't).
        versions =
            List.map Tuple.first shapes.versions
                |> List.filter (\k -> not shapes.draft || k /= latest)

        frozenModel k =
            keyName (frozenKey k modelKey)

        frozenModule k =
            Tuple.first (frozenKey k modelKey)

        imports =
            ([ Tuple.first configKey, Tuple.first modelKey, Tuple.first msgKey, "Persist", "Bytes", "Wire" ]
                ++ List.map frozenModule versions
                ++ List.map migrationModule (List.filter (\k -> k > first) versions)
                ++ (case shapes.local of
                        Just _ ->
                            [ Tuple.first (localKey modelKey), Tuple.first (localNewKey modelKey), localMigrationModule ]

                        Nothing ->
                            []
                   )
            )
                |> Set.fromList
                |> Set.toList
                |> List.map (\i -> "import " ++ i)

        migrateCase k =
            if shapes.draft && k == latest then
                [ "        " ++ String.fromInt (k - 1) ++ " ->"
                , "            -- A draft build: there's no migration yet, so the Model is read as it is,"
                , "            -- and starts afresh if that fails. See the warning `make` showed."
                , "            Just bytes"
                , ""
                ]

            else
                [ "        " ++ String.fromInt (k - 1) ++ " ->"
                , "            Wire.fromBytes " ++ frozenModule (k - 1) ++ ".w3_decode_" ++ Tuple.second modelKey ++ " bytes"
                , "                |> Maybe.map (\\old -> Wire.toBytes (" ++ frozenModule k ++ ".w3_encode_" ++ Tuple.second modelKey ++ " (" ++ migrationModule k ++ ".model old)))"
                , ""
                ]

        shapeCase ( k, s ) =
            [ "        " ++ String.fromInt k ++ " ->"
            , "            Just " ++ stringLiteral s
            , ""
            ]
    in
    String.join "\n"
        ([ "module " ++ options.entry ++ " exposing (codecs, main)"
         , ""
         , "{-| Written by tools/wire: the program, with the codecs Persist.elm saves the Model with,"
         , "and the migrations from the Model of each earlier version (elm/src/Evergreen)."
         ]
            ++ (if shapes.draft then
                    [ ""
                    , "elmos-draft-build: the Model's types have changed since version " ++ String.fromInt (latest - 1) ++ ", and there's no"
                    , "migration yet, so they are called version " ++ String.fromInt latest ++ " here. Only for trying things out:"
                    , "`make run` gives it a copy of the data disk, and CI, `make check`, `make release` and"
                    , "`make usb` refuse to build it."
                    ]

                else
                    []
               )
            ++ [ "-}"
               , ""
               ]
            ++ imports
            ++ [ ""
               , ""
               , "main : Program () (Persist.Process " ++ modelType ++ " " ++ msgType ++ ") (Persist.Msg " ++ msgType ++ ")"
               , "main ="
               , "    Persist.program " ++ keyName configKey ++ " codecs"
               , ""
               , ""
               , "codecs : Persist.Codecs " ++ modelType
               , "codecs ="
               , "    { encodeModel = " ++ Tuple.first modelKey ++ ".w3_encode_" ++ Tuple.second modelKey
               , "    , modelDecoder = " ++ Tuple.first modelKey ++ ".w3_decode_" ++ Tuple.second modelKey
               , "    , version = " ++ String.fromInt latest
               , "    , modelShape = " ++ stringLiteral shapes.model
               , "    , versionShape = versionShape"
               , "    , migrate = migrate"
               , case shapes.local of
                    Just shape ->
                        "    , local = Just { shape = " ++ stringLiteral shape ++ ", migrate = migrateLocal }"

                    Nothing ->
                        "    , local = Nothing"
               , "    }"
               , ""
               , ""
               , "{-| The shape of the Model of each version (" ++ String.join ", " (List.map frozenModel versions) ++ ")."
               , "-}"
               , "versionShape : Int -> Maybe String"
               , "versionShape version ="
               , "    case version of"
               ]
            ++ List.concatMap shapeCase shapes.versions
            ++ [ "        _ ->"
               , "            Nothing"
               , ""
               , ""
               , "{-| A Model saved by version `from`, as version `from + 1` would have saved it."
               , "-}"
               , "migrate : Int -> Bytes.Bytes -> Maybe Bytes.Bytes"
               , "migrate from bytes ="
               , "    case from of"
               ]
            ++ List.concatMap migrateCase (List.filter (\k -> k > first) (List.map Tuple.first shapes.versions))
            ++ [ "        _ ->"
               , "            Nothing"
               , ""
               ]
            ++ (case shapes.local of
                    Just _ ->
                        [ ""
                        , "{-| A Model saved by the build this one was made on the computer from (Evergreen.Local),"
                        , "as this build would have saved it."
                        , "-}"
                        , "migrateLocal : Bytes.Bytes -> Maybe Bytes.Bytes"
                        , "migrateLocal bytes ="
                        , "    Wire.fromBytes " ++ Tuple.first (localKey modelKey) ++ ".w3_decode_" ++ Tuple.second modelKey ++ " bytes"
                        , "        |> Maybe.map (\\old -> Wire.toBytes (" ++ Tuple.first (localNewKey modelKey) ++ ".w3_encode_" ++ Tuple.second modelKey ++ " (" ++ localMigrationModule ++ ".model old)))"
                        , ""
                        ]

                    Nothing ->
                        []
               )
        )


stringLiteral : String -> String
stringLiteral s =
    "\"" ++ (s |> String.replace "\\" "\\\\" |> String.replace "\"" "\\\"" |> String.replace "\n" "\\n") ++ "\""



-- VERSIONS


{-| The frozen versions of the Model's types: version n is the modules
Evergreen.V<n>.\*, a copy of the program as it was when it was frozen (of what the
Model's types and the migration need, see Freeze.elm), and Evergreen.Migrate.V<n>
turns a Model of version n - 1 into one of version n. The newest version must have
the same shape as the current types, so a Model saved by this build is of that
version. They're added to by `freeze` (`make migration`), and every commit that
changes the Model's types adds one. None is ever deleted.
-}
frozenVersions : Dict String Module -> Key -> List Int
frozenVersions modules modelKey =
    modules
        |> Dict.keys
        |> List.filterMap
            (\name ->
                case String.split "." name of
                    "Evergreen" :: v :: rest ->
                        if String.startsWith "V" v && String.join "." rest == Tuple.first modelKey then
                            String.toInt (String.dropLeft 1 v)

                        else
                            Nothing

                    _ ->
                        Nothing
            )
        |> List.sort


frozenModuleName : Int -> String -> String
frozenModuleName version moduleName =
    "Evergreen.V" ++ String.fromInt version ++ "." ++ moduleName


frozenKey : Int -> Key -> Key
frozenKey version ( moduleName, name ) =
    ( frozenModuleName version moduleName, name )


{-| A type's name in a frozen version, given where that version has each module.
-}
homeKey : (String -> String) -> Key -> Key
homeKey home ( moduleName, name ) =
    ( home moduleName, name )


migrationModule : Int -> String
migrationModule version =
    "Evergreen.Migrate.V" ++ String.fromInt version


{-| The Model's type in the running build's types, frozen on the computer for a one-off
migration to a build made there (`freezeLocal`).
-}
localKey : Key -> Key
localKey ( moduleName, name ) =
    ( "Evergreen.Local." ++ moduleName, name )


{-| The same, for the new types' copy (Evergreen.LocalNew), which a Model migrated from
the running build's types is written as: it saves the same bytes as the program's own.
-}
localNewKey : Key -> Key
localNewKey ( moduleName, name ) =
    ( "Evergreen.LocalNew." ++ moduleName, name )


localMigrationModule : String
localMigrationModule =
    "Evergreen.Migrate.Local"


{-| Whether a source file is one `freezeLocal` writes (the migration, or a copy).
-}
isLocalPath : String -> Bool
isLocalPath path =
    isLocalCopyPath path || path == "Evergreen/Migrate/Local.elm"


isLocalCopyPath : String -> Bool
isLocalCopyPath path =
    String.startsWith "Evergreen/Local/" path || String.startsWith "Evergreen/LocalNew/" path


{-| Any frozen module's name as the module it is a copy of.
-}
unfreezeAny : String -> String
unfreezeAny moduleName =
    case String.split "." moduleName of
        "Evergreen" :: v :: rest ->
            if (String.startsWith "V" v && String.toInt (String.dropLeft 1 v) /= Nothing) || ((v == "Local" || v == "LocalNew") && rest /= []) then
                String.join "." rest

            else
                moduleName

        _ ->
            moduleName


isFrozen : String -> Bool
isFrozen moduleName =
    String.startsWith "Evergreen." moduleName


{-| Err when the build must stop; otherwise the warnings to show (a draft build's).
The types having changed since the newest version stops it unless `options.draft`.
-}
versionCheck : Options -> Dict String Module -> Dict Key Def -> Dict Key (List Bool) -> Key -> List Int -> Result (List String) (List String)
versionCheck options modules defs used modelKey versions =
    case ( versionErrors modules versions, List.maximum versions ) of
        ( [], Just latest ) ->
            case changeErrors defs used modelKey latest of
                [] ->
                    Ok []

                changes ->
                    if options.draft then
                        Ok
                            (changes
                                ++ [ "building it anyway, as a draft (version "
                                        ++ String.fromInt (draftVersion versions)
                                        ++ ", with no migration), to try out: `make run` boots it on a copy of the data disk. Before committing, make the migration: CI, `make check`, `make release` and `make usb` refuse to build without one."
                                   ]
                            )

                    else
                        Err changes

        ( problems, _ ) ->
            Err problems


{-| The version a draft build's Model is: the one after the newest frozen one.
-}
draftVersion : List Int -> Int
draftVersion versions =
    (List.maximum versions |> Maybe.withDefault 0) + 1


versionErrors : Dict String Module -> List Int -> List String
versionErrors modules versions =
    case ( versions, List.reverse versions ) of
        ( first :: _, latest :: _ ) ->
            let
                gaps =
                    if versions == List.range first latest then
                        []

                    else
                        [ "elm/src/Evergreen has versions " ++ String.join ", " (List.map String.fromInt versions) ++ ", but they must be " ++ String.fromInt first ++ " to " ++ String.fromInt latest ++ " with none missing." ]

                missingMigrations =
                    List.range (first + 1) latest
                        |> List.filter (\k -> not (Dict.member (migrationModule k) modules))
                        |> List.map (\k -> "there's no migration to version " ++ String.fromInt k ++ ": " ++ migrationModule k ++ " (elm/src/Evergreen/Migrate/V" ++ String.fromInt k ++ ".elm) is missing.")
            in
            gaps ++ missingMigrations

        _ ->
            [ "the Model's types have no frozen version yet. Run `make migration` to freeze them as version 1 (elm/src/Evergreen/V1)." ]


{-| When the current types aren't those of the newest version: what changed.
-}
changeErrors : Dict Key Def -> Dict Key (List Bool) -> Key -> Int -> List String
changeErrors defs used modelKey latest =
    let
        current =
            rootDefShapes defs used identity modelKey

        frozen =
            rootDefShapes defs used unfreezeAny (frozenKey latest modelKey)
    in
    -- By structure: a type that only moved to another module saves the same bytes.
    if rootStructure defs used modelKey == rootStructure defs used (frozenKey latest modelKey) then
        []

    else
        [ "the Model's types have changed since version "
            ++ String.fromInt latest
            ++ ", and there's no migration for that yet.\n    ("
            ++ describeChanges frozen current
            ++ ")\n  To add one:\n    1. make migration\n       (copies the program as version "
            ++ String.fromInt (latest + 1)
            ++ " and writes elm/src/Evergreen/Migrate/V"
            ++ String.fromInt (latest + 1)
            ++ ".elm)\n    2. fill in elm/src/Evergreen/Migrate/V"
            ++ String.fromInt (latest + 1)
            ++ ".elm wherever it says Unimplemented; it can call the copied code, such as Evergreen.V"
            ++ String.fromInt (latest + 1)
            ++ ".HackerNews.init\n    3. make migration again, to copy what the migration calls"
        ]


describeChanges : List ( String, String ) -> List ( String, String ) -> String
describeChanges old new =
    let
        oldDict =
            Dict.fromList old

        newDict =
            Dict.fromList new

        changed =
            List.filter (\( n, s ) -> Dict.member n oldDict && Dict.get n oldDict /= Just s) new |> List.map Tuple.first

        added =
            List.filter (\( n, _ ) -> not (Dict.member n oldDict)) new |> List.map Tuple.first

        removed =
            List.filter (\( n, _ ) -> not (Dict.member n newDict)) old |> List.map Tuple.first

        part label names =
            if List.isEmpty names then
                []

            else
                [ label ++ " " ++ String.join ", " names ]
    in
    String.join "; " (part "changed:" changed ++ part "new:" added ++ part "gone:" removed)


{-| `make migration`: freezes the program as version `version` (by default the one
after the newest frozen one): a copy of every module in Evergreen.V<version> (see
Freeze.elm), and the migration to it from the version before, as far as tools/wire
can write it, unless that version doesn't exist or the migration already does. The
files to add to the source directory.

With no frozen version yet, the version is the first.

-}
freeze : Options -> Maybe Int -> List SourceFile -> Result (List String) (List SourceFile)
freeze options version files =
    case parseModules files of
        Err problems ->
            Err problems

        Ok original ->
            withModules options Dict.empty files (freezeWith original.modules version) |> Tuple.second


freezeWith : Dict String Module -> Maybe Int -> Options -> Dict String Module -> Key -> Key -> Key -> Result (List String) (List SourceFile)
freezeWith original givenVersion _ modules modelKey _ _ =
    let
        defs =
            allDefs modules

        used =
            usedParams defs

        versions =
            frozenVersions modules modelKey

        latest =
            List.maximum versions |> Maybe.withDefault 0

        version =
            Maybe.withDefault (latest + 1) givenVersion

        ( _, reachErrors ) =
            reach defs used [ ( modelKey, keyName modelKey ) ] Set.empty []

        -- The program's modules, as they are in the source files (`modules` has
        -- Ui.lazy's calls rewritten), apart from tools/wire's runtime (Wire), which
        -- the build adds. What's kept of them: the migration to this version if there
        -- is one already, the Model, and the values given to types that are never saved
        -- (`unsavedValue`), which only the build's codecs use. A migration written now
        -- needs nothing more: it only names the Model's types.
        program =
            original
                |> Dict.values
                |> List.filter (\m -> not (isFrozen m.name) && m.name /= "Wire")
                |> List.map toFreezeSource

        earlier =
            original
                |> Dict.values
                |> List.filter (\m -> isFrozen m.name && not (String.startsWith "Evergreen.Migrate." m.name))
                |> List.map toFreezeSource

        rootModules =
            Dict.get (migrationModule version) original
                |> Maybe.map (\m -> [ toFreezeSource m ])
                |> Maybe.withDefault []

        unsavedRoots =
            original
                |> Dict.values
                |> List.filter (\m -> not (isFrozen m.name))
                |> List.concatMap (\m -> Dict.keys m.types |> List.filterMap (unsavedValue m) |> List.filter (not << startsUpper) |> List.map (Tuple.pair m.name))

        frozen =
            Freeze.freeze version
                program
                earlier
                { modules = rootModules, names = modelKey :: unsavedRoots, always = [ Tuple.first modelKey ] }

        migration =
            if List.member (version - 1) versions && not (Dict.member (migrationModule version) modules) then
                [ migrationFile defs used modelKey (version - 1) frozen.homes ]

            else
                []
    in
    if not (Dict.member modelKey defs) then
        Err [ "--model: there is no type " ++ keyName modelKey ++ " in the source files" ]

    else if not (List.isEmpty reachErrors) then
        Err (List.reverse reachErrors)

    else if version <= latest then
        Err [ "version " ++ String.fromInt version ++ " can't be frozen: elm/src/Evergreen already has version " ++ String.fromInt latest ++ "." ]

    else if latest > 0 && version == latest + 1 && List.isEmpty (changeErrors defs used modelKey latest) then
        Err [ "the Model's types are the same as version " ++ String.fromInt latest ++ "'s, so there's nothing to freeze." ]

    else
        Ok (frozen.files ++ frozen.roots ++ migration)


{-| `--freeze-local`, for a build made on the computer (host/init/src/build.rs) whose
Model's types aren't the running build's. From the running build's sources `running`
and those of the build to make, `program`, the files to add to `program`:

  - Evergreen.Local: the running build's types, frozen (Freeze.freezeLocal).
  - Evergreen.LocalNew: `program`'s, frozen too, sharing what's the same as
    Evergreen.Local (Freeze.freezeLocalNew), so a migration can name every type and
    variant, as `make migration`'s versions let it.
  - Evergreen/Migrate/Local.elm, unless `program` has one: the migration from the
    first to the second, as far as tools/wire can write it, with `Unimplemented` holes.

Any Evergreen.Local or LocalNew in `program` is replaced. Unlike `freeze`'s versions
these are never committed: they carry one Model over once.

-}
freezeLocal : Options -> List SourceFile -> List SourceFile -> Result (List String) (List SourceFile)
freezeLocal options running program =
    let
        inRunning problems =
            List.map (\problem -> "the running build's sources: " ++ problem) problems

        unsavedRootsOf original =
            original
                |> Dict.values
                |> List.filter (\m -> not (isFrozen m.name))
                |> List.concatMap (\m -> Dict.keys m.types |> List.filterMap (unsavedValue m) |> List.filter (not << startsUpper) |> List.map (Tuple.pair m.name))

        programSources original =
            original
                |> Dict.values
                |> List.filter (\m -> not (isFrozen m.name) && m.name /= "Wire")
                |> List.map toFreezeSource

        programFiles =
            List.filter (\f -> not (isLocalCopyPath f.path)) program

        existingMigration =
            List.filter (\f -> f.path == localMigrationPath) programFiles
    in
    case ( parseModules running, parseModules programFiles ) of
        ( Err problems, _ ) ->
            Err (inRunning problems)

        ( _, Err problems ) ->
            Err problems

        ( Ok runningOriginal, Ok programOriginal ) ->
            withModules options
                Dict.empty
                running
                (\_ modules modelKey _ _ ->
                    let
                        defs =
                            allDefs modules

                        ( _, reachErrors ) =
                            reach defs (usedParams defs) [ ( modelKey, keyName modelKey ) ] Set.empty []
                    in
                    if List.isEmpty reachErrors then
                        Ok (Freeze.freezeLocal (programSources runningOriginal.modules) { modules = [], names = modelKey :: unsavedRootsOf runningOriginal.modules, always = [ Tuple.first modelKey ] })

                    else
                        Err (List.reverse reachErrors)
                )
                |> Tuple.second
                |> Result.mapError inRunning
                |> Result.andThen
                    (\local ->
                        case parseModules local.files of
                            Err problems ->
                                Err problems

                            Ok localParsed ->
                                withModules options
                                    Dict.empty
                                    programFiles
                                    (\_ _ modelKey _ _ ->
                                        let
                                            rootModules =
                                                Dict.get localMigrationModule programOriginal.modules
                                                    |> Maybe.map (\m -> [ toFreezeSource m ])
                                                    |> Maybe.withDefault []
                                        in
                                        Ok
                                            ( modelKey
                                            , Freeze.freezeLocalNew
                                                (programSources programOriginal.modules)
                                                (List.map toFreezeSource (Dict.values localParsed.modules))
                                                { modules = rootModules, names = modelKey :: unsavedRootsOf programOriginal.modules, always = [ Tuple.first modelKey ] }
                                            )
                                    )
                                    |> Tuple.second
                                    |> Result.andThen
                                        (\( modelKey, new ) ->
                                            if List.isEmpty existingMigration then
                                                withModules options
                                                    Dict.empty
                                                    (programFiles ++ local.files ++ new.files)
                                                    (\_ modules _ _ _ ->
                                                        let
                                                            defs =
                                                                allDefs modules
                                                        in
                                                        Ok (local.files ++ new.files ++ [ localMigrationFile defs (usedParams defs) modelKey new.homes ])
                                                    )
                                                    |> Tuple.second

                                            else
                                                Ok (local.files ++ new.files ++ new.roots)
                                        )
                    )


localMigrationPath : String
localMigrationPath =
    "Evergreen/Migrate/Local.elm"


{-| Evergreen/Migrate/Local.elm: `model`, from the types frozen as Evergreen.Local to
those frozen as Evergreen.LocalNew (where each module is: `newHomes`).
-}
localMigrationFile : Dict Key Def -> Dict Key (List Bool) -> Key -> Dict String String -> SourceFile
localMigrationFile defs used modelKey newHomes =
    let
        mig =
            { defs = defs
            , used = used
            , old = 0
            , new = 0
            , newLabel = "the new build"
            , oldHome = \m -> "Evergreen.Local." ++ m
            , newHome = \m -> Dict.get m newHomes |> Maybe.withDefault ("Evergreen.LocalNew." ++ m)
            }

        functions =
            migrationFunctions mig [ modelKey ] Set.empty []

        body =
            String.join "\n\n\n"
                (("model : "
                    ++ keyName (localKey modelKey)
                    ++ " -> "
                    ++ keyName (homeKey mig.newHome modelKey)
                    ++ "\nmodel old =\n    "
                    ++ migrateName modelKey
                    ++ " old"
                 )
                    :: functions
                )

        changes =
            describeChanges
                (rootDefShapes defs used unfreezeAny (localKey modelKey))
                (rootDefShapes defs used identity modelKey)
    in
    { path = localMigrationPath
    , source =
        String.join "\n"
            ([ "module " ++ localMigrationModule ++ " exposing (" ++ String.join ", " ("model" :: largeDataMigrations defs used modelKey body) ++ ")"
             , ""
             , "{-| How the running build's Model becomes this build's (" ++ changes ++ ")."
             , ""
             , "Made on this computer, for this build only, and never committed. Evergreen.Local is a copy"
             , "of the running build's types and code, and Evergreen.LocalNew of this build's (sharing the"
             , "modules that didn't change, whose types are passed on as they are). Where tools/wire couldn't"
             , "tell what to do, it wrote `Unimplemented`, which doesn't compile: replace each one. It can"
             , "call either build's code, such as `Evergreen.LocalNew.Calculator.init`."
             , "-}"
             , ""
             ]
                ++ List.map (\i -> "import " ++ i)
                    (importsIn body
                        ((defs |> Dict.keys |> List.map Tuple.first |> List.filter isFrozen)
                            ++ Dict.values newHomes
                            ++ packageModules
                        )
                    )
                ++ [ "", "", body, "" ]
            )
    }


toFreezeSource : Module -> Freeze.Source
toFreezeSource m =
    { name = m.name, path = m.path, source = m.source, file = m.file }


startsUpper : String -> Bool
startsUpper s =
    String.left 1 s /= String.toLower (String.left 1 s)


{-| The packages' modules whose types tools/wire knows how to write (`builtins`), apart
from the ones `packageRef` writes bare. Taken from `builtins` so that a type added
there is imported by the frozen modules that use it; a list kept by hand here once
left `import Date` out of a frozen module.
-}
packageModules : List String
packageModules =
    (builtinModules ++ (Dict.keys packageAliases |> List.map Tuple.first))
        |> Set.fromList
        |> Set.toList
        |> List.filter (\m -> not (List.member m bareModules))


{-| Every module that has a type in `builtins`.
-}
builtinModules : List String
builtinModules =
    Dict.keys builtins |> List.map Tuple.first |> Set.fromList |> Set.toList


{-| The modules whose types every module can name bare.
-}
bareModules : List String
bareModules =
    [ "Basics", "List", "Maybe", "Result", "String", "Char" ]


{-| The modules in `candidates` that `body` refers to (`Module.name`).

Only a module that `body` names in full counts: `Evergreen.V12.AsciiCollab.LocalGrid.T`
refers to `Evergreen.V12.AsciiCollab.LocalGrid`, not to `Evergreen.V12.AsciiCollab`.
Matching the text `Evergreen.V12.AsciiCollab.` instead once had the frozen
`AsciiCollab.LocalGrid` import its parent `AsciiCollab`, which imports it: a cycle.

-}
importsIn : String -> List String -> List String
importsIn body candidates =
    let
        referred =
            referredModules body
    in
    candidates
        |> List.filter (\m -> Set.member m referred)
        |> Set.fromList
        |> Set.toList


{-| Every module that `body` qualifies a name with: the capitalized words before the
name in `A.B.Name` or `A.B.name` (and `A.B.name.field`).
-}
referredModules : String -> Set String
referredModules body =
    body
        |> String.map
            (\c ->
                if Char.isAlphaNum c || c == '_' || c == '.' then
                    c

                else
                    ' '
            )
        |> String.words
        |> List.filterMap qualifyingModule
        |> Set.fromList


{-| The module that a dotted word like `A.B.Name` or `A.B.name.field` is qualified with.
-}
qualifyingModule : String -> Maybe String
qualifyingModule word =
    let
        parts =
            String.split "." word

        isUpper part =
            String.left 1 part |> String.any Char.isUpper

        capitalized =
            takeWhile isUpper parts

        moduleParts =
            if List.length capitalized == List.length parts then
                -- `A.B.Name`: the last one is the name.
                List.take (List.length parts - 1) capitalized

            else
                -- `A.B.name`: everything before the name.
                capitalized
    in
    if List.isEmpty moduleParts then
        Nothing

    else
        Just (String.join "." moduleParts)


takeWhile : (a -> Bool) -> List a -> List a
takeWhile ok list =
    case list of
        x :: rest ->
            if ok x then
                x :: takeWhile ok rest

            else
                []

        [] ->
            []


{-| The types every module can name bare; the rest are written `Module.Type`.
-}
packageRef : Key -> String
packageRef ( moduleName, name ) =
    if List.member moduleName bareModules then
        name

    else
        moduleName ++ "." ++ name


renderTy : (Key -> String) -> Bool -> Ty -> String
renderTy ref atomic ty =
    let
        paren s =
            if atomic then
                "(" ++ s ++ ")"

            else
                s
    in
    case ty of
        TVar v ->
            v

        TUnit ->
            "()"

        TTuple items ->
            "( " ++ String.join ", " (List.map (renderTy ref False) items) ++ " )"

        TRecord [] ->
            "{}"

        TRecord fields ->
            "{ " ++ String.join ", " (List.map (\( f, t ) -> f ++ " : " ++ renderTy ref False t) fields) ++ " }"

        TNamed key [] ->
            ref key

        TNamed key args ->
            paren (String.join " " (ref key :: List.map (renderTy ref True) args))

        TFunction ->
            "Never"

        TExtensibleRecord ->
            "Never"

        TUnknown name ->
            name



-- MIGRATIONS


type alias Mig =
    { defs : Dict Key Def
    , used : Dict Key (List Bool)
    , old : Int
    , new : Int

    -- What the new types are called in the holes' messages: "version 12", or "the new
    -- build" for a migration made on the computer (`localMigrationFile`).
    , newLabel : String

    -- Where each module's types are in the old version and the new one: its own
    -- copy (Evergreen.V<n>.Ui) or an earlier version's that it shares (see Freeze.elm).
    , oldHome : String -> String
    , newHome : String -> String
    }


{-| Evergreen.Migrate.V<new>: a function from each type of version `old` to the type
of the same name in version `new`, as far as it can tell how. Where it can't (a new
record field, a variant that's gone, a type that changed into another one), it
writes `Unimplemented`, which doesn't compile until someone writes what goes there.
-}
migrationFile : Dict Key Def -> Dict Key (List Bool) -> Key -> Int -> Dict String String -> SourceFile
migrationFile defs used modelKey old newHomes =
    let
        mig =
            { defs = defs
            , used = used
            , old = old
            , new = old + 1
            , newLabel = "version " ++ String.fromInt (old + 1)
            , oldHome = \m -> Dict.get m oldHomes |> Maybe.withDefault (frozenModuleName old m)
            , newHome = \m -> Dict.get m newHomes |> Maybe.withDefault (frozenModuleName (old + 1) m)
            }

        -- Where the old version's types are: the modules its Model is made of.
        oldHomes =
            reach defs used [ ( frozenKey old modelKey, keyName (frozenKey old modelKey) ) ] Set.empty []
                |> Tuple.first
                |> Set.toList
                |> List.map (\( m, _ ) -> ( unfreezeAny m, m ))
                |> Dict.fromList

        shared =
            newHomes
                |> Dict.toList
                |> List.filter (\( m, home ) -> home /= frozenModuleName mig.new m)
                |> List.map Tuple.second

        functions =
            migrationFunctions mig [ Tuple.mapFirst identity modelKey ] Set.empty []

        name =
            migrationModule mig.new

        body =
            String.join "\n\n\n"
                (("model : "
                    ++ keyName (frozenKey old modelKey)
                    ++ " -> "
                    ++ keyName (frozenKey mig.new modelKey)
                    ++ "\nmodel old =\n    "
                    ++ migrateName modelKey
                    ++ " old"
                 )
                    :: functions
                )

        changes =
            describeChanges
                (rootDefShapes defs used unfreezeAny (frozenKey old modelKey))
                (rootDefShapes defs used identity modelKey)
    in
    { path = String.replace "." "/" name ++ ".elm"
    , source =
        String.join "\n"
            ([ "module " ++ name ++ " exposing (" ++ String.join ", " ("model" :: largeDataMigrations defs used modelKey body) ++ ")"
             , ""
             , "{-| How a Model saved by version " ++ String.fromInt old ++ " becomes one of version " ++ String.fromInt mig.new ++ " (" ++ changes ++ ")."
             , ""
             , "tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it"
             , "wrote `Unimplemented`, which doesn't compile: replace each one. The rest is"
             , "yours to change too; it's only ever written once."
             ]
                ++ (if List.isEmpty shared then
                        []

                    else
                        [ ""
                        , "Version " ++ String.fromInt mig.new ++ " shares the modules that didn't change with earlier versions, so"
                        , "their types are the same types and are passed on as they are: " ++ String.join ", " shared ++ "."
                        , "A function of version " ++ String.fromInt mig.new ++ " can still be called as `Evergreen.V" ++ String.fromInt mig.new ++ ".<Module>.<name>`:"
                        , "`make migration` then names the module it's in, or copies it if no earlier copy has it."
                        ]
                   )
                ++ [ ""
                   , "-}"
                   , ""
                   ]
                ++ List.map (\i -> "import " ++ i)
                    (importsIn body
                        ((defs |> Dict.keys |> List.map Tuple.first |> List.filter isFrozen)
                            ++ Dict.values newHomes
                            ++ packageModules
                        )
                    )
                ++ [ "", "", body, "" ]
            )
    }


{-| The functions of a migration module (`body`) that migrate the value types of the
Model's LargeData, which it exposes: a LargeData file an older version wrote is brought
up to date with them when it is first read (`largeDataPlan`).
-}
largeDataMigrations : Dict Key Def -> Dict Key (List Bool) -> Key -> String -> List String
largeDataMigrations defs used modelKey body =
    reach defs used [ ( modelKey, keyName modelKey ) ] Set.empty []
        |> Tuple.first
        |> Set.toList
        |> List.filterMap (\key -> Dict.get key defs)
        |> List.concatMap (\def -> bodyTypes def.body |> List.concatMap largeDataItems)
        |> List.filterMap
            (\item ->
                case item of
                    TNamed key [] ->
                        Just (migrateName key)

                    _ ->
                        Nothing
            )
        |> Set.fromList
        |> Set.toList
        |> List.filter (\name -> String.contains ("\n" ++ name ++ " :") ("\n" ++ body))


migrateName : Key -> String
migrateName ( moduleName, name ) =
    "migrate_" ++ String.replace "." "_" moduleName ++ "_" ++ name


{-| The functions for the types in `queue` and the ones they need, which are those
(by their current name) that are in both versions.
-}
migrationFunctions : Mig -> List Key -> Set Key -> List String -> List String
migrationFunctions mig queue done out =
    case queue of
        [] ->
            List.reverse out

        key :: rest ->
            if Set.member key done then
                migrationFunctions mig rest done out

            else
                let
                    ( code, needs ) =
                        migrationFunction mig key
                in
                migrationFunctions mig (rest ++ Set.toList needs) (Set.insert key done) (code :: out)


{-| The current type `key` (which is what version `new` froze) and its copy in `old`.
-}
bothVersions : Mig -> Key -> Maybe ( Def, Def )
bothVersions mig key =
    Maybe.map2 Tuple.pair
        (Dict.get (homeKey mig.oldHome key) mig.defs)
        (Dict.get key mig.defs)
        |> Maybe.andThen
            (\( o, n ) ->
                if List.length o.generics == List.length n.generics then
                    Just ( o, n )

                else
                    Nothing
            )


migrationFunction : Mig -> Key -> ( String, Set Key )
migrationFunction mig key =
    case bothVersions mig key of
        Nothing ->
            ( "", Set.empty )

        Just ( oldDef, newDef ) ->
            let
                dataFlags =
                    Dict.get key mig.used |> Maybe.withDefault (List.map (\_ -> True) newDef.generics)

                mappedVars =
                    List.map2 Tuple.pair dataFlags newDef.generics |> List.filter Tuple.first |> List.map Tuple.second

                oldVars =
                    List.map2 (\o n -> ( o, n )) oldDef.generics newDef.generics |> Dict.fromList

                env =
                    { mig = mig, oldVars = oldVars }

                oldType =
                    String.join " " (keyName (homeKey mig.oldHome key) :: List.map (\g -> "old_" ++ g) newDef.generics)

                newType =
                    String.join " " (keyName (homeKey mig.newHome key) :: List.map (\g -> "new_" ++ g) newDef.generics)

                signature =
                    migrateName key
                        ++ " : "
                        ++ String.concat (List.map (\g -> "(old_" ++ g ++ " -> new_" ++ g ++ ") -> ") mappedVars)
                        ++ wrapIf (not (List.isEmpty newDef.generics)) oldType
                        ++ " -> "
                        ++ wrapIf (not (List.isEmpty newDef.generics)) newType

                params =
                    String.concat (List.map (\g -> " migrate_" ++ g) mappedVars)

                ( body, needs ) =
                    case ( unsavedCache key, oldDef.body, newDef.body ) of
                        ( Just value, _, _ ) ->
                            -- Never saved (see `unsavedValue`): the new version's empty one.
                            ( "    " ++ mig.newHome (Tuple.first key) ++ "." ++ value, Set.empty )

                        ( Nothing, Alias (TRecord oldFields), Alias (TRecord newFields) ) ->
                            let
                                r =
                                    convRecordFields env 1 oldFields newFields "old"
                            in
                            ( "    " ++ layoutRecord 4 r.fields, r.needs )

                        ( Nothing, Alias oldTy, Alias newTy ) ->
                            conv env 1 oldTy newTy "old" |> Tuple.mapFirst (\c -> "    " ++ c.expr)

                        ( Nothing, Custom oldVariants, Custom newVariants ) ->
                            let
                                branches =
                                    List.map
                                        (\( ctor, oldArgs ) ->
                                            let
                                                vars =
                                                    List.indexedMap (\i _ -> "w3_x" ++ String.fromInt i) oldArgs

                                                pattern =
                                                    String.join " " ((mig.oldHome (Tuple.first key) ++ "." ++ ctor) :: vars)
                                            in
                                            case List.filter (\( c, _ ) -> c == ctor) newVariants of
                                                [ ( _, newArgs ) ] ->
                                                    if List.length newArgs == List.length oldArgs then
                                                        let
                                                            converted =
                                                                List.map3 (\o n v -> conv env 1 o n v) oldArgs newArgs vars
                                                        in
                                                        ( "        "
                                                            ++ pattern
                                                            ++ " ->\n            "
                                                            ++ String.join " " ((mig.newHome (Tuple.first key) ++ "." ++ ctor) :: List.map (Tuple.first >> .expr >> wrapArg) converted)
                                                        , List.foldl (\( _, n ) acc -> Set.union n acc) Set.empty converted
                                                        )

                                                    else
                                                        ( "        " ++ pattern ++ " ->\n            " ++ hole (ctor ++ "'s arguments changed in " ++ mig.newLabel), Set.empty )

                                                _ ->
                                                    ( "        " ++ pattern ++ " ->\n            " ++ hole (ctor ++ " is gone in " ++ mig.newLabel), Set.empty )
                                        )
                                        oldVariants
                            in
                            ( "    case old of\n" ++ String.join "\n\n" (List.map Tuple.first branches)
                            , List.foldl (\( _, n ) acc -> Set.union n acc) Set.empty branches
                            )

                        _ ->
                            ( "    " ++ hole (keyName key ++ " became a different kind of type in " ++ mig.newLabel), Set.empty )
            in
            ( signature ++ "\n" ++ migrateName key ++ params ++ " old =\n" ++ body, needs )


wrapIf : Bool -> String -> String
wrapIf cond s =
    if cond then
        "(" ++ s ++ ")"

    else
        s


{-| Parentheses around an argument that has spaces in it.
-}
wrapArg : String -> String
wrapArg expr =
    if String.contains " " expr && not (String.startsWith "(" expr && String.endsWith ")" expr && balanced (String.slice 1 -1 expr)) then
        "(" ++ expr ++ ")"

    else
        expr


{-| Whether the brackets in a string pair up, so that `(a) (b)` isn't taken for one
bracketed expression.
-}
balanced : String -> Bool
balanced s =
    String.foldl
        (\c depth ->
            if depth < 0 then
                depth

            else if c == '(' then
                depth + 1

            else if c == ')' then
                depth - 1

            else
                depth
        )
        0
        s
        == 0


hole : String -> String
hole why =
    "Unimplemented {- " ++ why ++ " -}"


layoutRecord : Int -> List String -> String
layoutRecord indent fields =
    if List.isEmpty fields then
        "{}"

    else
        "{ " ++ String.join ("\n" ++ String.repeat indent " " ++ ", ") fields ++ "\n" ++ String.repeat indent " " ++ "}"


type alias Env =
    { mig : Mig
    , oldVars : Dict String String
    }


{-| An expression that turns `value`, of the old type, into the new type, whether it
is just `value` (the types are the same), and the user's types it needs functions for.
-}
type alias Conv =
    { expr : String, same : Bool }


convRecordFields : Env -> Int -> List ( String, Ty ) -> List ( String, Ty ) -> String -> { fields : List String, needs : Set Key, same : Bool }
convRecordFields env depth oldFields newFields value =
    let
        olds =
            Dict.fromList oldFields

        converted =
            List.map
                (\( f, newTy ) ->
                    case Dict.get f olds of
                        Just oldTy ->
                            conv env depth oldTy newTy (value ++ "." ++ f) |> Tuple.mapFirst (\c -> ( f ++ " = " ++ c.expr, c.same ))

                        Nothing ->
                            ( ( f ++ " = " ++ hole (f ++ " is new in " ++ env.mig.newLabel), False ), Set.empty )
                )
                newFields
    in
    { fields = List.map (Tuple.first >> Tuple.first) converted
    , needs = List.foldl (\( _, n ) acc -> Set.union n acc) Set.empty converted
    , same = List.length oldFields == List.length newFields && List.all (Tuple.first >> Tuple.second) converted
    }


sameConv : String -> ( Conv, Set Key )
sameConv value =
    ( { expr = value, same = True }, Set.empty )


changedConv : String -> Set Key -> ( Conv, Set Key )
changedConv expr needs =
    ( { expr = expr, same = False }, needs )


{-| Applies a conversion to a fresh variable, as a function: `identity` when the
types are the same.
-}
convFn : Env -> Int -> Ty -> Ty -> ( String, Bool, Set Key )
convFn env depth oldTy newTy =
    let
        v =
            "w3_e" ++ String.fromInt depth

        ( c, needs ) =
            conv env (depth + 1) oldTy newTy v
    in
    if c.same then
        ( "identity", True, needs )

    else if String.endsWith (" " ++ v) c.expr && not (String.contains v (String.dropRight (String.length v) c.expr)) then
        -- `\\x -> f x` is `f`.
        ( wrapArg (String.dropRight (String.length v + 1) c.expr), False, needs )

    else
        ( "(\\" ++ v ++ " -> " ++ c.expr ++ ")", False, needs )


conv : Env -> Int -> Ty -> Ty -> String -> ( Conv, Set Key )
conv env depth oldTy newTy value =
    let
        hint =
            changedConv (hole ("was " ++ describeTy env.mig.old oldTy ++ ", is " ++ describeTy env.mig.new newTy)) Set.empty

        -- Before giving up, look through the user's aliases: a type alias is only another
        -- name for its type (a record that moved into an alias in another module is the
        -- same record).
        mismatch =
            case ( expandAlias env.mig.defs oldTy, expandAlias env.mig.defs newTy ) of
                ( Nothing, Nothing ) ->
                    hint

                ( o, n ) ->
                    conv env depth (Maybe.withDefault oldTy o) (Maybe.withDefault newTy n) value
    in
    case ( oldTy, newTy ) of
        ( TUnit, TUnit ) ->
            sameConv value

        ( TVar o, TVar n ) ->
            if Dict.get o env.oldVars == Just n then
                changedConv ("migrate_" ++ n ++ " " ++ value) Set.empty

            else
                mismatch

        ( TTuple olds, TTuple news ) ->
            if List.length olds /= List.length news then
                mismatch

            else
                let
                    vars =
                        List.indexedMap (\i _ -> "w3_t" ++ String.fromInt depth ++ "_" ++ String.fromInt i) olds

                    parts =
                        List.map3 (\o n v -> conv env (depth + 1) o n v) olds news vars
                in
                if List.all (Tuple.first >> .same) parts then
                    sameConv value

                else
                    changedConv
                        ("(\\( " ++ String.join ", " vars ++ " ) -> ( " ++ String.join ", " (List.map (Tuple.first >> .expr) parts) ++ " )) " ++ value)
                        (List.foldl (\( _, n ) acc -> Set.union n acc) Set.empty parts)

        ( TRecord olds, TRecord news ) ->
            let
                v =
                    "w3_r" ++ String.fromInt depth

                r =
                    convRecordFields env (depth + 1) olds news v
            in
            if r.same then
                sameConv value

            else
                changedConv ("(\\" ++ v ++ " -> { " ++ String.join ", " r.fields ++ " }) " ++ value) r.needs

        ( TNamed oldKey oldArgs, TNamed newKey newArgs ) ->
            convNamed env depth ( oldKey, oldArgs ) ( newKey, newArgs ) value |> Maybe.withDefault mismatch

        _ ->
            mismatch


{-| The type a type alias of the user's stands for, with its arguments put in, or
Nothing when `ty` isn't one.
-}
expandAlias : Dict Key Def -> Ty -> Maybe Ty
expandAlias defs ty =
    case ty of
        TNamed key args ->
            case Dict.get key defs of
                Just def ->
                    case def.body of
                        Alias body ->
                            if List.length def.generics == List.length args then
                                Just (substituteVars (Dict.fromList (List.map2 Tuple.pair def.generics args)) body)

                            else
                                Nothing

                        Custom _ ->
                            Nothing

                Nothing ->
                    Nothing

        _ ->
            Nothing


substituteVars : Dict String Ty -> Ty -> Ty
substituteVars vars ty =
    case ty of
        TVar v ->
            Dict.get v vars |> Maybe.withDefault ty

        TTuple items ->
            TTuple (List.map (substituteVars vars) items)

        TRecord fields ->
            TRecord (List.map (Tuple.mapSecond (substituteVars vars)) fields)

        TNamed key args ->
            TNamed key (List.map (substituteVars vars) args)

        TUnit ->
            ty

        TFunction ->
            ty

        TExtensibleRecord ->
            ty

        TUnknown _ ->
            ty


convNamed : Env -> Int -> ( Key, List Ty ) -> ( Key, List Ty ) -> String -> Maybe ( Conv, Set Key )
convNamed env depth ( oldKey, oldArgs ) ( newKey, newArgs ) value =
    let
        mig =
            env.mig

        unfrozenOld =
            Tuple.mapFirst unfreezeAny oldKey
    in
    if Dict.member newKey mig.defs && not (isFrozen (Tuple.first newKey)) then
        -- One of the user's types: its function, when it's in both versions.
        if unfrozenOld == newKey && bothVersions mig newKey /= Nothing then
            let
                flags =
                    Dict.get newKey mig.used |> Maybe.withDefault (List.map (\_ -> True) newArgs)

                mappers =
                    List.map3 (\flag o n -> ( flag, o, n )) flags oldArgs newArgs
                        |> List.filter (\( flag, _, _ ) -> flag)
                        |> List.map (\( _, o, n ) -> convFn env depth o n)
            in
            if homeKey mig.newHome newKey == oldKey && List.all (\( o, n ) -> convFn env depth o n |> (\( _, isSame, _ ) -> isSame)) (List.map2 Tuple.pair oldArgs newArgs) then
                -- The new version shares the old one's copy of the type, and every argument
                -- (saved or not, like Ui.LazyCache's id) is the same: it's the same type.
                Just (sameConv value)

            else
                Just
                    (changedConv
                        (String.join " " (migrateName newKey :: List.map (\( f, _, _ ) -> f) mappers ++ [ value ]))
                        (List.foldl (\( _, _, n ) acc -> Set.union n acc) (Set.singleton newKey) mappers)
                    )

        else
            Nothing

    else if normalise oldKey /= normalise newKey then
        Nothing

    else
        case ( normalise newKey, oldArgs, newArgs ) of
            ( ( "Quantity", "Quantity" ), [ oldNumber, oldUnits ], [ newNumber, newUnits ] ) ->
                if oldNumber /= newNumber then
                    Nothing

                else if fixed oldUnits && oldUnits == newUnits then
                    Just (sameConv value)

                else
                    Just (changedConv ("Quantity.unsafe (Quantity.unwrap " ++ value ++ ")") Set.empty)

            ( ( "Dict", "Dict" ), [ oldK, oldV ], [ newK, newV ] ) ->
                if not (fixed oldK) || oldK /= newK then
                    Nothing

                else
                    let
                        ( f, isSame, needs ) =
                            convFn env depth oldV newV
                    in
                    if isSame then
                        Just (sameConv value)

                    else
                        Just (changedConv ("Dict.map (\\_ -> " ++ f ++ ") " ++ value) needs)

            ( ( "Set", "Set" ), [ o ], [ n ] ) ->
                if fixed o && o == n then
                    Just (sameConv value)

                else
                    Nothing

            ( ( "SeqDict", "SeqDict" ), [ oldK, oldV ], [ newK, newV ] ) ->
                let
                    ( fk, sameK, needsK ) =
                        convFn env depth oldK newK

                    ( f, isSame, needs ) =
                        convFn env depth oldV newV

                    pair =
                        "w3_p" ++ String.fromInt depth
                in
                if sameK && isSame then
                    Just (sameConv value)

                else if sameK then
                    Just (changedConv ("SeqDict.map (\\_ -> " ++ f ++ ") " ++ value) needs)

                else
                    -- A key of one of the program's types (its own in each version, even
                    -- when it didn't change): every key is converted, in order.
                    Just
                        (changedConv
                            ("SeqDict.fromList (List.map (\\( " ++ pair ++ "_k, " ++ pair ++ "_v ) -> ( " ++ applyFn fk (pair ++ "_k") ++ ", " ++ applyFn f (pair ++ "_v") ++ " )) (SeqDict.toList " ++ value ++ "))")
                            (Set.union needsK needs)
                        )

            ( ( "Kv", "Kv" ), [ oldK, oldV ], [ newK, newV ] ) ->
                let
                    ( fk, sameK, needsK ) =
                        convFn env depth oldK newK

                    ( f, isSame, needs ) =
                        convFn env depth oldV newV

                    pair =
                        "w3_p" ++ String.fromInt depth
                in
                if sameK && isSame then
                    Just (sameConv value)

                else if sameK then
                    Just (changedConv ("Kv.map (\\_ -> " ++ f ++ ") " ++ value) needs)

                else
                    Just
                        (changedConv
                            ("Kv.fromList (Kv.foldl (\\" ++ pair ++ "_k " ++ pair ++ "_v " ++ pair ++ "_acc -> ( " ++ applyFn fk (pair ++ "_k") ++ ", " ++ applyFn f (pair ++ "_v") ++ " ) :: " ++ pair ++ "_acc) [] " ++ value ++ ")")
                            (Set.union needsK needs)
                        )

            ( ( "SeqSet", "SeqSet" ), [ o ], [ n ] ) ->
                let
                    ( f, isSame, needs ) =
                        convFn env depth o n
                in
                if isSame then
                    Just (sameConv value)

                else
                    Just (changedConv ("SeqSet.fromList (List.map " ++ f ++ " (SeqSet.toList " ++ value ++ "))") needs)

            ( ( "LargeData", "LargeData" ), [ o ], [ n ] ) ->
                -- Migrated lazily: when the value is first used (see largeDataPlan).
                let
                    ( _, isSame, needs ) =
                        convFn env depth o n
                in
                if isSame then
                    Just (sameConv value)

                else
                    -- The item type's function is only written (and exposed,
                    -- `largeDataMigrations`): every LargeData of the type is migrated by
                    -- it, when it is first read.
                    Just (changedConv ("LargeData.migrate " ++ value) needs)

            ( ( "Result", "Result" ), [ oldE, oldA ], [ newE, newA ] ) ->
                let
                    ( fe, sameE, needsE ) =
                        convFn env depth oldE newE

                    ( fa, sameA, needsA ) =
                        convFn env depth oldA newA
                in
                if sameE && sameA then
                    Just (sameConv value)

                else
                    Just (changedConv ("Result.mapError " ++ fe ++ " (Result.map " ++ fa ++ " " ++ value ++ ")") (Set.union needsE needsA))

            ( ( container, _ ), [ o ], [ n ] ) ->
                if List.member container [ "List", "Array", "Maybe" ] then
                    let
                        ( f, isSame, needs ) =
                            convFn env depth o n
                    in
                    if isSame then
                        Just (sameConv value)

                    else
                        Just (changedConv (container ++ ".map " ++ f ++ " " ++ value) needs)

                else
                    Nothing

            ( _, [], [] ) ->
                Just (sameConv value)

            _ ->
                Nothing


{-| `f x`, for a function from `convFn`.
-}
applyFn : String -> String -> String
applyFn f x =
    if f == "identity" then
        x

    else
        f ++ " " ++ x


{-| The two names of Json's Value are the same type.
-}
normalise : Key -> Key
normalise key =
    if key == ( "Json.Decode", "Value" ) then
        ( "Json.Encode", "Value" )

    else
        key


{-| Whether a type has none of the user's types or type variables in it, so that it
is the same type in every version.
-}
fixed : Ty -> Bool
fixed ty =
    case ty of
        TVar _ ->
            False

        TUnit ->
            True

        TTuple items ->
            List.all fixed items

        TRecord fields ->
            List.all (Tuple.second >> fixed) fields

        TNamed ( moduleName, _ ) args ->
            not (isFrozen moduleName)
                && List.member moduleName builtinModules
                && List.all fixed args

        _ ->
            False


describeTy : Int -> Ty -> String
describeTy _ ty =
    renderTy packageRef False ty



-- THE MODEL AS A TREE


{-| Where `modelTreeModule` is written, in the source directory: it is checked in, as
it is a source like any other (elm-review sees what it uses), and `make` writes it again.
-}
modelTreePath : String
modelTreePath =
    "Generated/ModelTree.elm"


{-| How the Model viewer shows a named type.
-}
type TreeKind
    = -- A record or other alias, or a custom type whose variants its module exposes.
      Open Def
      -- An opaque type whose module says how to show it: `Module.modelTree<Type>`.
    | Presented String
      -- An opaque type, or one that is never saved, or one in the Model's own module
      -- (which the generated module can't import: the Model's module imports it).
    | Closed String


{-| Generated/ModelTree.elm: a `ModelTree.Tree` (elm/src/ModelTree.elm) for each type
the Model is made of, so the Model viewer can show and change it. It only sees what any
module sees: an opaque type is a leaf saying its name, unless its module exposes a
`modelTree<Type>`, which is used instead. Written as elm-format writes it, as it is
checked in.
-}
modelTreeModule : Dict String Module -> Dict Key Def -> Dict Key (List Bool) -> Key -> String
modelTreeModule modules defs used modelKey =
    let
        env =
            { modules = modules, defs = defs, used = used, home = Tuple.first modelKey }

        keys =
            treeReach env [ modelKey ] Set.empty

        openDefs =
            Set.toList keys
                |> List.filterMap
                    (\key ->
                        case treeKind env key of
                            Open def ->
                                Just def

                            _ ->
                                Nothing
                    )

        functions =
            List.map (treeFunction env) openDefs

        imports =
            Set.toList keys
                |> List.filterMap
                    (\key ->
                        case ( treeKind env key, Dict.get key defs ) of
                            ( Open _, Just { body } ) ->
                                case body of
                                    Custom _ ->
                                        Just (Tuple.first key)

                                    Alias _ ->
                                        Nothing

                            ( Presented _, _ ) ->
                                Just (Tuple.first key)

                            _ ->
                                Nothing
                    )
                |> (::) "ModelTree"
                |> Set.fromList
                |> Set.toList
    in
    String.join "\n"
        ([ "module Generated.ModelTree exposing (model)"
         , ""
         , "{-| WRITTEN BY tools/wire: DON'T EDIT IT. `make` writes it again from the Model's types."
         , ""
         , "The Model as a tree, for the Model viewer app (see elm/src/ModelTree.elm): a"
         , "`ModelTree.Tree` for each type the Model is made of. An opaque type shows as its name,"
         , "unless its module exposes a `modelTree<Type>` that says how to show it."
         , ""
         , "-}"
         , ""
         ]
            ++ List.map (\i -> "import " ++ i) imports
            ++ [ ""
               , ""
               , "model put value ="
               , "    " ++ treeFunctionName modelKey ++ " put value"
               ]
        )
        ++ String.concat (List.map (\f -> "\n\n\n" ++ f) functions)
        ++ "\n"


type alias TreeEnv =
    { modules : Dict String Module
    , defs : Dict Key Def
    , used : Dict Key (List Bool)

    -- The Model's module, which the generated module can't import.
    , home : String
    }


treeFunctionName : Key -> String
treeFunctionName ( moduleName, name ) =
    "tree_" ++ String.replace "." "_" moduleName ++ "_" ++ name


treeKind : TreeEnv -> Key -> TreeKind
treeKind env (( moduleName, name ) as key) =
    case ( Dict.get key env.defs, Dict.get moduleName env.modules ) of
        ( Just def, Just m ) ->
            case def.body of
                Alias _ ->
                    Open def

                Custom _ ->
                    if unsavedValue m name /= Nothing then
                        Closed (keyName key ++ " (not saved)")

                    else if moduleName == env.home then
                        Closed (keyName key)

                    else if exposesValue m ("modelTree" ++ name) then
                        Presented (moduleName ++ ".modelTree" ++ name)

                    else if exposesVariants m name then
                        Open def

                    else
                        Closed (keyName key)

        _ ->
            Closed (keyName key)


exposesVariants : Module -> String -> Bool
exposesVariants m name =
    case Syntax.exposingList (Syntax.value m.file.moduleDefinition) of
        All _ ->
            True

        Explicit items ->
            List.any
                (\item ->
                    case Syntax.value item of
                        TypeExpose t ->
                            t.name == name && t.open /= Nothing

                        _ ->
                            False
                )
                items


exposesValue : Module -> String -> Bool
exposesValue m name =
    let
        declared =
            List.any
                (\decl ->
                    case Syntax.value decl of
                        FunctionDeclaration f ->
                            Syntax.value (Syntax.value f.declaration).name == name

                        _ ->
                            False
                )
                m.file.declarations
    in
    declared
        && (case Syntax.exposingList (Syntax.value m.file.moduleDefinition) of
                All _ ->
                    True

                Explicit items ->
                    List.any (\item -> Syntax.value item == FunctionExpose name) items
           )


{-| The named types the tree shows the insides of, from `queue`: not those inside an
opaque type.
-}
treeReach : TreeEnv -> List Key -> Set Key -> Set Key
treeReach env queue seen =
    case queue of
        [] ->
            seen

        key :: rest ->
            if Set.member key seen then
                treeReach env rest seen

            else
                let
                    inside =
                        case treeKind env key of
                            Open def ->
                                List.concatMap (treeNamed env) (bodyTypes def.body)

                            _ ->
                                []
                in
                treeReach env (rest ++ inside) (Set.insert key seen)


{-| The program's own named types a type is made of (with those that hold data in its
arguments).
-}
treeNamed : TreeEnv -> Ty -> List Key
treeNamed env ty =
    case ty of
        TTuple items ->
            List.concatMap (treeNamed env) items

        TRecord fields ->
            List.concatMap (\( _, t ) -> treeNamed env t) fields

        TNamed key args ->
            (if Dict.member key env.defs then
                [ key ]

             else
                []
            )
                ++ List.concatMap (treeNamed env) (dataArgs env.used key args)

        _ ->
            []


treeFunction : TreeEnv -> Def -> String
treeFunction env def =
    let
        key =
            ( def.moduleName, def.name )

        params =
            String.concat (List.map (\g -> " tree_" ++ g) (treeGenerics env def))

        suffix =
            String.dropLeft (String.length "tree_") (treeFunctionName key)

        head =
            treeFunctionName key ++ params ++ " put value =\n"
    in
    case def.body of
        Alias (TRecord []) ->
            head ++ "    ModelTree.record [] ModelTree.noChild"

        Alias (TRecord fields) ->
            -- Each field's tree comes from a function of its own, `field_`, by its index:
            -- one function, rather than a lambda for each field.
            let
                fieldsName =
                    "field_" ++ suffix

                fieldCase ( name, ty ) =
                    treeHead (treeExpr env 1 ty)
                        ++ " (ModelTree.Put (\\x -> ModelTree.apply put { value | "
                        ++ name
                        ++ " = x })) value."
                        ++ name
            in
            head
                ++ "    ModelTree.record [ "
                ++ String.join ", " (List.map (\( name, _ ) -> stringLiteral name) fields)
                ++ " ] ("
                ++ fieldsName
                ++ params
                ++ " put value)\n\n\n"
                ++ fieldsName
                ++ params
                ++ " put value "
                ++ indexCases 4 (List.map fieldCase fields)

        Alias ty ->
            head ++ "    " ++ treeHead (treeExpr env 1 ty) ++ " put value"

        Custom variants ->
            let
                nullary =
                    List.filter (\( _, args ) -> List.isEmpty args) variants

                -- What each variant holds, by its index (`args_`), and the variants that hold
                -- nothing, to change to (`choose_`): functions of their own, rather than a
                -- lambda for each.
                argsName =
                    "args_" ++ suffix

                chooseName =
                    "choose_" ++ suffix

                anyArgs =
                    List.any (\( _, args ) -> not (List.isEmpty args)) variants

                argsFn =
                    if anyArgs then
                        "(" ++ argsName ++ params ++ " put value)"

                    else
                        "ModelTree.noChild"

                namesName =
                    "names_" ++ suffix

                choices =
                    if List.isEmpty nullary then
                        "[] (ModelTree.unchanged put value)"

                    else
                        namesName ++ " (" ++ chooseName ++ params ++ " put)"

                qualified ctor =
                    def.moduleName ++ "." ++ ctor

                vars args =
                    List.indexedMap (\i _ -> "a" ++ String.fromInt i) args

                pattern ( ctor, args ) =
                    String.join " " (qualified ctor :: vars args)

                branch ( ctor, args ) =
                    "        "
                        ++ String.join " " (qualified ctor :: List.map (\_ -> "_") args)
                        ++ " ->\n            ModelTree.variant "
                        ++ stringLiteral ctor
                        ++ " "
                        ++ String.fromInt (List.length args)
                        ++ " "
                        ++ argsFn
                        ++ " "
                        ++ choices

                argTree ctor args i ty =
                    treeHead (treeExpr env 1 ty)
                        ++ " (ModelTree.Put (\\new -> ModelTree.apply put ("
                        ++ String.join " "
                            (qualified ctor
                                :: List.indexedMap
                                    (\j v ->
                                        if i == j then
                                            "new"

                                        else
                                            v
                                    )
                                    (vars args)
                            )
                        ++ "))) a"
                        ++ String.fromInt i

                argsBranch ( ctor, args ) =
                    "        "
                        ++ (if List.isEmpty args then
                                qualified ctor ++ " ->\n            ModelTree.noChild i"

                            else
                                pattern ( ctor, args ) ++ " ->\n            " ++ indexExpr 12 (List.indexedMap (argTree ctor args) args)
                           )

                argsFunction =
                    if anyArgs then
                        "\n\n\n"
                            ++ argsName
                            ++ params
                            ++ " put value i =\n    case value of\n"
                            ++ String.join "\n\n" (List.map argsBranch variants)

                    else
                        ""

                chooseFunction =
                    if List.isEmpty nullary then
                        ""

                    else
                        "\n\n\n"
                            ++ namesName
                            ++ " =\n    [ "
                            ++ String.join "\n    , " (List.map (\( ctor, _ ) -> stringLiteral ctor) nullary)
                            ++ "\n    ]\n\n\n"
                            ++ chooseName
                            ++ params
                            ++ " put "
                            ++ indexCases 4 (List.map (\( ctor, _ ) -> "ModelTree.apply put " ++ qualified ctor) nullary)
            in
            head
                ++ "    case value of\n"
                ++ String.join "\n\n" (List.map branch variants)
                ++ argsFunction
                ++ chooseFunction


{-| The rest of a function whose last argument is an index (named `i`, or `_` when
there is one case): the expression for each, the last for any other index. Written at
`indent` spaces.
-}
indexCases : Int -> List String -> String
indexCases indent cases =
    case cases of
        [ only ] ->
            "_ =\n" ++ String.repeat indent " " ++ only

        _ ->
            "i =\n" ++ String.repeat indent " " ++ indexExpr indent cases


{-| An expression picking one of `cases` by the index `i`, the last for any other.
-}
indexExpr : Int -> List String -> String
indexExpr indent cases =
    case cases of
        [ only ] ->
            only

        _ ->
            "case i of\n"
                ++ String.join "\n\n"
                    (List.indexedMap
                        (\n expr ->
                            String.repeat (indent + 4) " "
                                ++ (if n == List.length cases - 1 then
                                        "_"

                                    else
                                        String.fromInt n
                                   )
                                ++ " ->\n"
                                ++ String.repeat (indent + 8) " "
                                ++ expr
                        )
                        cases
                    )


{-| The type variables of a type that hold data: each is given a `Tree`.
-}
treeGenerics : TreeEnv -> Def -> List String
treeGenerics env def =
    case Dict.get ( def.moduleName, def.name ) env.used of
        Just flags ->
            List.map2 Tuple.pair flags def.generics |> List.filter Tuple.first |> List.map Tuple.second

        Nothing ->
            def.generics


treeField : TreeEnv -> Int -> String -> String -> String -> ( String, Ty ) -> String
treeField env depth put value x ( name, ty ) =
    "( \""
        ++ name
        ++ "\", \\() -> "
        ++ treeHead (treeExpr env depth ty)
        ++ " (ModelTree.Put (\\"
        ++ x
        ++ " -> ModelTree.apply "
        ++ put
        ++ " { "
        ++ value
        ++ " | "
        ++ name
        ++ " = "
        ++ x
        ++ " })) "
        ++ value
        ++ "."
        ++ name
        ++ " )"


{-| An expression for the `Tree` of a `ty`. `depth` keeps the names of nested lambdas
apart, as Elm doesn't allow shadowing.
-}
treeExpr : TreeEnv -> Int -> Ty -> String
treeExpr env depth ty =
    case ty of
        TVar v ->
            "tree_" ++ v

        TUnit ->
            "ModelTree.unit"

        TTuple items ->
            "(ModelTree.tuple" ++ String.fromInt (List.length items) ++ String.concat (List.map (\t -> " " ++ treeExpr env depth t) items) ++ ")"

        TRecord [] ->
            "(\\_ _ -> ModelTree.record [])"

        TRecord fields ->
            let
                d =
                    String.fromInt depth

                put =
                    "put" ++ d

                value =
                    "value" ++ d
            in
            "(\\"
                ++ put
                ++ " "
                ++ value
                ++ " -> ModelTree.fields [ "
                ++ String.join ", " (List.map (treeField env (depth + 1) put value ("x" ++ d)) fields)
                ++ " ])"

        TNamed key args ->
            let
                withArgs fn =
                    case dataArgs env.used key args of
                        [] ->
                            fn

                        dataTys ->
                            "(" ++ fn ++ String.concat (List.map (\t -> " " ++ treeExpr env depth t) dataTys) ++ ")"
            in
            case Dict.get key builtins of
                Just _ ->
                    withArgs ("ModelTree." ++ builtinTree key)

                Nothing ->
                    case treeKind env key of
                        Open _ ->
                            withArgs (treeFunctionName key)

                        Presented fn ->
                            withArgs fn

                        Closed name ->
                            "(ModelTree.opaqueTree " ++ stringLiteral name ++ ")"

        _ ->
            "(ModelTree.opaqueTree \"?\")"


{-| The ModelTree function for a builtin type.
-}
builtinTree : Key -> String
builtinTree ( moduleName, name ) =
    case ( moduleName, name ) of
        ( "Time", "Posix" ) ->
            "posix"

        ( "Json.Encode", "Value" ) ->
            "json"

        ( "Json.Decode", "Value" ) ->
            "json"

        _ ->
            -- Int -> int, SeqDict -> seqDict
            String.toLower (String.left 1 name) ++ String.dropLeft 1 name


{-| A `Tree` expression applied to arguments: without the brackets around it that
elm-format takes away, unless it is a lambda.
-}
treeHead : String -> String
treeHead expr =
    if String.startsWith "(\\" expr then
        expr

    else
        unwrap expr
