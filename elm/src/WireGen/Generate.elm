module WireGen.Generate exposing (Migrating, MigrationFrom(..), Options, Parsed, SourceFile, freeze, freezeLocal, generate, generateMigration, isLocalCopyPath, isLocalPath, messageTypes, messageTypesProblem, migrating, migrationModules, migrationOf, placeholder)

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

    -- Whether the code can use Debug (`make run`, `make dev`).
    , debug : Bool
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
        , ( ( "Interned", "Interner" ), Builtin "Wire.encodeInterner" "Wire.decodeInterner" [ 0 ] )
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
generate :
    Options
    -> Parsed
    -> List SourceFile
    -> ( Parsed, Result (List String) { files : List SourceFile, warnings : List String } )
generate options parsed files =
    withModules options
        parsed
        files
        (\options2 modules modelKey msgKey configKey ->
            -- Each element told where it was made (Source.elm). Lines stay where they
            -- were, so `file` still says where everything is, apart from columns.
            generateWith
                options2
                (Dict.map (\_ m -> { m | source = Source.rewrite m.file m.source }) modules)
                modelKey
                msgKey
                configKey
                |> Result.map
                    (\result ->
                        -- SourceCode.elm holding every module's text, as it was written,
                        -- but Generated/ModelTree.elm as written here: the Code app shows
                        -- the program's sources as it was built, and a build made on the
                        -- computer (host/init/src/build.rs) brings this one back to it.
                        let
                            builtText s =
                                if s.path == modelTreePath then
                                    List.filter (\f -> f.path == s.path) result.files
                                        |> List.head
                                        |> Maybe.map .source
                                        |> Maybe.withDefault s.source

                                else
                                    s.source
                        in
                        { result
                            | files =
                                List.map
                                    (\f ->
                                        if f.path == "SourceCode.elm" then
                                            { f
                                                | source =
                                                    Source.sourceCodeModule
                                                        (List.map (\s -> ( s.path, builtText s )) files)
                                            }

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
            [ modulePart options.config
            , modulePart options.model
            , modulePart options.msg
            , "Bytes.Decode"
            , "Bytes.Encode"
            , "Persist"
            ]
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
                           , "main : Program () (Persist.Process "
                                ++ options.model
                                ++ " "
                                ++ options.msg
                                ++ ") (Persist.Msg "
                                ++ options.msg
                                ++ ")"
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
                           , "    , draftOf = Nothing"
                           , "    }"
                           , ""
                           ]
                    )
             }
           ]


{-| Parses the files, and gives `next` the modules and the Model's, Msg's and
config's names. Err if they use what they can't (`forbiddenNamesUsed`).
-}
withModules :
    Options
    -> Parsed
    -> List SourceFile
    -> (Options -> Dict String Module -> Key -> Key -> Key -> Result (List String) a)
    -> ( Parsed, Result (List String) a )
withModules options =
    withUncheckedModules (forbiddenNamesUsed options) options


withUncheckedModules :
    (List ( SourceFile, File ) -> Result (List String) ())
    -> Options
    -> Parsed
    -> List SourceFile
    -> (Options -> Dict String Module -> Key -> Key -> Key -> Result (List String) a)
    -> ( Parsed, Result (List String) a )
withUncheckedModules checkNames options before files next =
    case parseModulesWith before "" files of
        Err problems ->
            ( before, Err problems )

        Ok parsed ->
            let
                known =
                    parsedOf "" parsed.files
            in
            -- `Ui.lazy`'s calls rewritten (Lazy.elm), and the files it changed parsed again.
            case
                checkNames parsed.files
                    |> Result.andThen (\() -> Lazy.rewrite (lazyTypeText parsed.modules) parsed.files)
            of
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


{-| Err if the code as written uses a function it can't. An ordinary function can't look inside a
value of an opaque type, as it doesn't know the type; these can, or make one from nothing. With one,
an app could read every app's text boxes from the `Ui.UiState` it is given, say, or make another
app's `UiId`. So this is the whole list, checked in every build (`make` and the device's Build and
run); a new function that can do such a thing goes in it:

  - The functions written here for a type (`w3_encode_T`), which are in the type's module, and
    the modules written here, which use them. No module can name them.
  - `restricted`'s, which only some modules can use.
  - Debug, without `options.debug`.

`==` is left. It only tells whether two values are the same, so an app learns nothing more with it
unless it is given a function that makes such a value from what the app chooses.

WireCodecs' functions can be called from anywhere: their types are the ones that module lists.
The frozen modules (Evergreen) can use all but Debug. Their types aren't the ones the program runs
with, and the migrations written here have variables with such names.

-}
forbiddenNamesUsed : Options -> List ( SourceFile, File ) -> Result (List String) ()
forbiddenNamesUsed options files =
    let
        written : List String
        written =
            [ options.entry, largeDataModule, fuzzModule, migrationsModule, migrationProgram ]

        restrictions : List Restricted
        restrictions =
            restricted options

        problems : ( SourceFile, File ) -> List String
        problems ( sourceFile, file ) =
            let
                name : String
                name =
                    Syntax.moduleName (Syntax.value file.moduleDefinition) |> String.join "."

                at : Range -> String -> String
                at range text =
                    sourceFile.path ++ ", line " ++ String.fromInt range.start.row ++ ": " ++ text

                imported : List String
                imported =
                    List.filterMap
                        (\(Node range import_) ->
                            let
                                importedName : String
                                importedName =
                                    Syntax.value import_.moduleName |> String.join "."
                            in
                            if List.member importedName written then
                                Just (at range (importedName ++ " is written by tools/wire, and can't be imported"))

                            else
                                Nothing
                        )
                        file.imports

                used : List String
                used =
                    if String.contains "w3" sourceFile.source then
                        List.filterMap
                            (\( range, ( _, used_ ) ) ->
                                if String.startsWith "w3_" used_ || String.startsWith "w3l_" used_ then
                                    Just
                                        (at
                                            range
                                            (used_
                                                ++ " is written by tools/wire, for the code it writes: it would see into an opaque type"
                                            )
                                        )

                                else
                                    Nothing
                            )
                            (Source.namesIn file)

                    else
                        []

                ofRestricted : Restricted -> List String
                ofRestricted one =
                    let
                        problem : String -> Range -> String
                        problem used_ range =
                            at range
                                (used_
                                    ++ (case one.allowedIn of
                                            [] ->
                                                " can't be used"

                                            _ ->
                                                " can only be used in " ++ String.join ", " one.allowedIn
                                       )
                                    ++ ": "
                                    ++ one.why
                                )
                    in
                    if List.member name one.allowedIn || name == one.moduleName then
                        []

                    else
                        case one.what of
                            WholeModule ->
                                importsOf one.moduleName file |> List.map (Syntax.range >> problem one.moduleName)

                            Names isRestricted ->
                                namesFrom one.moduleName file
                                    |> List.filter (\( _, used_ ) -> used_ == "(..)" || isRestricted used_)
                                    |> List.map (\( range, used_ ) -> problem (one.moduleName ++ "." ++ used_) range)
            in
            if isFrozen name then
                debugUsed options sourceFile file

            else if String.startsWith "Generated." name || String.startsWith "Assets." name then
                -- Written by tools/wire and tools/assets, with these functions in them.
                imported ++ used ++ debugUsed options sourceFile file

            else
                imported ++ used ++ List.concatMap ofRestricted restrictions ++ debugUsed options sourceFile file
    in
    case List.concatMap problems files of
        [] ->
            Ok ()

        found ->
            Err found


{-| What only some modules can use of a module.
-}
type alias Restricted =
    { moduleName : String, what : RestrictedPart, allowedIn : List String, why : String }


type RestrictedPart
    = WholeModule
    | Names (String -> Bool)


{-| The packages' functions that defeat an opaque type are only used in Wire, so that this is short;
and Wire, whose functions pass some of them on, only in the OS's own modules.
-}
restricted : Options -> List Restricted
restricted options =
    [ -- LargeData's others read or write a file by any key, or change the values every app has, though
      -- they look like pure functions. `store` and `stored` also take the name of the value's type as
      -- any String, so a value can be read back as one of another type. What is allowed is listed,
      -- so a function added to LargeData isn't until it is added here.
      { moduleName = "LargeData"
      , what = Names (\name -> not (List.member name [ "set", "get", "decodeBytes", "slice", "width" ]))
      , allowedIn = [ "Wire" ]
      , why = "it could read or lose another app's data, or turn a value into one of another type"
      }
    , { moduleName = "Kv"
      , what = Names (\name -> name == "foldUnordered")
      , allowedIn = [ "Wire" ]
      , why = "its order comes from the keys' hashes, which can change, and give away what is in an opaque type. Use a SeqDict to go through the entries"
      }
    , { moduleName = "Wire"
      , what = WholeModule
      , allowedIn =
            [ "Async"
            , "AudioFile"
            , "Drawing"
            , "Effect"
            , "HostMessage"
            , "Interpreter.Native"
            , "Main"
            , "ModelTree"
            , "Persist"
            , "Pieces"
            , "Snapshot"
            , "TypeCheck"
            , "WireCodecs"
            ]
      , why = "it has functions that would see into an opaque type. WireCodecs has codecs for what an app sends"
      }
    , -- These two pass on a Kv's order, for the code written here.
      { moduleName = "Pieces"
      , what = WholeModule
      , allowedIn = [ "Effect", "Persist" ]
      , why = "it is for the code tools/wire writes"
      }
    , { moduleName = "ModelTree"
      , what = Names (\name -> name == "kv")
      , allowedIn = []
      , why = "it is for the code tools/wire writes"
      }
    , -- The function that shows what is in a type is written in their place. No app can import Main.
      { moduleName = "Inspect"
      , what = Names (\name -> List.member name [ "byWire", "changesByWire", "readByWire", "rereadByWire" ])
      , allowedIn = [ splitName options.model |> Maybe.map Tuple.first |> Maybe.withDefault "" ]
      , why = "it would see into an opaque type"
      }
    ]


importsOf : String -> File -> List (Node Import)
importsOf moduleName file =
    List.filter
        (\import_ -> String.join "." (Syntax.value (Syntax.value import_).moduleName) == moduleName)
        file.imports


{-| The names of the module's that the file uses, with where: qualified with its name or its alias,
or exposed by the import (where the import is; `(..)` for all of them).
-}
namesFrom : String -> File -> List ( Range, String )
namesFrom moduleName file =
    let
        imports : List Import
        imports =
            List.map Syntax.value (importsOf moduleName file)

        qualifiers : List (List String)
        qualifiers =
            List.map (\import_ -> Maybe.withDefault import_.moduleName import_.moduleAlias |> Syntax.value) imports

        exposed : Import -> List ( Range, String )
        exposed import_ =
            case Maybe.map Syntax.value import_.exposingList of
                Just (All range) ->
                    [ ( range, "(..)" ) ]

                Just (Explicit items) ->
                    List.filterMap
                        (\(Node range item) ->
                            case item of
                                FunctionExpose name ->
                                    Just ( range, name )

                                InfixExpose _ ->
                                    Nothing

                                TypeOrAliasExpose _ ->
                                    Nothing

                                TypeExpose _ ->
                                    Nothing
                        )
                        items

                Nothing ->
                    []
    in
    if List.isEmpty imports then
        []

    else
        List.concatMap exposed imports
            ++ List.filterMap
                (\( range, ( qualifier, name ) ) ->
                    if List.member qualifier qualifiers then
                        Just ( range, name )

                    else
                        Nothing
                )
                (Source.namesIn file)


{-| Where the module uses Debug, if this build can't have it. (Every module has Debug without
importing it, so importing it is only for another way to write it.)
-}
debugUsed : Options -> SourceFile -> File -> List String
debugUsed options sourceFile file =
    if options.debug || not (String.contains "Debug" sourceFile.source) then
        []

    else
        let
            problem : Range -> String -> String
            problem range name =
                sourceFile.path
                    ++ ", line "
                    ++ String.fromInt range.start.row
                    ++ ": "
                    ++ name
                    ++ " can only be in a build for trying things out (make run, make dev)"
        in
        List.filterMap
            (\(Node range import_) ->
                if Syntax.value import_.moduleName == [ "Debug" ] then
                    Just (problem range "import Debug")

                else
                    Nothing
            )
            file.imports
            ++ List.filterMap
                (\( range, ( qualifier, name ) ) ->
                    if qualifier == [ "Debug" ] then
                        Just (problem range ("Debug." ++ name))

                    else
                        Nothing
                )
                (Source.namesIn file)


parsedOf : String -> List ( SourceFile, File ) -> Parsed
parsedOf prefix files =
    files
        |> List.map (\( sourceFile, file ) -> ( prefix ++ sourceFile.path, ( sourceFile.source, file ) ))
        |> Dict.fromList


{-| The files parsed, and their modules by name.
-}
parseModules :
    List SourceFile
    -> Result (List String) { files : List ( SourceFile, File ), modules : Dict String Module }
parseModules =
    parseModulesWith Dict.empty ""


{-| `parseModules`, taking what's in `before` (under `prefix` and the path) for a file
with the same text.
-}
parseModulesWith :
    Parsed
    -> String
    -> List SourceFile
    -> Result (List String) { files : List ( SourceFile, File ), modules : Dict String Module }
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
withLazyKeys :
    Options
    -> Dict String Module
    -> (Options -> Dict String Module -> Key -> Key -> Key -> Result (List String) a)
    -> Result (List String) a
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
                    reach
                        defs
                        (usedParams defs)
                        [ ( ( m.name, "LazyKey" ), "the arguments of a Ui.lazy call (" ++ m.name ++ ".LazyKey)" ) ]
                        Set.empty
                        []
                        |> Tuple.second
                        |> List.reverse
                        |> List.map
                            (String.replace
                                "can't be saved"
                                "can't be compared, so it can't be a Ui.lazy argument (put the function's result in it instead)"
                            )
                )
                lazyKeys

        -- LargeData's kernel drops the values that a snapshot didn't reach (Persist,
        -- LargeData.afterSnapshot), so none may be kept where snapshots don't look: in
        -- the caches that are never saved. A Ui.Element (`picture`) in Ui.LazyCache may: the
        -- cache holds only what the last frame drew, and an element in it is only used again for a `Ui.lazy`
        -- call with an equal key. Its arguments come from the Model and hold the same LargeData.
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
                        |> List.filter
                            (\reached ->
                                not
                                    (Tuple.mapFirst unfreezeAny key
                                        == ( "Ui", "LazyCache" )
                                        && Tuple.mapFirst unfreezeAny reached
                                        == ( "Ui", "Element" )
                                    )
                            )
                        |> List.filter
                            (\reached ->
                                Dict.get reached defs
                                    |> Maybe.map (.body >> bodyMentionsLargeData)
                                    |> Maybe.withDefault False
                            )
                        |> List.map
                            (\reached ->
                                path
                                    ++ " is never saved, but "
                                    ++ keyName reached
                                    ++ " in it holds a LargeData, which only stays in memory while a snapshot reaches it: keep it in the Model instead"
                            )
                )
                caches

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
                                    reach
                                        defs
                                        (usedParams defs)
                                        (List.map (\k -> ( k, keyName k )) (namedIn item))
                                        Set.empty
                                        []
                                        |> Tuple.first
                                        |> Set.toList
                                        |> List.filter
                                            (\reached ->
                                                Dict.get reached defs
                                                    |> Maybe.map (.body >> bodyMentionsLargeData)
                                                    |> Maybe.withDefault False
                                            )
                                        |> List.head
                                        |> Maybe.map
                                            (\inner ->
                                                keyName key
                                                    ++ " has a LargeData whose value holds another LargeData (in "
                                                    ++ keyName inner
                                                    ++ ")"
                                            )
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
            if List.isEmpty lazyErrors && List.isEmpty unsavedLargeData && List.isEmpty nestedLargeData then
                next options modules modelKey msgKey configKey

            else
                Err (lazyErrors ++ unsavedLargeData ++ nestedLargeData)

        _ ->
            Err [ "--model, --msg and --config must each be Module.name" ]


generateWith :
    Options
    -> Dict String Module
    -> Key
    -> Key
    -> Key
    -> Result (List String) { files : List SourceFile, warnings : List String }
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
                ++ (Maybe.map
                        (\k -> [ ( k, keyName k ), ( localNewKey modelKey, keyName (localNewKey modelKey) ) ])
                        local
                        |> Maybe.withDefault []
                   )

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
                                    [ m.name
                                        ++ "."
                                        ++ stub.name
                                        ++ ": a function in "
                                        ++ m.name
                                        ++ " must be a `T -> Wire.Value` or a `Wire.Decoder T`"
                                    ]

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
            [ options.entry, largeDataModule, fuzzModule, migrationsModule, migrationProgram ]
                |> List.filter (\name -> Dict.member name modules)
                |> List.map
                    (\name ->
                        "there is already a module called " ++ name ++ ", and tools/wire writes one with that name"
                    )
    in
    if not (List.isEmpty (rootErrors ++ clashes)) then
        Err (rootErrors ++ clashes)

    else if not (List.isEmpty reachErrors) then
        Err (List.reverse reachErrors)

    else if
        local
            /= Nothing
            && not (Dict.member localMigrationModule modules && Dict.member (localNewKey modelKey) defs)
    then
        Err
            [ "there are types frozen on the computer (Evergreen.Local), but no migration from them ("
                ++ localMigrationModule
                ++ ") or no copy of the new ones (Evergreen.LocalNew)."
            ]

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
                        largeDataPlan
                            modules
                            defs
                            used
                            modelKey
                            versions
                            local
                            (not (List.isEmpty warnings))
                            snapshotReached
                in
                case largeData.errors of
                    (_ :: _) as problems ->
                        Err problems

                    [] ->
                        generateFiles
                            options
                            modules
                            defs
                            used
                            modelKey
                            msgKey
                            configKey
                            versions
                            local
                            warnings
                            stubs
                            snapshotReached
                            lamderaReached
                            largeData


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
    -> Result (List String) { files : List SourceFile, warnings : List String }
generateFiles options modules defs used modelKey msgKey configKey versions local warnings stubs snapshotReached lamderaReached largeData =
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
            , pieces = piecesOf defs
            }

        splits : Set Key
        splits =
            splitReach ctx (TNamed modelKey []) Set.empty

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
                        if List.member m.name codecsModules then
                            { path = m.path
                            , source =
                                writeStubs
                                    lamderaCtx
                                    m
                                    (List.filterMap (\( sm, stub ) -> ifSame sm m stub) stubs)
                            }

                        else
                            case Dict.get m.name byModule of
                                Just ds ->
                                    { path = m.path
                                    , source =
                                        addToModule
                                            splits
                                            m
                                            (List.sortBy (\( c, d ) -> ( d.name, codecPrefix c )) ds)
                                    }

                                Nothing ->
                                    { path = m.path, source = m.source }
                    )
                |> addInspection inspections modules

        inspections : Inspections
        inspections =
            inspectionsOf ctx modules

        modelShape =
            rootShape defs used identity modelKey

        -- The entry module's shapes: the structure, which a snapshot must
        -- have (see Persist.elm), and the shape with names, which a
        -- snapshot made before there were structures must have.
        entryShape key rename =
            rootStructure defs used key ++ "\n" ++ rootShape defs used rename key

        shapes =
            { model = entryShape modelKey identity
            , named = modelShape
            , structure = rootStructure defs used modelKey
            , version =
                if List.isEmpty warnings then
                    List.maximum versions |> Maybe.withDefault 0

                else
                    draftVersion versions
            , draftOf =
                if List.isEmpty warnings then
                    Nothing

                else
                    List.maximum versions |> Maybe.map (\k -> entryShape (frozenKey k modelKey) unfreezeAny)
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
            List.filter (\f -> f.path /= modelTreePath) outputs
                ++ [ { path = modelTreePath, source = modelTreeModule modules defs used modelKey }
                   , { path = String.replace "." "/" options.entry ++ ".elm"
                     , source = entryModule options configKey modelKey msgKey shapes
                     }
                   , { path = largeDataModule ++ ".elm", source = largeDataFile largeData }
                   , { path = fuzzModule ++ ".elm", source = fuzzFile ctx modules snapshotReached versions modelKey }
                   , { path = migrationsModule ++ ".elm"
                     , source =
                        migrationsFile
                            modelKey
                            (List.map (\k -> ( k, entryShape (frozenKey k modelKey) unfreezeAny )) versions)
                     }
                   ]
                ++ [ { path = "model-shape", source = modelShapeFile shapes shapes.named }
                   , { path = "model-structure", source = modelShapeFile shapes shapes.structure }
                   , { path = "version-structures"
                     , source =
                        versionStructuresFile
                            (List.map (\k -> ( k, rootStructure defs used (frozenKey k modelKey) )) versions)
                     }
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
largeDataPlan :
    Dict String Module
    -> Dict Key Def
    -> Dict Key (List Bool)
    -> Key
    -> List Int
    -> Maybe Key
    -> Bool
    -> Set Key
    -> LargeDataPlan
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
                |> List.concatMap
                    (\( key, def ) ->
                        bodyTypes def.body |> List.concatMap largeDataItems |> List.map (\item -> ( key, item ))
                    )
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
                List.map
                    (\k ->
                        stage
                            (frozenKey k modelKey)
                            (Dict.get k formats.versions |> Maybe.withDefault 0)
                            (Just (migrationModule k))
                    )
                    versions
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
                        Just
                            (Just
                                { from = from
                                , to = to
                                , migration = Maybe.withDefault "" into.migration ++ "." ++ migrateName key
                                }
                            )

                    else if
                        rootStructure defs used ( from, Tuple.second key )
                            == rootStructure defs used ( to, Tuple.second key )
                    then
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
                |> List.concatMap
                    (\l ->
                        List.concatMap
                            (\( _, steps ) ->
                                List.concatMap
                                    (\st ->
                                        [ st.from
                                        , st.to
                                        , String.join
                                            "."
                                            (List.reverse (List.drop 1 (List.reverse (String.split "." st.migration))))
                                        ]
                                    )
                                    steps
                            )
                            l.formats
                    )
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
    "pj_"
        ++ String.replace "." "_" (Tuple.first old)
        ++ "_"
        ++ Tuple.second old
        ++ "__"
        ++ String.replace "." "_" (Tuple.first new)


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
                                                                List.length ts
                                                                    == List.length us
                                                                    && List.all
                                                                        identity
                                                                        (List.map2
                                                                            (additive defs (( ok, nk ) :: seen))
                                                                            ts
                                                                            us
                                                                        )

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
                            (if isLargeCustom nvs then
                                "Bytes.Decode.unsignedInt16 Bytes.BE"

                             else
                                "Bytes.Decode.unsignedInt8"
                            )
                                ++ "\n        |> Bytes.Decode.andThen\n            (\\tag ->\n                case tag of\n"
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
                                                        ++ " ->\n                        Bytes.Decode.map (Wire."
                                                        ++ customEncoder ovs
                                                        ++ " "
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
            "(Bytes.Decode.map Bytes.Encode.sequence (decodeAll [ "
                ++ String.join ", " (List.map2 (projTy ctx) xs ys)
                ++ " ]))"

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
                            copy
                                ("(Wire.decodeQuantity " ++ dec "Wire.decodeInt" ++ ")")
                                ("(Wire.encodeQuantity " ++ dec "Wire.encodeInt" ++ ")")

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

                ( "Interned", "Interner" ) ->
                    copy ("(Wire.decodeList " ++ one ++ ")") "(Wire.encodeList identity)"

                ( "Dict", "Dict" ) ->
                    copy
                        ("(Wire.decodeList (Bytes.Decode.map Bytes.Encode.sequence (decodeAll [ "
                            ++ String.join ", " args
                            ++ " ])))"
                        )
                        "(Wire.encodeList identity)"

                ( "SeqDict", "SeqDict" ) ->
                    copy
                        ("(Wire.decodeList (Bytes.Decode.map Bytes.Encode.sequence (decodeAll [ "
                            ++ String.join ", " args
                            ++ " ])))"
                        )
                        "(Wire.encodeList identity)"

                ( "Kv", "Kv" ) ->
                    copy
                        ("(Wire.decodeList (Bytes.Decode.map Bytes.Encode.sequence (decodeAll [ "
                            ++ String.join ", " args
                            ++ " ])))"
                        )
                        "(Wire.encodeList identity)"

                ( "Maybe", "Maybe" ) ->
                    copy ("(Wire.decodeMaybe " ++ one ++ ")") "(Wire.encodeMaybe identity)"

                ( "Result", "Result" ) ->
                    case args of
                        [ e, a ] ->
                            copy ("(Wire.decodeResult " ++ e ++ " " ++ a ++ ")") "(Wire.encodeResult identity identity)"

                        _ ->
                            "Bytes.Decode.fail"

                _ ->
                    "(Bytes.Decode.succeed () |> Bytes.Decode.andThen (\\() -> "
                        ++ projectionName ( ok, nk )
                        ++ String.concat (List.map (\a -> " " ++ a) args)
                        ++ "))"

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
                                    "Fuzz.constant (Wire."
                                        ++ customEncoder variants
                                        ++ " "
                                        ++ String.fromInt (tagOf variants ctor)
                                        ++ " [])"

                                else
                                    "Fuzz.map (Wire."
                                        ++ customEncoder variants
                                        ++ " "
                                        ++ String.fromInt (tagOf variants ctor)
                                        ++ ") (Fuzz.sequence [ "
                                        ++ String.join ", " (List.map (fuzzTy ctx) tys)
                                        ++ " ])"

                            -- A variant that holds a Never (such as one whose type
                            -- argument is Never) has no values, so it is left out.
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
                                    "Fuzz.oneOf (List.filterMap identity [ "
                                        ++ String.join ", " (List.map variant list)
                                        ++ " ])"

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
    signature
        ++ "\n"
        ++ fuzzName key
        ++ " depth"
        ++ String.concat (List.map (\g -> " fz_p_" ++ g) params)
        ++ " =\n    "
        ++ body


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
    [ ( "List", "List" )
    , ( "Array", "Array" )
    , ( "Set", "Set" )
    , ( "Dict", "Dict" )
    , ( "SeqSet", "SeqSet" )
    , ( "SeqDict", "SeqDict" )
    , ( "Kv", "Kv" )
    , ( "Interned", "Interner" )
    , ( "Maybe", "Maybe" )
    ]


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
                    "(Maybe.withDefault (Fuzz.constant "
                        ++ empty
                        ++ ") (when [ "
                        ++ String.join ", " needs
                        ++ " ] "
                        ++ fuzzer
                        ++ "))"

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
            "(Fuzz.map Bytes.Encode.sequence (Fuzz.sequence [ "
                ++ String.join ", " (List.map (fuzzTy ctx) items)
                ++ " ]))"

        TRecord fields ->
            "(Fuzz.map Wire.encodeRecord (Fuzz.sequence [ "
                ++ String.join ", " (List.map (Tuple.second >> fuzzTy ctx) (byName fields))
                ++ " ]))"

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
                    "(Fuzz.map (Time.millisToPosix >> "
                        ++ enc "Wire.encodePosix"
                        ++ ") (Fuzz.intRange 0 4000000000000))"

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

                ( ( "Interned", "Interner" ), [ item ] ) ->
                    orEmpty [ item ] emptyList ("(items depth 1 " ++ fuzzTy ctx item ++ ")")

                ( ( "Dict", "Dict" ), [ k, v ] ) ->
                    orEmpty
                        [ k, v ]
                        emptyList
                        ("(items depth 1 (Fuzz.map Bytes.Encode.sequence (Fuzz.sequence [ "
                            ++ fuzzTy ctx k
                            ++ ", "
                            ++ fuzzTy ctx v
                            ++ " ])))"
                        )

                ( ( "SeqDict", "SeqDict" ), [ k, v ] ) ->
                    orEmpty
                        [ k, v ]
                        emptyList
                        ("(items depth 1 (Fuzz.map Bytes.Encode.sequence (Fuzz.sequence [ "
                            ++ fuzzTy ctx k
                            ++ ", "
                            ++ fuzzTy ctx v
                            ++ " ])))"
                        )

                ( ( "Kv", "Kv" ), [ k, v ] ) ->
                    orEmpty
                        [ k, v ]
                        emptyList
                        ("(items depth 1 (Fuzz.map Bytes.Encode.sequence (Fuzz.sequence [ "
                            ++ fuzzTy ctx k
                            ++ ", "
                            ++ fuzzTy ctx v
                            ++ " ])))"
                        )

                ( ( "Maybe", "Maybe" ), [ item ] ) ->
                    orEmpty [ item ] "(Wire.encodeMaybe identity Nothing)" ("(maybe depth " ++ fuzzTy ctx item ++ ")")

                ( ( "Result", "Result" ), [ e, a ] ) ->
                    "(result " ++ fuzzTy ctx e ++ " " ++ fuzzTy ctx a ++ ")"

                ( _, dataTys ) ->
                    if Dict.member key ctx.defs then
                        "(Fuzz.lazy (\\() -> "
                            ++ fuzzName key
                            ++ " (depth + 1)"
                            ++ String.concat (List.map (\t -> " " ++ fuzzArg ctx t) dataTys)
                            ++ "))"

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
modelShapeFile : { a | version : Int } -> String -> String
modelShapeFile shapes shape =
    String.fromInt shapes.version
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
    name
        == "LazyKey"
        && String.contains "Restored" m.source
        && String.contains "type LazyKey = Restored" (String.join " " (String.words m.source))


{-| Types that are never saved, and what they come back as: `Ui.lazy`'s keys (see
`isLazyKey`), Ui's `LazyCache`, last frame's lazy elements, which would be big and
are only a cache, and `ImageCache.ImageCache`, where image chunks are in the image
texture, which is empty after a reboot, and `VideoStream.VideoStreams`, which videos the host has, and what Doom makes from its WAD (`unsavedInDoom`). The rest of wire sees each as a type with one variant and nothing in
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

    else if unfreezeAny moduleName == "VideoStream" && name == "VideoStreams" then
        Just "noStreams"

    else if String.startsWith "ElmDoom." (unfreezeAny moduleName) then
        unsavedInDoom (unfreezeAny moduleName) name

    else if unfreezeAny moduleName == "MsgHistory" && name == "MsgHistory" then
        Just "empty"

    else if unfreezeAny moduleName == "Replay.Stepper" && name == "Stepper" then
        Just "empty"

    else if unfreezeAny moduleName == "CodeEditor.Declarations" && name == "Declarations" then
        Just "empty"

    else if unfreezeAny moduleName == "Code.Module" && name == "Text" then
        Just "NotMade"

    else
        Nothing


{-| What a game of Doom has made from the WAD, and its functions: ElmDoom.Engine.restore makes them again.
-}
unsavedInDoom : String -> String -> Maybe String
unsavedInDoom moduleName name =
    case ( moduleName, name ) of
        ( "ElmDoom.Wad", "Wad" ) ->
            Just "noWad"

        ( "ElmDoom.Data", "Data" ) ->
            Just "empty"

        ( "ElmDoom.Gfx", "Gfx" ) ->
            Just "empty"

        ( "ElmDoom.Level", "Level" ) ->
            Just "empty"

        ( "ElmDoom.Play.Env", "Hooks" ) ->
            Just "noHooks"

        ( "ElmDoom.Render.Internal", "Static" ) ->
            Just "noStatic"

        ( "ElmDoom.Render.Internal", "Lumps" ) ->
            Just "noLumps"

        ( "ElmDoom.Render.Internal", "Textures" ) ->
            Just "noTextures"

        ( "ElmDoom.Render.Internal", "Flats" ) ->
            Just "noFlats"

        ( "ElmDoom.Render.Internal", "View" ) ->
            Just "noView"

        _ ->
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
    if
        name
            == "LazyCache"
            || name
            == "ImageCache"
            || name
            == "TypeCheckCache"
            || name
            == "MsgHistory"
            || name
            == "Stepper"
            || name
            == "Declarations"
            || name
            == "VideoStreams"
            || name
            == "Text"
    then
        Custom [ ( "Empty", [] ) ]

    else
        Custom [ ( "Restored", [] ) ]



-- PARSING


parseFile : SourceFile -> Result String ( SourceFile, File )
parseFile sourceFile =
    case Syntax.parse sourceFile.source of
        Err at ->
            Err
                (sourceFile.path
                    ++ ": couldn't parse it (line "
                    ++ String.fromInt at.row
                    ++ ", column "
                    ++ String.fromInt at.column
                    ++ ")"
                )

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
                                                    , List.map
                                                        (Syntax.value >> canonical withNames)
                                                        (Syntax.value c).arguments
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
            TRecord
                (List.map
                    (\f ->
                        ( Syntax.value (Tuple.first (Syntax.value f))
                        , canonical m (Syntax.value (Tuple.second (Syntax.value f)))
                        )
                    )
                    fields
                )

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
                        |> List.filter
                            (\i ->
                                exposesType
                                    m.exposures
                                    name
                                    (String.join "." (Syntax.value i.moduleName))
                                    (Maybe.map Syntax.value i.exposingList)
                            )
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
the first kind, which spares types like `UiPixels` from needing one. Only the few types with type
variables are gone through, again and again until nothing changes; the others have none to find.
-}
usedParams : Dict Key Def -> Dict Key (List Bool)
usedParams defs =
    let
        generic : Dict Key Def
        generic =
            Dict.filter (\_ def -> not (List.isEmpty def.generics)) defs

        step current =
            Dict.map
                (\_ def ->
                    let
                        vars =
                            List.foldl (\ty acc -> Set.union (dataVars current ty) acc) Set.empty (bodyTypes def.body)
                    in
                    List.map (\g -> Set.member g vars) def.generics
                )
                generic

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
    Dict.union (loop (Dict.map (\_ def -> List.map (\_ -> False) def.generics) generic)) (Dict.map (\_ _ -> []) defs)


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
            args
                |> List.indexedMap Tuple.pair
                |> List.filter (\( i, _ ) -> List.member i b.dataArgs)
                |> List.map Tuple.second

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
                                    ": write "
                                        ++ only
                                        ++ "."
                                        ++ name
                                        ++ ", or import "
                                        ++ only
                                        ++ " exposing ("
                                        ++ name
                                        ++ ")"

                                _ ->
                                    ""
                           )
           )


reach :
    Dict Key Def
    -> Dict Key (List Bool)
    -> List ( Key, String )
    -> Set Key
    -> List String
    -> ( Set Key, List String )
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
                                            |> List.concatMap
                                                (\( name, args ) ->
                                                    List.indexedMap
                                                        (\i t ->
                                                            ( path
                                                                ++ " ("
                                                                ++ name
                                                                ++ ", argument "
                                                                ++ String.fromInt (i + 1)
                                                                ++ ")"
                                                            , t
                                                            )
                                                        )
                                                        args
                                                )
                                            |> List.foldl (\( p, t ) acc -> walk defs used p t acc) ( [], [] )

                                    Alias ty ->
                                        walk defs used path ty ( [], [] )
                        in
                        reach defs used (rest ++ List.reverse found) (Set.insert key seen) (newErrors ++ errors)


{-| The named types a type needs codecs for, each with how it was reached (for
errors), and what can't be saved.
-}
walk :
    Dict Key Def
    -> Dict Key (List Bool)
    -> String
    -> Ty
    -> ( List ( Key, String ), List String )
    -> ( List ( Key, String ), List String )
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


{-| The modules whose functions are codecs for types other than the Model: what a
program sends to a server and gets back, say. In elm/src each is a placeholder that
compiles (any body will do, such as `Wire.fail`); tools/wire writes the real codec in
its place, from its type: a `T -> Wire.Value` encodes a `T`, and a `Wire.Decoder T`
decodes one. So other code calls them as `WireCodecs.name` and gets Wire3.
-}
codecsModules : List String
codecsModules =
    [ "WireCodecs" ]


type StubKind
    = Encode
    | Decode
    | Unknown


type alias Stub =
    { name : String, kind : StubKind, ty : Ty }


codecStubs : Dict String Module -> List ( Module, Stub )
codecStubs modules =
    List.filterMap (\name -> Dict.get name modules) codecsModules
        |> List.concatMap
            (\m ->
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
                    stub.name
                        ++ " : "
                        ++ renderSig stub
                        ++ "\n"
                        ++ stub.name
                        ++ " =\n    "
                        ++ unwrap (encFn ctx m 1 stub.ty)

                Decode ->
                    stub.name
                        ++ " : "
                        ++ renderSig stub
                        ++ "\n"
                        ++ stub.name
                        ++ " =\n    "
                        ++ unwrap (decFn ctx m self 1 stub.ty)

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
                            String.lines m.source
                                |> List.drop (range.start.row - 1)
                                |> List.take (range.end.row - range.start.row + 1)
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

    -- How the types are split into pieces (`splitFunction`).
    , pieces : PiecesPlan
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


addToModule : Set Key -> Module -> List ( Ctx, Def ) -> String
addToModule splits m defs =
    let
        isSplit : ( Ctx, Def ) -> Bool
        isSplit ( c, d ) =
            not c.lamdera && Set.member ( d.moduleName, d.name ) splits

        names =
            List.concatMap
                (\( c, d ) ->
                    [ codecPrefix c ++ "encode_" ++ d.name, codecPrefix c ++ "decode_" ++ d.name ]
                        ++ (if isSplit ( c, d ) then
                                [ splitterName d.name ]

                            else
                                []
                           )
                )
                defs

        code =
            List.concatMap
                (\( c, d ) ->
                    [ encoder c m d, decoder c m d ]
                        ++ (if isSplit ( c, d ) then
                                [ splitFunction c m d ]

                            else
                                []
                           )
                )
                defs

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
                |> (if
                        String.contains (piecesModule ++ ".") joined
                            && not
                                (List.any
                                    (\i -> Syntax.value (Syntax.value i).moduleName == [ piecesModule ])
                                    m.file.imports
                                )
                    then
                        addImportAfter m ("import " ++ piecesModule)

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
                            m.file.declarations
                                |> List.map (Syntax.range >> .start >> .row)
                                |> List.minimum
                                |> Maybe.withDefault 1000000000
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
                -- After an import added before this one, which a second blank line may follow.
                case rest of
                    blank :: others ->
                        if String.startsWith "import " next && String.trim blank == "" then
                            before ++ (line :: next :: others)

                        else
                            before ++ (line :: after)

                    [] ->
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
                                            ++ layoutList
                                                12
                                                ("Wire."
                                                    ++ customEncoder variants
                                                    ++ " "
                                                    ++ String.fromInt (tagOf variants ctor)
                                                )
                                                (List.map2 (encApply ctx m 1) tys vars)
                                    )
                                    variants
                                )

                Alias (TRecord fields) ->
                    "    "
                        ++ layoutList
                            4
                            "Wire.encodeRecord"
                            (List.map (\( f, t ) -> encApply ctx m 1 t ("w3_v." ++ f)) (byName fields))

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
            (if isLargeCustom variants then
                "    Wire.decodeLargeCustom"

             else
                "    Wire.decodeCustom"
            )
                ++ "\n        (\\w3_tag ->\n            case w3_tag of\n"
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


{-| The module of the functions that split the Model (elm/src/Pieces.elm).
-}
piecesModule : String
piecesModule =
    "Pieces"


splitterName : String -> String
splitterName typeName =
    "w3_split_" ++ typeName


{-| What the types' splitters depend on.
-}
type alias PiecesPlan =
    { -- The types whose values can get big: with a String, Bytes or a collection in them.
      big : Set Key

    -- The types with a cache or a JSON value in them, whose values can't be compared
    -- (Pieces.DontCompare).
    , incomparable : Set Key

    -- Those that are never the same as another to Inspect: with a type in them that it can't look into.
    , opaque : Set Key
    }


piecesOf : Dict Key Def -> PiecesPlan
piecesOf defs =
    let
        -- What each type mentions, but for what is in a LargeData.
        mentions : Dict Key (Set Key)
        mentions =
            Dict.map
                (\key def ->
                    if isUnsaved key then
                        Set.empty

                    else
                        List.foldl
                            (\ty acc -> Set.union (mentionedOutsideLargeData ty) acc)
                            Set.empty
                            (bodyTypes def.body)
                )
                defs

        mentionedBy : Dict Key (Set Key)
        mentionedBy =
            Dict.foldl
                (\key keys acc ->
                    Set.foldl
                        (\k -> Dict.update k (\by -> Just (Set.insert key (Maybe.withDefault Set.empty by))))
                        acc
                        keys
                )
                Dict.empty
                mentions

        leadingTo : List Key -> Set Key
        leadingTo keys =
            List.foldl (\key acc -> Set.union (reachableFrom mentionedBy key) acc) (Set.fromList keys) keys
    in
    { big = leadingTo bigBuiltins
    , incomparable =
        leadingTo
            ([ ( "Json.Encode", "Value" ), ( "Json.Decode", "Value" ) ]
                ++ List.filter isUnsaved (Dict.keys defs)
            )
    , opaque =
        leadingTo
            ([ ( "Json.Encode", "Value" ), ( "Json.Decode", "Value" ) ]
                ++ List.filter isOpaque (Dict.keys defs)
            )
    }


bigBuiltins : List Key
bigBuiltins =
    [ ( "String", "String" )
    , ( "Bytes", "Bytes" )
    , ( "List", "List" )
    , ( "Array", "Array" )
    , ( "Set", "Set" )
    , ( "Dict", "Dict" )
    , ( "SeqSet", "SeqSet" )
    , ( "SeqDict", "SeqDict" )
    , ( "Kv", "Kv" )
    , ( "Interned", "Interner" )
    , ( "Json.Encode", "Value" )
    , ( "Json.Decode", "Value" )
    ]


isUnsaved : Key -> Bool
isUnsaved key =
    unsavedCache key /= Nothing || Tuple.second key == "LazyKey"


{-| The named types a type mentions, but for what is in a LargeData.
-}
mentionedOutsideLargeData : Ty -> Set Key
mentionedOutsideLargeData ty =
    case ty of
        TNamed ( "LargeData", "LargeData" ) _ ->
            Set.singleton ( "LargeData", "LargeData" )

        TNamed key args ->
            List.foldl (\arg acc -> Set.union (mentionedOutsideLargeData arg) acc) (Set.singleton key) args

        TTuple parts ->
            List.foldl (\part acc -> Set.union (mentionedOutsideLargeData part) acc) Set.empty parts

        TRecord fields ->
            List.foldl (\( _, part ) acc -> Set.union (mentionedOutsideLargeData part) acc) Set.empty fields

        TVar _ ->
            Set.empty

        TUnit ->
            Set.empty

        TFunction ->
            Set.empty

        TExtensibleRecord ->
            Set.empty

        TUnknown _ ->
            Set.empty


mentionsAny : Set Key -> Ty -> Bool
mentionsAny keys ty =
    not (Set.isEmpty (Set.intersect keys (mentionedOutsideLargeData ty)))


isBig : Ctx -> Ty -> Bool
isBig ctx ty =
    mentionsAny ctx.pieces.big ty


unchangedOf : Ctx -> Ty -> String
unchangedOf ctx ty =
    if mentionsAny ctx.pieces.incomparable ty then
        "Pieces.DontCompare"

    else
        "Pieces.Keep"


{-| The program's types that get a splitter: those that can be big, and that a big Model's
parts are made of. A type with type variables isn't split: it is one piece.
-}
splitReach : Ctx -> Ty -> Set Key -> Set Key
splitReach ctx ty seen =
    let
        all : List Ty -> Set Key
        all types =
            List.foldl (splitReach ctx) seen types
    in
    if not (isBig ctx ty) then
        seen

    else
        case ty of
            TTuple parts ->
                all parts

            TRecord fields ->
                all (List.map Tuple.second fields)

            TNamed key args ->
                if Set.member key splitBuiltins then
                    all args

                else
                    case ( Dict.get key ctx.defs, args ) of
                        ( Just def, [] ) ->
                            if Set.member key seen || isUnsaved key || isInOnePiece key then
                                seen

                            else
                                List.foldl (splitReach ctx) (Set.insert key seen) (bodyTypes def.body)

                        _ ->
                            seen

            TVar _ ->
                seen

            TUnit ->
                seen

            TFunction ->
                seen

            TExtensibleRecord ->
                seen

            TUnknown _ ->
                seen


{-| Doom's own types but for its settings: a game it plays (half a megabyte). Its snapshots aren't split, and
Inspect only names them. Splitters and Inspect for those records, with everything about a level in them, took
eco several GB of memory, and it doesn't get through a `case` over the names of all 967 of Doom's States.
-}
isInOnePiece : Key -> Bool
isInOnePiece ( moduleName, _ ) =
    String.startsWith "ElmDoom." (unfreezeAny moduleName) && unfreezeAny moduleName /= "ElmDoom.Config"


{-| The packages' types that Pieces.elm splits, by the function that does.
-}
splitBuiltins : Set Key
splitBuiltins =
    Set.fromList
        [ ( "List", "List" )
        , ( "Array", "Array" )
        , ( "Set", "Set" )
        , ( "Dict", "Dict" )
        , ( "SeqSet", "SeqSet" )
        , ( "SeqDict", "SeqDict" )
        , ( "Kv", "Kv" )
        , ( "Maybe", "Maybe" )
        ]


{-| `w3_split_T`: a `T` as pieces, given what it was in the last snapshot (Pieces.elm).
-}
splitFunction : Ctx -> Module -> Def -> String
splitFunction ctx m def =
    let
        name =
            splitterName def.name

        body =
            case def.body of
                Alias (TRecord fields) ->
                    "    " ++ splitRecord ctx m 4 "w3_old" "w3_v" fields

                Alias ty ->
                    "    (" ++ splitterFor ctx m 4 ty ++ ").split w3_old w3_v"

                Custom variants ->
                    "    case w3_v of\n"
                        ++ String.join "\n\n" (List.map (splitVariant ctx m variants) variants)
    in
    name
        ++ " : Pieces.Before "
        ++ def.name
        ++ " -> "
        ++ def.name
        ++ " -> Pieces.Draft\n"
        ++ name
        ++ " w3_old w3_v =\n"
        ++ body


splitVariant : Ctx -> Module -> List ( String, List Ty ) -> ( String, List Ty ) -> String
splitVariant ctx m variants ( ctor, tys ) =
    let
        var i =
            "w3_x" ++ String.fromInt i

        pattern =
            "        " ++ String.join " " (ctor :: List.indexedMap (\i _ -> var i) tys) ++ " ->\n            "

        -- An argument's value in a value that is this variant.
        getter i =
            "(\\w3_o ->\n                    case w3_o of\n                        "
                ++ String.join " "
                    (ctor
                        :: List.indexedMap
                            (\j _ ->
                                if i == j then
                                    "w3_y"

                                else
                                    "_"
                            )
                            tys
                    )
                ++ " ->\n                            Just w3_y"
                ++ (if List.length variants > 1 then
                        "\n\n                        _ ->\n                            Nothing"

                    else
                        ""
                   )
                ++ "\n                  )"

        parts =
            splitParts
                (List.indexedMap Tuple.pair tys |> List.map (\( i, ty ) -> ( ( i, isBig ctx ty ), ty )))
                (\( _, big ) -> big)
    in
    pattern
        ++ layoutGroup 12
            "w3_old"
            (List.indexedMap
                (\index part ->
                    case part of
                        SmallParts small ->
                            let
                                encoded =
                                    List.map (\( ( i, _ ), ty ) -> encApply ctx m 1 ty (var i)) small
                            in
                            if index == 0 then
                                "Pieces.fixed (Wire."
                                    ++ customEncoder variants
                                    ++ " "
                                    ++ String.fromInt (tagOf variants ctor)
                                    ++ " [ "
                                    ++ String.join ", " encoded
                                    ++ " ])"

                            else
                                "Pieces.fixed (Wire.encodeRecord [ " ++ String.join ", " encoded ++ " ])"

                        BigPart ( ( i, _ ), ty ) ->
                            "Pieces.argument w3_old "
                                ++ String.fromInt index
                                ++ " "
                                ++ getter i
                                ++ " ("
                                ++ splitterFor ctx m 16 ty
                                ++ ") "
                                ++ var i
                )
                (case parts of
                    (SmallParts _) :: _ ->
                        parts

                    _ ->
                        -- The variant's number.
                        SmallParts [] :: parts
                )
            )


type SplitPart a
    = SmallParts (List a)
    | BigPart a


{-| Each big part on its own, and the small ones between them together.
-}
splitParts : List ( a, b ) -> (a -> Bool) -> List (SplitPart ( a, b ))
splitParts all isBigPart =
    List.foldr
        (\part done ->
            if isBigPart (Tuple.first part) then
                BigPart part :: done

            else
                case done of
                    (SmallParts small) :: rest ->
                        SmallParts (part :: small) :: rest

                    _ ->
                        SmallParts [ part ] :: done
        )
        []
        all


splitRecord : Ctx -> Module -> Int -> String -> String -> List ( String, Ty ) -> String
splitRecord ctx m indent old value fields =
    layoutGroup indent
        old
        (splitParts (List.map (\( f, ty ) -> ( ( f, isBig ctx ty ), ty )) (byName fields)) Tuple.second
            |> List.indexedMap
                (\index part ->
                    case part of
                        SmallParts small ->
                            "Pieces.fixed (Wire.encodeRecord [ "
                                ++ String.join
                                    ", "
                                    (List.map (\( ( f, _ ), ty ) -> encApply ctx m 1 ty (value ++ "." ++ f)) small)
                                ++ " ])"

                        BigPart ( ( f, _ ), ty ) ->
                            "Pieces.field "
                                ++ old
                                ++ " "
                                ++ String.fromInt index
                                ++ " ."
                                ++ f
                                ++ " ("
                                ++ splitterFor ctx m (indent + 4) ty
                                ++ ") "
                                ++ value
                )
        )


layoutGroup : Int -> String -> List String -> String
layoutGroup indent old parts =
    let
        pad =
            "\n" ++ String.repeat (indent + 4) " "
    in
    "Pieces.group " ++ old ++ pad ++ "[ " ++ String.join (pad ++ ", ") parts ++ pad ++ "]"


{-| An expression for the Pieces.Splitter of a `ty`, without parentheses around it.
-}
splitterFor : Ctx -> Module -> Int -> Ty -> String
splitterFor ctx m indent ty =
    let
        unchanged =
            unchangedOf ctx ty

        leaf =
            "Pieces.leaf " ++ unchanged ++ " " ++ encoderArgument (encFn ctx m 1 ty)

        nested item =
            " (" ++ splitterFor ctx m indent item ++ ")"

        items function args =
            "Pieces." ++ function ++ " Wire.encodeSnapshotInt" ++ String.concat (List.map nested args)
    in
    if not (isBig ctx ty) then
        leaf

    else
        case ty of
            TTuple parts ->
                "Pieces.tuple" ++ String.fromInt (List.length parts) ++ String.concat (List.map nested parts)

            TRecord fields ->
                let
                    -- Nested records' names mustn't clash.
                    suffix =
                        String.fromInt indent
                in
                "Pieces.splitter "
                    ++ unchanged
                    ++ " "
                    ++ encoderArgument (encFn ctx m 1 ty)
                    ++ " (\\w3_old"
                    ++ suffix
                    ++ " w3_v"
                    ++ suffix
                    ++ " -> "
                    ++ splitRecord ctx m (indent + 4) ("w3_old" ++ suffix) ("w3_v" ++ suffix) fields
                    ++ ")"

            TNamed key args ->
                case ( key, args ) of
                    ( ( "List", "List" ), [ item ] ) ->
                        items "list" [ item ]

                    ( ( "Array", "Array" ), [ item ] ) ->
                        items "array" [ item ]

                    ( ( "Set", "Set" ), [ item ] ) ->
                        items "set" [ item ]

                    ( ( "SeqSet", "SeqSet" ), [ item ] ) ->
                        items "seqSet" [ item ]

                    ( ( "Dict", "Dict" ), [ k, v ] ) ->
                        items "dict" [ k, v ]

                    ( ( "SeqDict", "SeqDict" ), [ k, v ] ) ->
                        items "seqDict" [ k, v ]

                    ( ( "Kv", "Kv" ), [ k, v ] ) ->
                        items "kv" [ k, v ]

                    ( ( "Maybe", "Maybe" ), [ item ] ) ->
                        "Pieces.maybe" ++ nested item

                    ( _, [] ) ->
                        if Dict.member key ctx.defs && not (isUnsaved key || isInOnePiece key) then
                            "Pieces.splitter "
                                ++ unchanged
                                ++ " "
                                ++ encoderArgument (encFn ctx m 1 ty)
                                ++ " "
                                ++ qualify m (Tuple.first key) (splitterName (Tuple.second key))

                        else
                            leaf

                    _ ->
                        leaf

            TVar _ ->
                leaf

            TUnit ->
                leaf

            TFunction ->
                leaf

            TExtensibleRecord ->
                leaf

            TUnknown _ ->
                leaf


{-| An encoder as an argument: `encFn` gives a name, or an expression in parentheses.
-}
encoderArgument : String -> String
encoderArgument encoderExpr =
    if String.contains " " encoderExpr && not (String.startsWith "(" encoderExpr) then
        "(" ++ encoderExpr ++ ")"

    else
        encoderExpr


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
            "(Wire.encodeTuple"
                ++ String.fromInt (List.length items)
                ++ String.concat (List.map (\t -> " " ++ encFn ctx m depth t) items)
                ++ ")"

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
                            ( qualify m (Tuple.first key) (codecPrefix ctx ++ "encode_" ++ Tuple.second key)
                            , dataArgs ctx.used key args
                            )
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
        "Wire.encodeRecord [ "
            ++ String.join ", " (List.map (\( f, t ) -> encApply ctx m depth t (v ++ "." ++ f)) (byName fields))
            ++ " ]"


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
    decAll (\values -> String.join " " (ctor :: values)) (List.map (decFn ctx m self depth) tys)


{-| Decodes a record: its fields in the order of their names, as Wire3 writes them.
-}
decRecord : Ctx -> Module -> Key -> Int -> List ( String, Ty ) -> List String
decRecord ctx m self depth fields =
    let
        sorted =
            byName fields
    in
    decAll
        (\values ->
            if List.isEmpty values then
                "{}"

            else
                "{ " ++ String.join ", " (List.map2 (\( f, _ ) value -> f ++ " = " ++ value) sorted values) ++ " }"
        )
        (List.map (\( _, ty ) -> decFn ctx m self (depth + 1) ty) sorted)


{-| Runs `decoders` in order. `build` gives what they make, from an expression for each
one's value.

More than five are decoded in groups of up to five, each into a small record, and more
than 25 in groups of groups. Applying a function to one value after another
(`succeed f |> andMap a |> andMap b ...`) would be simpler, but each step's type then has
the types of all the values still to come in it, and eco makes every step again for its own
type: for a big record such as the Model that took gigabytes of memory.

-}
decAll : (List String -> String) -> List String -> List String
decAll build decoders =
    case groupsOf (groupSize (List.length decoders)) decoders of
        [] ->
            [ "Wire.succeed " ++ build [] ]

        groups ->
            let
                parts : List { decoder : String, values : String -> List String }
                parts =
                    List.map decGroup groups

                vars : List String
                vars =
                    List.indexedMap (\i _ -> "w3_f" ++ String.fromInt i) parts
            in
            ("Wire.map"
                ++ String.fromInt (List.length parts)
                ++ " (\\"
                ++ String.join " " vars
                ++ " -> "
                ++ build (List.concat (List.map2 .values parts vars))
                ++ ")"
            )
                :: List.map .decoder parts


{-| A decoder for the values of some decoders, and expressions for each of those, given one
for what it decodes.
-}
decGroup : List String -> { decoder : String, values : String -> List String }
decGroup decoders =
    case decoders of
        [ decoder_ ] ->
            { decoder = decoder_, values = List.singleton }

        _ ->
            let
                parts : List { decoder : String, values : String -> List String }
                parts =
                    List.map decGroup (groupsOf (groupSize (List.length decoders)) decoders)

                names : List String
                names =
                    List.indexedMap (\i _ -> "w3_p" ++ String.fromInt i) parts
            in
            { decoder =
                "(Wire.map"
                    ++ String.fromInt (List.length parts)
                    ++ " (\\"
                    ++ String.join " " names
                    ++ " -> { "
                    ++ String.join ", " (List.map (\n -> n ++ " = " ++ n) names)
                    ++ " }) "
                    ++ String.join " " (List.map .decoder parts)
                    ++ ")"
            , values = \value -> List.concat (List.map2 (\part n -> part.values (value ++ "." ++ n)) parts names)
            }


{-| How many of `count` things go in a group, for five groups at most: 1, 5, 25...
-}
groupSize : Int -> Int
groupSize count =
    if count <= 5 then
        1

    else
        5 * groupSize ((count + 4) // 5)


groupsOf : Int -> List a -> List (List a)
groupsOf size items =
    if List.isEmpty items then
        []

    else
        List.take size items :: groupsOf size (List.drop size items)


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


{-| A byte can't tell more variants apart (Wire.encodeLargeCustom).
-}
isLargeCustom : List variant -> Bool
isLargeCustom variants =
    List.length variants > 256


customEncoder : List variant -> String
customEncoder variants =
    if isLargeCustom variants then
        "encodeLargeCustom"

    else
        "encodeCustom"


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
            "(Wire.decodeTuple"
                ++ String.fromInt (List.length items)
                ++ String.concat (List.map (\t -> " " ++ decFn ctx m self depth t) items)
                ++ ")"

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
                            ( qualify m (Tuple.first key) (codecPrefix ctx ++ "decode_" ++ Tuple.second key)
                            , dataArgs ctx.used key args
                            )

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
shapeWith :
    Dict Key (List Bool)
    -> (Key -> String)
    -> (List ( String, String ) -> List ( String, String ))
    -> Def
    -> String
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
                    "{"
                        ++ String.join
                            ","
                            (order (List.map (\( f, t ) -> ( f, f ++ ":" ++ tyShape t )) fields)
                                |> List.map Tuple.second
                            )
                        ++ "}"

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
            String.join
                "|"
                (order (List.map (\( c, tys ) -> ( c, String.join " " (c :: List.map tyShape tys) )) variants)
                    |> List.map Tuple.second
                )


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
                (\i k ->
                    String.fromInt i
                        ++ "="
                        ++ (Dict.get k defs |> Maybe.map (shapeWith used name byName) |> Maybe.withDefault "?")
                )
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
                        structureOrder
                            defs
                            used
                            (rest ++ structureRefs defs used def.body)
                            (Set.insert key seen)
                            (key :: found)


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


{-| The types of the messages a Lamdera app's frontend and backend send each other (`roots`), and
the types those are made of, one to a line: what decides their bytes, as `rootStructure` has it.

    Types.ToBackend = GetUser @2|SignIn String

The type's own name is only there to be read. An alias is written out where it is used, as its
bytes don't tell that there is one.

-}
messageTypes : List SourceFile -> List String -> Result (List String) (List String)
messageTypes files roots =
    parseModules files
        |> Result.andThen
            (\{ modules } ->
                let
                    written : Dict Key Def
                    written =
                        allDefs modules

                    defs : Dict Key Def
                    defs =
                        written
                            |> Dict.filter (\_ def -> not (isAlias def))
                            |> Dict.map (\_ def -> { def | body = bodyWithoutAliases written def.body })

                    used : Dict Key (List Bool)
                    used =
                        usedParams defs

                    keys : List Key
                    keys =
                        List.filterMap splitName roots

                    missing : List String
                    missing =
                        List.filter (\key -> not (Dict.member key defs)) keys
                            |> List.map (\key -> "there is no type " ++ keyName key ++ " in the source files")

                    ( _, errors ) =
                        reach defs used (List.map (\key -> ( key, keyName key )) keys) Set.empty []

                    order : List Key
                    order =
                        structureOrder defs used keys Set.empty []

                    index : Dict Key String
                    index =
                        order |> List.indexedMap (\i key -> ( key, "@" ++ String.fromInt i )) |> Dict.fromList
                in
                case missing ++ errors of
                    [] ->
                        order
                            |> List.filterMap
                                (\key ->
                                    Dict.get key defs
                                        |> Maybe.map
                                            (\def ->
                                                keyName key
                                                    ++ " = "
                                                    ++ shapeWith
                                                        used
                                                        (\k -> Dict.get k index |> Maybe.withDefault (keyName k))
                                                        byName
                                                        def
                                            )
                                )
                            |> Ok

                    problems ->
                        Err problems
            )


isAlias : Def -> Bool
isAlias def =
    case def.body of
        Alias _ ->
            True

        Custom _ ->
            False


bodyWithoutAliases : Dict Key Def -> Body -> Body
bodyWithoutAliases defs body =
    case body of
        Custom variants ->
            Custom (List.map (Tuple.mapSecond (List.map (withoutAliases defs Dict.empty))) variants)

        Alias ty ->
            Alias (withoutAliases defs Dict.empty ty)


{-| A type with the aliases in it written out, and its type variables replaced by `vars`.
-}
withoutAliases : Dict Key Def -> Dict String Ty -> Ty -> Ty
withoutAliases defs vars ty =
    case ty of
        TVar name ->
            Dict.get name vars |> Maybe.withDefault ty

        TUnit ->
            ty

        TTuple items ->
            TTuple (List.map (withoutAliases defs vars) items)

        TRecord fields ->
            TRecord (List.map (Tuple.mapSecond (withoutAliases defs vars)) fields)

        TNamed key args ->
            let
                newArgs : List Ty
                newArgs =
                    List.map (withoutAliases defs vars) args
            in
            case Dict.get key defs |> Maybe.map (\def -> ( def.generics, def.body )) of
                Just ( generics, Alias aliased ) ->
                    if Dict.member key builtins then
                        TNamed key newArgs

                    else
                        -- SkipHaltCheck: Elm has no aliases that name themselves
                        withoutAliases defs (Dict.fromList (List.map2 Tuple.pair generics newArgs)) aliased

                _ ->
                    TNamed key newArgs

        TFunction ->
            ty

        TExtensibleRecord ->
            ty

        TUnknown _ ->
            ty


{-| What is different in `messageTypes` of ours from the server's, which were saved. Only the first
type that differs: a type more or less gives the ones after it other numbers.
-}
messageTypesProblem : { ours : List String, server : List String } -> Maybe String
messageTypesProblem { ours, server } =
    let
        split : String -> ( String, String )
        split line =
            case String.split " = " line of
                name :: rest ->
                    ( name, String.join " = " rest )

                [] ->
                    ( line, "" )

        ourTypes : List ( String, String )
        ourTypes =
            List.map split ours

        serverTypes : List ( String, String )
        serverTypes =
            List.map split server

        differing : Maybe ( ( String, String ), ( String, String ) )
        differing =
            List.map2 Tuple.pair ourTypes serverTypes
                |> List.filter (\( a, b ) -> Tuple.second a /= Tuple.second b)
                |> List.head
    in
    case differing of
        Just ( ( ourName, our ), ( serverName, theirs ) ) ->
            let
                ourVariants : List String
                ourVariants =
                    String.split "|" our

                serverVariants : List String
                serverVariants =
                    String.split "|" theirs

                only : List ( String, String ) -> List String -> List String -> String
                only types variants others =
                    case List.filter (\variant -> not (List.member variant others)) variants of
                        [] ->
                            "nothing more"

                        some ->
                            List.map (typesNamed types) some |> String.join " | "
            in
            ourName
                ++ " isn't the type that the server has, "
                ++ serverName
                ++ ".\n    only here: "
                ++ only ourTypes ourVariants serverVariants
                ++ "\n    only there: "
                ++ only serverTypes serverVariants ourVariants
                |> Just

        Nothing ->
            if List.length ours == List.length server then
                Nothing

            else
                Just "the messages here are made of a different number of types than the server's"


{-| `messageTypes`' numbers as the types' names.
-}
typesNamed : List ( String, String ) -> String -> String
typesNamed types text =
    List.foldr
        (\( i, ( name, _ ) ) acc -> String.replace ("@" ++ String.fromInt i) name acc)
        text
        (List.indexedMap Tuple.pair types)



-- THE PROGRAM


type alias Shapes =
    { -- The Model's structure and shape, a line each: Persist.elm reads them so.
      model : String

    -- model-shape's, as rootShape gives it, and model-structure's.
    , named : String
    , structure : String

    -- The newest version, or for a draft build, the one after it.
    , version : Int

    -- For a draft build: the newest version's, as `model` is.
    , draftOf : Maybe String
    }


entryModule : Options -> Key -> Key -> Key -> Shapes -> String
entryModule options configKey modelKey msgKey shapes =
    let
        modelType =
            keyName modelKey

        msgType =
            keyName msgKey

        imports =
            [ Tuple.first configKey, Tuple.first modelKey, Tuple.first msgKey, "Persist" ]
                |> Set.fromList
                |> Set.toList
                |> List.map (\i -> "import " ++ i)
    in
    String.join "\n"
        ([ "module " ++ options.entry ++ " exposing (codecs, main)"
         , ""
         , "{-| Written by tools/wire: the program, with the codecs Persist.elm saves the Model with."
         ]
            ++ (if shapes.draftOf /= Nothing then
                    [ ""
                    , "elmos-draft-build: the Model's types have changed since version "
                        ++ String.fromInt (shapes.version - 1)
                        ++ ", and there's no"
                    , "migration yet, so they are called version "
                        ++ String.fromInt shapes.version
                        ++ " here. Only for trying things out:"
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
               , "main : Program () (Persist.Process "
                    ++ modelType
                    ++ " "
                    ++ msgType
                    ++ ") (Persist.Msg "
                    ++ msgType
                    ++ ")"
               , "main ="
               , "    Persist.program " ++ keyName configKey ++ " codecs"
               , ""
               , ""
               , "codecs : Persist.Codecs " ++ modelType
               , "codecs ="
               , "    { encodeModel = " ++ Tuple.first modelKey ++ ".w3_encode_" ++ Tuple.second modelKey
               , "    , splitModel = " ++ Tuple.first modelKey ++ "." ++ splitterName (Tuple.second modelKey)
               , "    , modelDecoder = " ++ Tuple.first modelKey ++ ".w3_decode_" ++ Tuple.second modelKey
               , "    , version = " ++ String.fromInt shapes.version
               , "    , modelShape = " ++ stringLiteral shapes.model
               , case shapes.draftOf of
                    Just shape ->
                        "    , draftOf = Just " ++ stringLiteral shape

                    Nothing ->
                        "    , draftOf = Nothing"
               , "    }"
               , ""
               ]
        )


stringLiteral : String -> String
stringLiteral s =
    "\"" ++ (s |> String.replace "\\" "\\\\" |> String.replace "\"" "\\\"" |> String.replace "\n" "\\n") ++ "\""



-- THE MIGRATION PROGRAM


{-| The types a migration program reads: a frozen version's, or those of the build running on the
computer, which `freezeLocal` froze there (Evergreen.Local).
-}
type MigrationFrom
    = FromVersion Int
    | FromLocal


migrationProgram : String
migrationProgram =
    "Migration"


{-| A migration program's types, and the modules of the migrations between them, in order.
-}
type alias Migrating =
    { from : Key
    , to : Key
    , steps : List String

    -- The newest version, which a Model migrated to the program's own types is called too.
    , version : Int
    }


{-| Given the paths of the source files: from `from`'s types to the newest version's, or from the
running build's to the new ones' copy (Evergreen.LocalNew).
-}
migrating : Options -> MigrationFrom -> List String -> Result String Migrating
migrating options from paths =
    case splitName options.model of
        Just modelKey ->
            migratingModel modelKey from paths

        Nothing ->
            Err "--model must be Module.name"


migratingModel : Key -> MigrationFrom -> List String -> Result String Migrating
migratingModel modelKey from paths =
    let
        frozenPath : Int -> String
        frozenPath k =
            modulePath (Tuple.first (frozenKey k modelKey))

        versions : List Int
        versions =
            List.filterMap
                (\path ->
                    case String.split "/" path of
                        "Evergreen" :: v :: _ ->
                            String.toInt (String.dropLeft 1 v)
                                |> Maybe.andThen
                                    (\k ->
                                        if frozenPath k == path then
                                            Just k

                                        else
                                            Nothing
                                    )

                        _ ->
                            Nothing
                )
                paths
    in
    case List.maximum versions of
        Nothing ->
            Err "there are no frozen versions (Evergreen) in the source files"

        Just latest ->
            case from of
                FromLocal ->
                    Ok
                        { from = localKey modelKey
                        , to = localNewKey modelKey
                        , steps = [ localMigrationModule ]
                        , version = latest
                        }

                FromVersion k ->
                    if k < latest && List.member k versions then
                        Ok
                            { from = frozenKey k modelKey
                            , to = frozenKey latest modelKey
                            , steps = List.map migrationModule (List.range (k + 1) latest)
                            , version = latest
                            }

                    else
                        Err
                            ("there is no version "
                                ++ String.fromInt k
                                ++ " before the newest one, "
                                ++ String.fromInt latest
                            )


{-| The modules a migration program is made of, apart from what these import.
-}
migrationModules : Migrating -> List String
migrationModules plan =
    "Snapshot" :: "Wire" :: Tuple.first plan.from :: Tuple.first plan.to :: plan.steps


{-| The files of a program that turns a snapshot of `from`'s types into one of the newer types
(Snapshot.migrate), to be compiled and run once, by the host, before a build of the newer types
starts (host/common/src/migration.rs). So the program itself has no migrations, which it would
spend most of its compile on.

`files` are the modules from `migrationModules` and all they import. Only the Model's types in the
first and the last version get codecs: in between, each migration is given what the one before it
made. `structures` is `version-structures`, as `generate` writes it for the same sources: a LargeData
that a migration makes is saved as its version's format (`moduleFormat`), which can be any version's.

-}
generateMigration :
    Options
    -> { plan : Migrating, structures : String }
    -> List SourceFile
    -> Result (List String) (List SourceFile)
generateMigration options { plan, structures } files =
    withUncheckedModules
        (\_ -> Ok ())
        options
        Dict.empty
        files
        (\_ modules _ _ _ -> migrationOfModules plan structures modules)
        |> Tuple.second


migrationOfModules : Migrating -> String -> Dict String Module -> Result (List String) (List SourceFile)
migrationOfModules plan structures modules =
    let
        defs =
            allDefs modules

        used =
            usedParams defs

        ( reached, errors ) =
            reach defs used [ ( plan.from, keyName plan.from ), ( plan.to, keyName plan.to ) ] Set.empty []

        missing =
            List.filter (\key -> not (Dict.member key defs)) [ plan.from, plan.to ]
                |> List.map (\key -> "there is no type " ++ keyName key ++ " in the source files")

        formats : Dict Int Int
        formats =
            String.lines structures
                |> List.filterMap
                    (\line ->
                        case String.split " " line of
                            k :: structure ->
                                String.toInt k
                                    |> Maybe.map (\v -> ( v, formatHash (String.join " " structure) ))

                            [] ->
                                Nothing
                    )
                |> Dict.fromList

        unknown : List String
        unknown =
            Set.toList reached
                |> List.filterMap
                    (\( moduleName, _ ) ->
                        case String.split "." moduleName of
                            "Evergreen" :: v :: _ ->
                                String.toInt (String.dropLeft 1 v)

                            _ ->
                                Nothing
                    )
                |> Set.fromList
                |> Set.filter (\k -> not (Dict.member k formats))
                |> Set.toList
                |> List.map (\k -> "version-structures doesn't have version " ++ String.fromInt k)

        reachedDefs =
            Set.toList reached |> List.filterMap (\key -> Dict.get key defs)

        ctx : Ctx
        ctx =
            { defs = defs
            , used = used
            , graph =
                reachedDefs
                    |> List.map (\def -> ( ( def.moduleName, def.name ), userRefs defs (bodyTypes def.body) ))
                    |> Dict.fromList
            , lamdera = False
            , formats =
                { current = formatHash (rootStructure defs used plan.to)
                , local = formatHash (rootStructure defs used plan.from)
                , versions = formats
                }
            , loaders = Set.empty
            , pieces = piecesOf defs
            }

        byModule : Dict String (List ( Ctx, Def ))
        byModule =
            List.foldr
                (\def acc ->
                    Dict.update def.moduleName
                        (\before -> Just (( ctx, def ) :: Maybe.withDefault [] before))
                        acc
                )
                Dict.empty
                reachedDefs

        shapeOf key =
            rootStructure defs used key ++ "\n" ++ rootShape defs used unfreezeAny key
    in
    case ( missing ++ List.reverse errors, unknown ) of
        ( [], [] ) ->
            Ok
                ({ path = modulePath migrationProgram
                 , source = migrationProgramFile plan (shapeOf plan.from) (shapeOf plan.to)
                 }
                    :: List.map
                        (\m ->
                            { path = m.path
                            , source =
                                case Dict.get m.name byModule of
                                    Just found ->
                                        addToModule Set.empty m found

                                    Nothing ->
                                        m.source
                            }
                        )
                        (Dict.values modules)
                )

        ( problems, _ ) ->
            Err (problems ++ unknown)


migrationProgramFile : Migrating -> String -> String -> String
migrationProgramFile plan from to =
    String.join "\n"
        ([ "port module " ++ migrationProgram ++ " exposing (main)"
         , ""
         , "{-| Written by tools/wire: the program that turns a saved Model of the types"
         , keyName plan.from ++ " into one of " ++ keyName plan.to ++ "."
         , "-}"
         , ""
         ]
            ++ (Set.fromList
                    ([ "Bytes", "Platform", "Snapshot", "Wire", Tuple.first plan.from, Tuple.first plan.to ]
                        ++ plan.steps
                    )
                    |> Set.toList
                    |> List.map (\name -> "import " ++ name)
               )
            ++ [ ""
               , ""
               , "port fromHost : (Bytes.Bytes -> msg) -> Sub msg"
               , ""
               , ""
               , "port toHost : Bytes.Bytes -> Cmd msg"
               , ""
               , ""
               , "main : Program () () Bytes.Bytes"
               , "main ="
               , "    Platform.worker"
               , "        { init = \\_ -> ( (), Cmd.none )"
               , "        , update ="
               , "            \\data model ->"
               , "                ( model"
               , "                , toHost"
               , "                    (Snapshot.answer"
               , "                        (Snapshot.migrate"
               , "                            { from = " ++ stringLiteral from
               , "                            , to = " ++ stringLiteral to
               , "                            , version = " ++ String.fromInt plan.version
               , "                            , model = migrate"
               , "                            }"
               , "                            data"
               , "                        )"
               , "                    )"
               , "                )"
               , "        , subscriptions = \\_ -> fromHost identity"
               , "        }"
               , ""
               , ""
               , "migrate : Bytes.Bytes -> Maybe Bytes.Bytes"
               , "migrate bytes ="
               , "    Wire.fromBytes " ++ codecName "decode" plan.from ++ " bytes"
               ]
            ++ List.map (\step -> "        |> Maybe.map " ++ step ++ ".model") plan.steps
            ++ [ "        |> Maybe.map (\\new -> Wire.toBytes (" ++ codecName "encode" plan.to ++ " new))"
               , ""
               ]
        )


{-| A type's snapshot codec, as `addToModule` names it.
-}
codecName : String -> Key -> String
codecName which ( moduleName, name ) =
    moduleName ++ ".w3_" ++ which ++ "_" ++ name


migrationsModule : String
migrationsModule =
    "Migrations"


{-| Every frozen version's migration, for the tests (WireFuzzTest): the program has none
(`generateMigration`).
-}
migrationsFile : Key -> List ( Int, String ) -> String
migrationsFile modelKey shapes =
    let
        versions : List Int
        versions =
            List.map Tuple.first shapes

        later : List Int
        later =
            List.filter (\k -> Just k /= List.minimum versions) versions

        migrateCase : Int -> List String
        migrateCase k =
            [ "        " ++ String.fromInt (k - 1) ++ " ->"
            , "            Wire.fromBytes " ++ codecName "decode" (frozenKey (k - 1) modelKey) ++ " bytes"
            , "                |> Maybe.map (\\old -> Wire.toBytes ("
                ++ codecName "encode" (frozenKey k modelKey)
                ++ " ("
                ++ migrationModule k
                ++ ".model old)))"
            , ""
            ]

        shapeCase : ( Int, String ) -> List String
        shapeCase ( k, s ) =
            [ "        " ++ String.fromInt k ++ " ->"
            , "            Just " ++ stringLiteral s
            , ""
            ]
    in
    String.join "\n"
        ([ "module " ++ migrationsModule ++ " exposing (migrate, versionShape)"
         , ""
         , "{-| Written by tools/wire, for the tests: the migrations between the frozen versions"
         , "(elm/src/Evergreen). The program has none: the host compiles those it needs on their own."
         , "-}"
         , ""
         ]
            ++ ([ "Bytes", "Wire" ]
                    ++ List.map (\k -> Tuple.first (frozenKey k modelKey)) versions
                    ++ List.map migrationModule later
                    |> Set.fromList
                    |> Set.toList
                    |> List.map (\name -> "import " ++ name)
               )
            ++ [ ""
               , ""
               , "{-| The shape of the Model of each version."
               , "-}"
               , "versionShape : Int -> Maybe String"
               , "versionShape version ="
               , "    case version of"
               ]
            ++ List.concatMap shapeCase shapes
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
            ++ List.concatMap migrateCase later
            ++ [ "        _ ->"
               , "            Nothing"
               , ""
               ]
        )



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
            if
                (String.startsWith "V" v && String.toInt (String.dropLeft 1 v) /= Nothing)
                    || ((v == "Local" || v == "LocalNew") && rest /= [])
            then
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
versionCheck :
    Options
    -> Dict String Module
    -> Dict Key Def
    -> Dict Key (List Bool)
    -> Key
    -> List Int
    -> Result (List String) (List String)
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
                        [ "elm/src/Evergreen has versions "
                            ++ String.join ", " (List.map String.fromInt versions)
                            ++ ", but they must be "
                            ++ String.fromInt first
                            ++ " to "
                            ++ String.fromInt latest
                            ++ " with none missing."
                        ]

                missingMigrations =
                    List.range (first + 1) latest
                        |> List.filter (\k -> not (Dict.member (migrationModule k) modules))
                        |> List.map
                            (\k ->
                                "there's no migration to version "
                                    ++ String.fromInt k
                                    ++ ": "
                                    ++ migrationModule k
                                    ++ " (elm/src/Evergreen/Migrate/V"
                                    ++ String.fromInt k
                                    ++ ".elm) is missing."
                            )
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
can write it, unless that version doesn't exist or the migration already does. While the
migration has holes to fill in, the copy has the types' starting values too. The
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


freezeWith :
    Dict String Module
    -> Maybe Int
    -> Options
    -> Dict String Module
    -> Key
    -> Key
    -> Key
    -> Result (List String) (List SourceFile)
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
                |> List.concatMap
                    (\m ->
                        Dict.keys m.types
                            |> List.filterMap (unsavedValue m)
                            |> List.filter (not << startsUpper)
                            |> List.map (Tuple.pair m.name)
                    )

        writesMigration =
            List.member (version - 1) versions && not (Dict.member (migrationModule version) modules)

        frozen =
            Freeze.freeze version
                program
                earlier
                { modules = rootModules
                , names = modelKey :: unsavedRoots
                , always = [ Tuple.first modelKey ]
                , startingValues = writesMigration || List.any (.source >> isUnfinished defs modelKey) rootModules
                }

        migration =
            if writesMigration then
                [ migrationFile defs used modelKey (version - 1) frozen.homes (startsIn frozen.files) ]

            else
                []
    in
    if not (Dict.member modelKey defs) then
        Err [ "--model: there is no type " ++ keyName modelKey ++ " in the source files" ]

    else if not (List.isEmpty reachErrors) then
        Err (List.reverse reachErrors)

    else if version <= latest then
        Err
            [ "version "
                ++ String.fromInt version
                ++ " can't be frozen: elm/src/Evergreen already has version "
                ++ String.fromInt latest
                ++ "."
            ]

    else if latest > 0 && version == latest + 1 && List.isEmpty (changeErrors defs used modelKey latest) then
        Err
            [ "the Model's types are the same as version "
                ++ String.fromInt latest
                ++ "'s, so there's nothing to freeze."
            ]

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
                |> List.concatMap
                    (\m ->
                        Dict.keys m.types
                            |> List.filterMap (unsavedValue m)
                            |> List.filter (not << startsUpper)
                            |> List.map (Tuple.pair m.name)
                    )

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
            let
                newApps : Set String
                newApps =
                    Dict.diff programOriginal.modules runningOriginal.modules
                        |> Dict.values
                        |> List.filter startsAsInit
                        |> List.map .name
                        |> Set.fromList
            in
            -- The running build was made already, so what it uses is fine here.
            withUncheckedModules (\_ -> Ok ())
                options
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
                        Ok
                            (Freeze.freezeLocal
                                (programSources runningOriginal.modules)
                                { modules = []
                                , names = modelKey :: unsavedRootsOf runningOriginal.modules
                                , always = [ Tuple.first modelKey ]
                                , startingValues = False
                                }
                            )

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
                                    (\_ programModules modelKey _ _ ->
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
                                                { modules = rootModules
                                                , names = modelKey :: unsavedRootsOf programOriginal.modules
                                                , always = [ Tuple.first modelKey ]
                                                , startingValues =
                                                    List.isEmpty existingMigration
                                                        || List.any
                                                            (.source >> isUnfinished (allDefs programModules) modelKey)
                                                            rootModules
                                                }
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
                                                        Ok
                                                            (local.files
                                                                ++ new.files
                                                                ++ [ localMigrationFile
                                                                        defs
                                                                        (usedParams defs)
                                                                        modelKey
                                                                        new.homes
                                                                        newApps
                                                                        (startsIn new.files)
                                                                   ]
                                                            )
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
those frozen as Evergreen.LocalNew (where each module is: `newHomes`). `newApps` and `starts`
are `Mig`'s.
-}
localMigrationFile :
    Dict Key Def
    -> Dict Key (List Bool)
    -> Key
    -> Dict String String
    -> Set String
    -> Starts
    -> SourceFile
localMigrationFile defs used modelKey newHomes newApps starts =
    let
        renames =
            renamesOf
                defs
                used
                (typesOf defs used (localKey modelKey))
                (typesOf defs used modelKey)
                (localKey modelKey)
                modelKey

        mig =
            { defs = defs
            , used = used
            , old = 0
            , new = 0
            , newLabel = "the new build"
            , oldKey = \key -> Dict.get key renames |> Maybe.map .old |> Maybe.withDefault (localKey key)
            , guessedOld = guessedRenames renames
            , newHome = \m -> Dict.get m newHomes |> Maybe.withDefault ("Evergreen.LocalNew." ++ m)
            , newApps = newApps
            , starts = starts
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
            ([ "module "
                ++ localMigrationModule
                ++ " exposing ("
                ++ String.join ", " ("model" :: largeDataMigrations defs used modelKey body)
                ++ ")"
             , ""
             , "{-| How the running build's Model becomes this build's (" ++ changes ++ ")."
             , ""
             , "Made on this computer, for this build only, and never committed. Evergreen.Local is a copy"
             , "of the running build's types and code, and Evergreen.LocalNew of this build's (sharing the"
             , "modules that didn't change, whose types are passed on as they are). Where tools/wire couldn't"
             , "tell what to do, it wrote `Unimplemented`, which doesn't compile: replace each one. Where"
             , "there's a guess after it, check that, and delete the word and its comment. (A new"
             , "app's Model starts as its `init`.) It can"
             , "call either build's code, such as `Evergreen.LocalNew.Calculator.init`."
             , "-}"
             , ""
             ]
                ++ List.map (\i -> "import " ++ i)
                    (importsIn body
                        ((defs |> Dict.keys |> List.map Tuple.first |> List.filter isFrozen)
                            ++ Dict.values newHomes
                            ++ startModules starts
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

    -- Where each module's types are in the new version: its own copy (Evergreen.V<n>.Ui)
    -- or an earlier version's that it shares (see Freeze.elm).
    , newHome : String -> String

    -- The old version's type that each new one (by its current name) comes from: the one of
    -- the same name, unless it was renamed (`migrationOf`).
    , oldKey : Key -> Key

    -- The new types whose old one is a guess (`renamesOf`).
    , guessedOld : Set Key

    -- The modules that are new and whose `Model` starts as their `init`, as an app's
    -- does: a new field holding one gets that instead of a hole.
    , newApps : Set String

    -- The new version's starting values, for a new field to start as.
    , starts : Starts
    }


{-| Evergreen.Migrate.V<new>: a function from each type of version `old` to the type
of the same name in version `new`, as far as it can tell how. Where it can't (a new
record field, a variant that's gone, a type that changed into another one), it
writes `Unimplemented`, which doesn't compile until someone writes what goes there. With
a likely answer after it, if there is one (`guess`).
-}
migrationFile : Dict Key Def -> Dict Key (List Bool) -> Key -> Int -> Dict String String -> Starts -> SourceFile
migrationFile defs used modelKey old newHomes starts =
    let
        olds =
            typesOf defs used (frozenKey old modelKey)

        renames =
            renamesOf defs used olds (typesOf defs used modelKey) (frozenKey old modelKey) modelKey

        mig =
            { defs = defs
            , used = used
            , old = old
            , new = old + 1
            , newLabel = "version " ++ String.fromInt (old + 1)
            , oldKey =
                \key ->
                    case Dict.get key renames of
                        Just renamed ->
                            renamed.old

                        Nothing ->
                            homeKey (\m -> Dict.get m oldHomes |> Maybe.withDefault (frozenModuleName old m)) key
            , guessedOld = guessedRenames renames
            , newHome = \m -> Dict.get m newHomes |> Maybe.withDefault (frozenModuleName (old + 1) m)
            , newApps = Set.empty
            , starts = starts
            }

        -- Where the old version's types are: the modules its Model is made of.
        oldHomes =
            Dict.values olds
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
            ([ "module "
                ++ name
                ++ " exposing ("
                ++ String.join ", " ("model" :: largeDataMigrations defs used modelKey body)
                ++ ")"
             , ""
             , "{-| How a Model saved by version "
                ++ String.fromInt old
                ++ " becomes one of version "
                ++ String.fromInt mig.new
                ++ " ("
                ++ changes
                ++ ")."
             , ""
             , "tools/wire (`make migration`) wrote this. Where it couldn't tell what to do, it"
             , "wrote `Unimplemented`, which doesn't compile: replace each one. Where there's a guess"
             , "after it, check that, and delete the word and its comment. The rest is"
             , "yours to change too; it's only ever written once. Starting values of the types that"
             , "changed or are new, such as an app's `init : Model`, are there to use, as"
             , "`Evergreen.V"
                ++ String.fromInt mig.new
                ++ ".<Module>.init`; `make migration` drops the unused ones once this is filled in."
             ]
                ++ (if List.isEmpty shared then
                        []

                    else
                        [ ""
                        , "Version "
                            ++ String.fromInt mig.new
                            ++ " shares the modules that didn't change with earlier versions, so"
                        , "their types are the same types and are passed on as they are: "
                            ++ String.join ", " shared
                            ++ "."
                        , "A function of version "
                            ++ String.fromInt mig.new
                            ++ " can still be called as `Evergreen.V"
                            ++ String.fromInt mig.new
                            ++ ".<Module>.<name>`:"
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
                            ++ startModules starts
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


{-| Why `migrationOf` added nothing, and the types (old name, new name) to give it instead, if
one of those is what was meant: the ones with the same structure, or else of the same name.
-}
type alias MigrationProblem =
    { text : String, renames : List ( String, String ) }


{-| What a type was called in the old version, and whether that's a guess: the two aren't the same.
-}
type alias Moved =
    { old : String, new : String, guessed : Bool }


{-| `make migration <type>` and the Code app's "Write a migration function": a migration
being written (`migration`, Evergreen.Migrate.V<n> or Evergreen.Migrate.Local) with the
function for one of the Model's types added at its end, with those for the types in it that
the migration doesn't have yet and the imports they need, and the names of the functions
added. For a type that the migration as first written had no use for, as what holds it
changed into something else.

`types` is the type's name, as the program has it (`Ui.ElementState`, or only
`ElementState` where that says which), or its old name and its new one, for a type that was
renamed or moved. The other types of a module that was renamed are then found under their old
names too: History.Types.UiId becoming Git.Types.UiId says that Git.* was History.*. So is a
type in them that went to any other module, with its name and structure as they were. Given one
name that only one version has, the other version's type is the one in the same place in the
Model, or the only one of that name (`renamesOf`; `moved` then has the names,
and `Unimplemented` marks it if the types aren't the same); otherwise `MigrationProblem` has the
pairs that could have been meant.

The types are those the two frozen versions' Models are made of, so only their modules are
parsed.

-}
migrationOf :
    { migration : String, model : String, types : List String }
    -> List SourceFile
    -> Result MigrationProblem { path : String, source : String, added : List String, moved : Maybe Moved }
migrationOf { migration, model, types } files =
    let
        byPath =
            files |> List.map (\f -> ( f.path, f )) |> Dict.fromList

        path =
            modulePath migration
    in
    case ( Dict.get path byPath, frozenModels migration, splitName model ) of
        ( Nothing, _, _ ) ->
            Err { text = "there is no migration " ++ migration ++ " to add to.", renames = [] }

        ( _, Nothing, _ ) ->
            Err { text = migration ++ " isn't a migration.", renames = [] }

        ( _, _, Nothing ) ->
            Err { text = model ++ " isn't a type's name.", renames = [] }

        ( Just file, Just toFrozen, Just modelKey ) ->
            let
                oldModel =
                    Tuple.mapFirst toFrozen.old modelKey

                newModel =
                    Tuple.mapFirst toFrozen.new modelKey
            in
            parseImported byPath [ Tuple.first oldModel, Tuple.first newModel ] Dict.empty
                |> Result.andThen
                    (\parsed ->
                        parseModulesWith
                            parsed
                            ""
                            (List.map
                                (\( filePath, ( source, _ ) ) -> { path = filePath, source = source })
                                (Dict.toList parsed)
                            )
                            |> Result.mapError (String.join "\n")
                    )
                |> Result.mapError (\text -> { text = text, renames = [] })
                |> Result.andThen
                    (\{ modules } ->
                        let
                            frozen =
                                allDefs modules
                        in
                        if not (Dict.member oldModel frozen) then
                            Err { text = "there is no type " ++ keyName oldModel ++ ".", renames = [] }

                        else if not (Dict.member newModel frozen) then
                            Err { text = "there is no type " ++ keyName newModel ++ ".", renames = [] }

                        else
                            addMigrationFunctions
                                { oldModel = oldModel
                                , newModel = newModel
                                , newLabel = toFrozen.newLabel
                                , starts =
                                    startsIn
                                        (List.filter
                                            (\f ->
                                                String.startsWith
                                                    (String.dropRight
                                                        (String.length ".elm")
                                                        (modulePath (toFrozen.new ""))
                                                        ++ "/"
                                                    )
                                                    f.path
                                            )
                                            files
                                        )
                                }
                                frozen
                                types
                                file
                    )


addMigrationFunctions :
    { oldModel : Key, newModel : Key, newLabel : String, starts : Starts }
    -> Dict Key Def
    -> List String
    -> SourceFile
    -> Result MigrationProblem { path : String, source : String, added : List String, moved : Maybe Moved }
addMigrationFunctions { oldModel, newModel, newLabel, starts } frozen types file =
    let
        frozenUsed =
            usedParams frozen

        olds =
            typesOf frozen frozenUsed oldModel

        news =
            typesOf frozen frozenUsed newModel

        -- A version's types under the program's own names, as `Mig` has the new version's.
        unfrozen : Dict Key Key -> Dict Key Def
        unfrozen version =
            Dict.toList version
                |> List.filterMap
                    (\( ( moduleName, name ), key ) ->
                        Dict.get key frozen
                            |> Maybe.map
                                (\def ->
                                    ( ( moduleName, name )
                                    , { def | moduleName = moduleName, body = mapBody unfreezeTy def.body }
                                    )
                                )
                    )
                |> Dict.fromList

        current =
            unfrozen news

        defs =
            Dict.union current frozen

        newHomes =
            news |> Dict.toList |> List.map (\( ( m, _ ), ( home, _ ) ) -> ( m, home )) |> Dict.fromList

        used =
            Dict.union (Dict.map (\_ home -> Dict.get home frozenUsed |> Maybe.withDefault []) news) frozenUsed

        renames =
            renamesOf defs used olds news oldModel (Tuple.mapFirst unfreezeAny newModel)

        written =
            functionNames file.source

        write { oldRoot, newRoot, guessed } =
            let
                renamedModule =
                    moduleRename (Tuple.first oldRoot) (Tuple.first newRoot)

                oldKey key =
                    if key == newRoot then
                        Dict.get oldRoot olds |> Maybe.withDefault oldRoot

                    else
                        case Dict.get key olds of
                            Just old ->
                                old

                            Nothing ->
                                case Dict.get (Tuple.mapFirst renamedModule key) olds of
                                    Just old ->
                                        old

                                    Nothing ->
                                        Dict.get key renames |> Maybe.map .old |> Maybe.withDefault key

                mig =
                    { defs = defs
                    , used = used
                    , old = 0
                    , new = 0
                    , newLabel = newLabel
                    , newHome = \m -> Dict.get m newHomes |> Maybe.withDefault m
                    , oldKey = oldKey
                    , guessedOld =
                        guessedRenames renames
                            |> Set.filter (\key -> Just (oldKey key) == Maybe.map .old (Dict.get key renames))
                            |> (if guessed then
                                    Set.insert newRoot

                                else
                                    Set.remove newRoot
                               )
                    , newApps = Set.empty
                    , starts = starts
                    }

                done =
                    news |> Dict.keys |> List.filter (\key -> Set.member (migrateName key) written) |> Set.fromList
            in
            case ( Set.member newRoot done, bothVersions mig newRoot ) of
                ( True, _ ) ->
                    plain (migrateName newRoot ++ " is in the migration already.")

                ( False, Nothing ) ->
                    plain
                        (keyName oldRoot
                            ++ " and "
                            ++ keyName newRoot
                            ++ " don't have as many type variables, so there's no telling which is which: write "
                            ++ migrateName newRoot
                            ++ " by hand."
                        )

                ( False, Just ( _, newDef ) ) ->
                    if List.isEmpty newDef.generics && Just (oldKey newRoot) == Dict.get newRoot news then
                        plain
                            (keyName newRoot
                                ++ " didn't change: both versions have "
                                ++ keyName (oldKey newRoot)
                                ++ ", so pass it on as it is."
                            )

                    else
                        let
                            body =
                                String.join "\n\n\n" (migrationFunctions mig [ newRoot ] done [])
                        in
                        Ok
                            { path = file.path
                            , source =
                                addImports
                                    (importsIn
                                        body
                                        (List.map Tuple.first (Dict.keys frozen)
                                            ++ startModules starts
                                            ++ packageModules
                                        )
                                    )
                                    file.source
                                    |> String.trimRight
                                    |> (\source -> source ++ "\n\n\n" ++ body ++ "\n")
                            , added = functionNames body |> Set.toList
                            , moved =
                                if List.length types == 1 && oldRoot /= newRoot then
                                    Just { old = keyName oldRoot, new = keyName newRoot, guessed = guessed }

                                else
                                    Nothing
                            }

        structures : Dict Key Key -> Key -> String
        structures version =
            let
                versionDefs =
                    unfrozen version
            in
            rootStructure versionDefs (usedParams versionDefs)

        oldStructure =
            structures olds

        newStructure =
            structures news

        gone =
            Dict.diff olds news

        plain text =
            Err { text = text, renames = [] }

        -- The types of `candidates` that `key` may be another name of: those with the same
        -- structure, or else of the same name. `same` is the one with both, if there's only one,
        -- or else the only one of the same name (a guess).
        alike :
            Key
            -> String
            -> (Key -> String)
            -> List Key
            -> { how : String, found : List Key, same : Maybe { key : Key, guessed : Bool } }
        alike key wanted structureOf candidates =
            case List.filter (\other -> structureOf other == wanted) candidates of
                [] ->
                    case List.filter (\other -> Tuple.second other == Tuple.second key) candidates of
                        [] ->
                            { how = "", found = [], same = Nothing }

                        found ->
                            { how = " No type has the same structure, but some have the same name:"
                            , found = found
                            , same =
                                case found of
                                    [ only ] ->
                                        Just { key = only, guessed = True }

                                    _ ->
                                        Nothing
                            }

                found ->
                    { how = " With the same structure there:"
                    , found = found
                    , same =
                        case List.filter (\other -> Tuple.second other == Tuple.second key) found of
                            [ only ] ->
                                Just { key = only, guessed = False }

                            _ ->
                                Nothing
                    }

        -- The new type's old one, going by where each is in the Model (`renamesOf`).
        renamedTo : Key -> List { oldRoot : Key, newRoot : Key, guessed : Bool }
        renamedTo new =
            Dict.get new renames
                |> Maybe.map
                    (\renamed ->
                        [ { oldRoot = Tuple.mapFirst unfreezeAny renamed.old
                          , newRoot = new
                          , guessed = not renamed.sure
                          }
                        ]
                    )
                |> Maybe.withDefault []
    in
    (case types of
        [ name ] ->
            case ( findType name olds, findType name news ) of
                ( _, Several found ) ->
                    plain (severalTypes name found)

                ( _, One new ) ->
                    if Dict.member new olds then
                        Ok { oldRoot = new, newRoot = new, guessed = False }

                    else
                        let
                            { how, found, same } =
                                alike new (newStructure new) oldStructure (Dict.keys gone)
                        in
                        case ( same, renamedTo new ) of
                            ( _, [ renamed ] ) ->
                                Ok renamed

                            ( Just old, _ ) ->
                                Ok { oldRoot = old.key, newRoot = new, guessed = old.guessed }

                            ( Nothing, _ ) ->
                                Err
                                    { text =
                                        keyName new
                                            ++ " isn't in the old version. If it had another name there, give that first, then "
                                            ++ keyName new
                                            ++ "."
                                            ++ how
                                    , renames = List.map (\old -> ( keyName old, keyName new )) found
                                    }

                ( One old, None ) ->
                    let
                        { how, found, same } =
                            alike old (oldStructure old) newStructure (Dict.keys (Dict.diff news olds))
                    in
                    case
                        ( same
                        , Dict.keys renames
                            |> List.concatMap renamedTo
                            |> List.filter (\renamed -> renamed.oldRoot == old)
                        )
                    of
                        ( _, [ renamed ] ) ->
                            Ok renamed

                        ( Just new, _ ) ->
                            Ok { oldRoot = old, newRoot = new.key, guessed = new.guessed }

                        ( Nothing, _ ) ->
                            Err
                                { text =
                                    keyName old
                                        ++ " isn't in "
                                        ++ newLabel
                                        ++ ". If it has another name there, give that after it."
                                        ++ how
                                , renames = List.map (\new -> ( keyName old, keyName new )) found
                                }

                ( Several _, None ) ->
                    plain (name ++ " isn't in " ++ newLabel ++ ".")

                ( None, None ) ->
                    plain ("the Model has no type " ++ name ++ ", in the old version or the new one.")

        [ oldName, newName ] ->
            Result.map2 (\old new -> { oldRoot = old, newRoot = new, guessed = False })
                (oneType "the old version" oldName olds)
                (oneType newLabel newName news)
                |> Result.mapError (\text -> { text = text, renames = [] })

        _ ->
            plain "give one type's name, or a type's old name and its new one."
    )
        |> Result.andThen write


type Found
    = None
    | One Key
    | Several (List Key)


{-| The type `name` means: in full, the name of its migration function, or with only the end
or the start of its module's name, or none of it (`History.UiId` finds History.Types.UiId).
-}
findType : String -> Dict Key a -> Found
findType name types =
    let
        keys =
            Dict.keys types

        ( moduleName, typeName ) =
            splitName name |> Maybe.map (Tuple.mapFirst unfreezeAny) |> Maybe.withDefault ( "", name )

        near ( m, n ) =
            (n == typeName)
                && (moduleName
                        == ""
                        || String.startsWith (moduleName ++ ".") m
                        || String.endsWith ("." ++ moduleName) m
                   )
    in
    case List.filter (\key -> key == ( moduleName, typeName ) || migrateName key == name) keys of
        exact :: _ ->
            One exact

        [] ->
            case List.filter near keys of
                [] ->
                    None

                [ only ] ->
                    One only

                several ->
                    Several several


oneType : String -> String -> Dict Key a -> Result String Key
oneType version name types =
    case findType name types of
        One key ->
            Ok key

        None ->
            Err ("the Model of " ++ version ++ " has no type " ++ name ++ ".")

        Several found ->
            Err (severalTypes name found)


severalTypes : String -> List Key -> String
severalTypes name found =
    name ++ " could be any of " ++ String.join ", " (List.map keyName found) ++ "."


{-| Given a type's old module and its new one, what a new module was called before: for
History.Types and Git.Types, Git.Graph was History.Graph. Modules that aren't under the new
name keep theirs.
-}
moduleRename : String -> String -> String -> String
moduleRename old new =
    let
        strip o n =
            case ( o, n ) of
                ( lastO :: ((_ :: _) as restO), lastN :: ((_ :: _) as restN) ) ->
                    if lastO == lastN then
                        strip restO restN

                    else
                        ( o, n )

                _ ->
                    ( o, n )

        ( oldStart, newStart ) =
            strip (List.reverse (String.split "." old)) (List.reverse (String.split "." new))
                |> Tuple.mapBoth (List.reverse >> String.join ".") (List.reverse >> String.join ".")
    in
    \moduleName ->
        if moduleName == newStart || String.startsWith (newStart ++ ".") moduleName then
            oldStart ++ String.dropLeft (String.length newStart) moduleName

        else
            moduleName


{-| The names of the `migrate_` functions a migration has. Read from its lines, so it needn't
parse: it is being written.
-}
functionNames : String -> Set String
functionNames source =
    String.lines source
        |> List.filter (String.startsWith "migrate_")
        |> List.filterMap (String.words >> List.head)
        |> Set.fromList


{-| Adds the imports a module doesn't have yet, each before the first one that comes after
it by name.
-}
addImports : List String -> String -> String
addImports wanted source =
    let
        imported line =
            if String.startsWith "import " line then
                String.words line |> List.drop 1 |> List.head

            else
                Nothing

        lines =
            String.lines source

        have =
            lines |> List.filter (\line -> not (String.contains " as " line)) |> List.filterMap imported |> Set.fromList

        -- `left` are the imports still to add, in order.
        go left remaining out =
            case ( left, remaining ) of
                ( [], _ ) ->
                    List.reverse out ++ remaining

                ( _, [] ) ->
                    List.reverse out

                ( next :: others, line :: rest ) ->
                    case imported line of
                        Just name ->
                            if next < name then
                                go others remaining (("import " ++ next) :: out)

                            else
                                go left rest (line :: out)

                        Nothing ->
                            -- The first line after the imports that starts something else.
                            if
                                String.startsWith "import " (List.head out |> Maybe.withDefault "")
                                    && not (String.startsWith " " line)
                            then
                                if List.any (\later -> imported later /= Nothing) rest then
                                    go left rest (line :: out)

                                else
                                    List.reverse out ++ List.map (\m -> "import " ++ m) left ++ remaining

                            else
                                go left rest (line :: out)
    in
    String.join "\n" (go (List.filter (\m -> not (Set.member m have)) wanted) lines [])


{-| The two versions a migration is between: the names each has for a module of its own.
-}
frozenModels : String -> Maybe { old : String -> String, new : String -> String, newLabel : String }
frozenModels migration =
    if migration == localMigrationModule then
        Just { old = \m -> "Evergreen.Local." ++ m, new = \m -> "Evergreen.LocalNew." ++ m, newLabel = "the new build" }

    else if String.startsWith "Evergreen.Migrate.V" migration then
        String.toInt (String.dropLeft (String.length "Evergreen.Migrate.V") migration)
            |> Maybe.map
                (\version ->
                    { old = frozenModuleName (version - 1)
                    , new = frozenModuleName version
                    , newLabel = "version " ++ String.fromInt version
                    }
                )

    else
        Nothing


{-| Parses modules, and those they import, by path. Imports of packages are passed over.
-}
parseImported : Dict String SourceFile -> List String -> Parsed -> Result String Parsed
parseImported byPath queue parsed =
    case queue of
        [] ->
            Ok parsed

        moduleName :: rest ->
            case ( Dict.member (modulePath moduleName) parsed, Dict.get (modulePath moduleName) byPath ) of
                ( False, Just sourceFile ) ->
                    case parseFile sourceFile of
                        Err problem ->
                            Err problem

                        Ok ( _, file ) ->
                            parseImported byPath
                                (List.map (Syntax.value >> .moduleName >> Syntax.value >> String.join ".") file.imports
                                    ++ rest
                                )
                                (Dict.insert sourceFile.path ( sourceFile.source, file ) parsed)

                _ ->
                    parseImported byPath rest parsed


modulePath : String -> String
modulePath moduleName =
    String.replace "." "/" moduleName ++ ".elm"


mapBody : (Ty -> Ty) -> Body -> Body
mapBody f body =
    case body of
        Custom variants ->
            Custom (List.map (Tuple.mapSecond (List.map f)) variants)

        Alias ty ->
            Alias (f ty)


{-| A frozen version's type with the program's own names for the types in it.
-}
unfreezeTy : Ty -> Ty
unfreezeTy ty =
    case ty of
        TNamed key args ->
            TNamed (Tuple.mapFirst unfreezeAny key) (List.map unfreezeTy args)

        TTuple items ->
            TTuple (List.map unfreezeTy items)

        TRecord fields ->
            TRecord (List.map (Tuple.mapSecond unfreezeTy) fields)

        TVar _ ->
            ty

        TUnit ->
            ty

        TFunction ->
            ty

        TExtensibleRecord ->
            ty

        TUnknown _ ->
            ty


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
        (Dict.get (mig.oldKey key) mig.defs)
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
            -- A new type that values were put in (`wrappedBy`).
            case wrapperOf mig.defs (TNamed key []) of
                Just ( ctor, inside ) ->
                    ( String.join "\n"
                        [ migrateName key
                            ++ " : "
                            ++ guess (keyName key ++ " is new in " ++ mig.newLabel) (renderTy packageRef False inside)
                            ++ " -> "
                            ++ keyName (homeKey mig.newHome key)
                        , migrateName key ++ " old ="
                        , "    " ++ mig.newHome (Tuple.first key) ++ "." ++ ctor ++ " old"
                        ]
                    , Set.empty
                    )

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
                    { mig = mig, oldVars = oldVars, guessing = True }

                oldType =
                    String.join " " (keyName (mig.oldKey key) :: List.map (\g -> "old_" ++ g) newDef.generics)

                newType =
                    String.join " " (keyName (homeKey mig.newHome key) :: List.map (\g -> "new_" ++ g) newDef.generics)

                signature =
                    migrateName key
                        ++ " : "
                        ++ String.concat (List.map (\g -> "(old_" ++ g ++ " -> new_" ++ g ++ ") -> ") mappedVars)
                        ++ (if Set.member key mig.guessedOld then
                                guess
                                    (keyName key ++ " is new in " ++ mig.newLabel)
                                    (wrapIf (not (List.isEmpty newDef.generics)) oldType)

                            else
                                wrapIf (not (List.isEmpty newDef.generics)) oldType
                           )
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
                                    convRecordFields env (Just key) 1 oldFields newFields "old"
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
                                                    String.join
                                                        " "
                                                        ((Tuple.first (mig.oldKey key) ++ "." ++ ctor) :: vars)
                                            in
                                            case List.filter (\( c, _ ) -> c == ctor) newVariants of
                                                [ ( _, newArgs ) ] ->
                                                    if List.length newArgs == List.length oldArgs then
                                                        let
                                                            converted =
                                                                List.map3
                                                                    (\o n v -> conv env 1 o n v)
                                                                    oldArgs
                                                                    newArgs
                                                                    vars
                                                        in
                                                        ( "        "
                                                            ++ pattern
                                                            ++ " ->\n            "
                                                            ++ String.join
                                                                " "
                                                                ((mig.newHome (Tuple.first key) ++ "." ++ ctor)
                                                                    :: List.map
                                                                        (Tuple.first >> .expr >> wrapArg)
                                                                        converted
                                                                )
                                                        , List.foldl
                                                            (\( _, n ) acc -> Set.union n acc)
                                                            Set.empty
                                                            converted
                                                        )

                                                    else
                                                        changedArguments
                                                            env
                                                            key
                                                            newVariants
                                                            ctor
                                                            (List.map2 Tuple.pair vars oldArgs)
                                                            newArgs
                                                            |> Tuple.mapFirst
                                                                (\code ->
                                                                    "        " ++ pattern ++ " ->\n            " ++ code
                                                                )

                                                _ ->
                                                    goneVariant
                                                        env
                                                        key
                                                        oldVariants
                                                        newVariants
                                                        ctor
                                                        (List.map2 Tuple.pair vars oldArgs)
                                                        |> Tuple.mapFirst
                                                            (\code ->
                                                                "        " ++ pattern ++ " ->\n            " ++ code
                                                            )
                                        )
                                        oldVariants
                            in
                            ( "    case old of\n" ++ String.join "\n\n" (List.map Tuple.first branches)
                            , List.foldl (\( _, n ) acc -> Set.union n acc) Set.empty branches
                            )

                        _ ->
                            let
                                why =
                                    keyName key ++ " became a different kind of type in " ++ mig.newLabel
                            in
                            case guessConv env 1 (bodyOrName (mig.oldKey key) oldDef) (bodyOrName key newDef) "old" of
                                Just ( expr, wrapNeeds ) ->
                                    ( "    " ++ guess why expr, wrapNeeds )

                                Nothing ->
                                    ( "    " ++ hole why, Set.empty )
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
    if
        String.contains " " expr
            && not (String.startsWith "(" expr && String.endsWith ")" expr && balanced (String.slice 1 -1 expr))
    then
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


{-| Whether a migration's text still has a `hole` to fill in. (Its comments name the
word too, so the word alone isn't one.) The formatter puts the comment on a line of its own.
-}
hasHoles : String -> Bool
hasHoles migration =
    String.split "Unimplemented" migration
        |> List.drop 1
        |> List.any (\after -> String.startsWith "{-" (String.trimLeft after))


{-| Whether a migration is still being written: it has holes, or it gives no value to a field
the Model has (one added since the migration was first written, for a new app, say).
-}
isUnfinished : Dict Key Def -> Key -> String -> Bool
isUnfinished defs modelKey migration =
    hasHoles migration
        || (case Dict.get modelKey defs |> Maybe.map .body of
                Just (Alias (TRecord fields)) ->
                    List.any (\( field, _ ) -> not (String.contains (" " ++ field ++ " =") migration)) fields

                _ ->
                    False
           )


hole : String -> String
hole why =
    "Unimplemented {- " ++ why ++ " -}"


{-| A `hole` with the likely answer after it: it doesn't compile until someone has looked at
the answer and deleted what's before it. For a type too, in a function's signature.
-}
guess : String -> String -> String
guess why answer =
    hole (why ++ ", so this is a guess:") ++ " " ++ wrapArg answer


isGuessOrHole : String -> Bool
isGuessOrHole expr =
    String.contains "Unimplemented {-" expr


{-| A type as what it stands for if it's an alias, or else as its name.
-}
bodyOrName : Key -> Def -> Ty
bodyOrName key def =
    case def.body of
        Alias ty ->
            ty

        Custom _ ->
            TNamed key (List.map TVar def.generics)


{-| What a variant becomes that the new type has with other arguments (`newArgs`): the same
ones, without those that went or with starting values for those that came, if there's only one
way to.
-}
changedArguments :
    Env
    -> Key
    -> List ( String, List Ty )
    -> String
    -> List ( String, Ty )
    -> List Ty
    -> ( String, Set Key )
changedArguments env key newVariants ctor oldArgs newArgs =
    let
        why =
            ctor ++ "'s arguments changed in " ++ env.mig.newLabel

        matches : List ( String, Ty ) -> List Ty -> List (List ( String, Set Key ))
        matches olds news =
            case ( olds, news ) of
                ( _, [] ) ->
                    if List.isEmpty olds || List.length oldArgs > List.length newArgs then
                        [ [] ]

                    else
                        []

                ( [], new :: restNew ) ->
                    starting new (matches [] restNew)

                ( ( v, old ) :: restOld, new :: restNew ) ->
                    (case sureConv env 1 old new v of
                        Just converted ->
                            List.map ((::) converted) (matches restOld restNew)

                        Nothing ->
                            []
                    )
                        ++ (if List.length oldArgs > List.length newArgs then
                                matches restOld news

                            else
                                starting new (matches olds restNew)
                           )

        starting new rest =
            case ( rest, startOf env.mig 3 new ) of
                ( _ :: _, Just value ) ->
                    List.map ((::) ( value, Set.empty )) rest

                _ ->
                    []
    in
    case matches oldArgs newArgs of
        [ only ] ->
            guessVariant env key why ctor only

        _ ->
            anyId env key newVariants why


{-| What a variant that's gone becomes: the new one that can hold the same and has a similar
name, or a type of the program's in it, or is the only one that came as this is the only one
that went.
-}
goneVariant :
    Env
    -> Key
    -> List ( String, List Ty )
    -> List ( String, List Ty )
    -> String
    -> List ( String, Ty )
    -> ( String, Set Key )
goneVariant env key oldVariants newVariants ctor args =
    let
        why =
            ctor ++ " is gone in " ++ env.mig.newLabel

        without others =
            List.filter (\( c, _ ) -> not (List.member c (List.map Tuple.first others)))

        fresh =
            without oldVariants newVariants

        fits =
            fresh
                |> List.filterMap
                    (\( c, newArgs ) ->
                        if List.length newArgs == List.length args then
                            List.map2 (\( v, old ) new -> sureConv env 1 old new v) args newArgs
                                |> allJust
                                |> Maybe.map (Tuple.pair c)

                        else
                            Nothing
                    )

        likely =
            [ List.filter (\( c, _ ) -> similarNames c ctor) fits
            , if List.any (Tuple.second >> hasOwnType) args then
                fits

              else
                []
            , if List.length fresh == 1 && List.length (without newVariants oldVariants) == 1 then
                fits

              else
                []
            ]
    in
    case List.filter (\found -> List.length found == 1) likely |> List.concat of
        ( c, converted ) :: _ ->
            guessVariant env key why c converted

        [] ->
            anyId env key newVariants why


guessVariant : Env -> Key -> String -> String -> List ( String, Set Key ) -> ( String, Set Key )
guessVariant env key why ctor args =
    ( guess
        why
        (String.join " " ((env.mig.newHome (Tuple.first key) ++ "." ++ ctor) :: List.map (Tuple.first >> wrapArg) args))
    , List.foldl (Tuple.second >> Set.union) Set.empty args
    )


{-| For an element that's gone, any other's id will do: what's kept by it is only things like
which one has the focus.
-}
anyId : Env -> Key -> List ( String, List Ty ) -> String -> ( String, Set Key )
anyId env key newVariants why =
    case ( Tuple.second key, List.filter (Tuple.second >> List.isEmpty) newVariants ) of
        ( "UiId", ( c, _ ) :: _ ) ->
            ( hole (why ++ ". Any id will do, such as:") ++ " " ++ env.mig.newHome (Tuple.first key) ++ "." ++ c
            , Set.empty
            )

        _ ->
            ( hole why, Set.empty )


{-| Whether one name is the other with something added, like MapApp and WorldMapApp.
-}
similarNames : String -> String -> Bool
similarNames a b =
    let
        ( lowerA, lowerB ) =
            ( String.toLower a, String.toLower b )
    in
    (min (String.length a) (String.length b) >= 3)
        && (String.contains lowerA lowerB || String.contains lowerB lowerA)


{-| Whether a type has one of the program's own in it, which says more of what it's for than
an Int does.
-}
hasOwnType : Ty -> Bool
hasOwnType ty =
    case ty of
        TNamed key args ->
            not (Dict.member (normalise key) builtins) || List.any hasOwnType args

        TTuple items ->
            List.any hasOwnType items

        TRecord fields ->
            List.any (Tuple.second >> hasOwnType) fields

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


allJust : List (Maybe a) -> Maybe (List a)
allJust =
    List.foldr (Maybe.map2 (::)) (Just [])


layoutRecord : Int -> List String -> String
layoutRecord indent fields =
    if List.isEmpty fields then
        "{}"

    else
        "{ " ++ String.join ("\n" ++ String.repeat indent " " ++ ", ") fields ++ "\n" ++ String.repeat indent " " ++ "}"


type alias Env =
    { mig : Mig
    , oldVars : Dict String String

    -- Whether to look for a likely answer where the types don't match (`guessConv`).
    , guessing : Bool
    }


{-| An expression that turns `value`, of the old type, into the new type, whether it
is just `value` (the types are the same), and the user's types it needs functions for.
-}
type alias Conv =
    { expr : String, same : Bool }


{-| `recordKey` is the type the record is, if it has a name.
-}
convRecordFields :
    Env
    -> Maybe Key
    -> Int
    -> List ( String, Ty )
    -> List ( String, Ty )
    -> String
    -> { fields : List String, needs : Set Key, same : Bool }
convRecordFields env recordKey depth oldFields newFields value =
    let
        olds =
            Dict.fromList oldFields

        news =
            Dict.fromList newFields

        -- The gone fields that a new one may be another name of, converted: they hold a type of
        -- the program's own, or have a similar name.
        goneFieldsFor ( f, newTy ) =
            oldFields
                |> List.filter
                    (\( gone, oldTy ) -> not (Dict.member gone news) && (hasOwnType oldTy || similarNames gone f))
                |> List.filterMap
                    (\( gone, oldTy ) ->
                        sureConv env depth oldTy newTy (value ++ "." ++ gone) |> Maybe.map (Tuple.pair gone)
                    )

        renamedFrom =
            newFields
                |> List.filter (\( f, _ ) -> env.guessing && not (Dict.member f olds))
                |> List.filterMap
                    (\field ->
                        case goneFieldsFor field of
                            [ ( gone, converted ) ] ->
                                Just ( Tuple.first field, ( gone, converted ) )

                            _ ->
                                Nothing
                    )

        renamedField f =
            case List.filter (\( new, _ ) -> new == f) renamedFrom of
                ( _, ( gone, converted ) ) :: _ ->
                    if List.length (List.filter (\( _, ( other, _ ) ) -> other == gone) renamedFrom) == 1 then
                        Just ( gone, converted )

                    else
                        Nothing

                [] ->
                    Nothing

        fieldConversions =
            List.map
                (\( f, newTy ) ->
                    case ( Dict.get f olds, renamedField f ) of
                        ( Just oldTy, _ ) ->
                            conv env depth oldTy newTy (value ++ "." ++ f)
                                |> Tuple.mapFirst (\c -> ( f ++ " = " ++ c.expr, c.same ))

                        ( Nothing, Just ( gone, ( expr, needs ) ) ) ->
                            ( ( f
                                    ++ " = "
                                    ++ guess
                                        (f ++ " is new in " ++ env.mig.newLabel ++ " and " ++ gone ++ " is gone")
                                        expr
                              , False
                              )
                            , needs
                            )

                        ( Nothing, Nothing ) ->
                            ( ( f ++ " = " ++ newField env recordKey f newTy, False ), Set.empty )
                )
                newFields
    in
    { fields = List.map (Tuple.first >> Tuple.first) fieldConversions
    , needs = List.foldl (\( _, n ) acc -> Set.union n acc) Set.empty fieldConversions
    , same = List.length oldFields == List.length newFields && List.all (Tuple.first >> Tuple.second) fieldConversions
    }


{-| What a field that the old type doesn't have starts as: what the program gives it in the
record's own starting value (`init : Model`), or else the starting value of its type.
-}
newField : Env -> Maybe Key -> String -> Ty -> String
newField env recordKey field ty =
    let
        mig =
            env.mig

        why =
            field ++ " is new in " ++ mig.newLabel

        guessed =
            case recordKey |> Maybe.andThen (startFor mig) of
                Just start ->
                    case Dict.get field start.fields of
                        Just (Just text) ->
                            Just text

                        _ ->
                            Just (start.name ++ "." ++ field)

                Nothing ->
                    startOf mig 3 ty

        orHole =
            case ( env.guessing, guessed ) of
                ( True, Just text ) ->
                    guess why text

                _ ->
                    hole why
    in
    case ty of
        TNamed ( moduleName, "Model" ) [] ->
            if Set.member moduleName mig.newApps then
                mig.newHome moduleName ++ ".init"

            else
                orHole

        _ ->
            orHole



-- STARTING VALUES


{-| A value of the new version that a migration may start something as: its name, and if it's
written as a record, what each field is, as text that means the same elsewhere (or Nothing).
-}
type alias Start =
    { name : String, fields : Dict String (Maybe String) }


{-| The starting values of each type (by its name in the program), and the modules they and
their fields' values are in.
-}
type alias Starts =
    { values : Dict Key (List Start), modules : Set String }


startModules : Starts -> List String
startModules starts =
    Set.toList starts.modules


{-| The values that have only a type as their signature (`init : Model`), in the type's module
or the one that's a part of, which is what Freeze.elm's `startingValues` keeps. Read from the
frozen modules' lines, which are laid out as the formatter does.
-}
startsIn : List { path : String, source : String } -> Starts
startsIn files =
    let
        modules =
            List.map
                (\file -> ( String.replace "/" "." (String.dropRight (String.length ".elm") file.path), file.source ))
                files

        names =
            List.map Tuple.first modules |> Set.fromList

        ofModule ( moduleName, source ) =
            values moduleName (topLevelNames source) (String.lines source) []

        values moduleName declared lines out =
            case lines of
                signature :: ((definition :: rest) as others) ->
                    case String.words signature of
                        [ name, ":", tipe ] ->
                            if
                                definition
                                    == name
                                    ++ " ="
                                    && not (String.startsWith " " signature)
                                    && startsUpper tipe
                            then
                                let
                                    ( typeModule, typeName ) =
                                        splitName tipe
                                            |> Maybe.withDefault ( moduleName, tipe )
                                            |> Tuple.mapFirst unfreezeAny
                                in
                                values moduleName
                                    declared
                                    rest
                                    (if String.startsWith (unfreezeAny moduleName ++ ".") (typeModule ++ ".") then
                                        ( ( typeModule, typeName )
                                        , { name = moduleName ++ "." ++ name
                                          , fields = recordFields moduleName declared rest
                                          }
                                        )
                                            :: out

                                     else
                                        out
                                    )

                            else
                                values moduleName declared others out

                        _ ->
                            values moduleName declared others out

                _ ->
                    out

        recordFields moduleName declared lines =
            case lines of
                first :: _ ->
                    if String.startsWith "    { " first then
                        fieldsFrom moduleName declared lines Dict.empty

                    else
                        Dict.empty

                [] ->
                    Dict.empty

        fieldsFrom moduleName declared lines out =
            case lines of
                line :: rest ->
                    if String.startsWith "    { " line || String.startsWith "    , " line then
                        case String.indexes " =" line of
                            at :: _ ->
                                fieldsFrom moduleName
                                    declared
                                    rest
                                    (Dict.insert (String.slice 6 at line)
                                        (if
                                            List.head rest
                                                |> Maybe.map (String.startsWith "     ")
                                                |> Maybe.withDefault False
                                         then
                                            Nothing

                                         else
                                            elsewhere
                                                names
                                                moduleName
                                                declared
                                                (String.trim (String.dropLeft (at + 2) line))
                                        )
                                        out
                                    )

                            [] ->
                                fieldsFrom moduleName declared rest out

                    else if String.startsWith "     " line then
                        fieldsFrom moduleName declared rest out

                    else
                        out

                [] ->
                    out
    in
    { values =
        List.concatMap ofModule modules
            |> List.foldl
                (\( key, start ) -> Dict.update key (\others -> Just (start :: Maybe.withDefault [] others)))
                Dict.empty
    , modules = names
    }


{-| The names a module declares at its top level: values, and types' variants.
-}
topLevelNames : String -> Set String
topLevelNames source =
    String.lines source
        |> List.filterMap
            (\line ->
                case String.words line of
                    "=" :: variant :: _ ->
                        if String.startsWith "    = " line then
                            Just variant

                        else
                            Nothing

                    "|" :: variant :: _ ->
                        if String.startsWith "    | " line then
                            Just variant

                        else
                            Nothing

                    name :: ":" :: _ ->
                        if String.startsWith " " line then
                            Nothing

                        else
                            Just name

                    _ ->
                        Nothing
            )
        |> Set.fromList


{-| A value's text from the module `moduleName` as it is written in a module that imports that
one, if it's simple enough to tell: made of numbers, names, brackets and commas, or a string.
-}
elsewhere : Set String -> String -> Set String -> String -> Maybe String
elsewhere frozenModules moduleName declared text =
    let
        importable name =
            case splitName name of
                Just ( m, _ ) ->
                    Set.member m frozenModules || List.member m packageModules || List.member m bareModules

                Nothing ->
                    False

        word w =
            let
                inside =
                    String.filter (\c -> not (String.contains (String.fromChar c) "()[],")) w
            in
            if
                inside
                    == ""
                    || String.toFloat inside
                    /= Nothing
                    || List.member inside [ "True", "False", "Nothing", "Just" ]
            then
                Just w

            else if Set.member inside declared then
                Just (String.replace inside (moduleName ++ "." ++ inside) w)

            else if String.all (\c -> Char.isAlphaNum c || c == '_' || c == '.') inside && importable inside then
                Just w

            else
                Nothing
    in
    if String.startsWith "\"" text && String.endsWith "\"" text && List.length (String.indexes "\"" text) == 2 then
        Just text

    else
        String.words text |> List.map word |> allJust |> Maybe.map (String.join " ")


{-| The value one of the program's types starts as: its `init`, or the only one whose name says
it's one to start with (`noSearch`, `emptyCache`).
-}
startFor : Mig -> Key -> Maybe Start
startFor mig key =
    let
        shortName start =
            splitName start.name |> Maybe.map Tuple.second |> Maybe.withDefault start.name

        toStartWith name =
            List.any (\word -> String.contains word (String.toLower name)) [ "init", "empty", "default", "start" ]
                || (String.startsWith "no" name && startsUpper (String.dropLeft 2 name))

        found =
            Dict.get key mig.starts.values |> Maybe.withDefault []
    in
    case List.filter (\start -> shortName start == "init") found of
        start :: _ ->
            Just start

        [] ->
            case List.filter (shortName >> toStartWith) found of
                [ only ] ->
                    Just only

                _ ->
                    Nothing


{-| What something of a type most likely starts as: the starting value the program has for it, or
else nothing at all (0, "", an empty List). `depth` is how many types inside each other to look
through.
-}
startOf : Mig -> Int -> Ty -> Maybe String
startOf mig depth ty =
    let
        all =
            List.map (startOf mig (depth - 1)) >> allJust
    in
    if depth < 0 then
        Nothing

    else
        case ty of
            TUnit ->
                Just "()"

            TTuple items ->
                all items |> Maybe.map (\starts -> "( " ++ String.join ", " starts ++ " )")

            TRecord fields ->
                all (List.map Tuple.second fields)
                    |> Maybe.map
                        (\starts ->
                            "{ "
                                ++ String.join ", " (List.map2 (\( f, _ ) start -> f ++ " = " ++ start) fields starts)
                                ++ " }"
                        )

            TNamed key _ ->
                case ( normalise key, Dict.get key mig.defs ) of
                    ( ( "Basics", "Bool" ), _ ) ->
                        Just "False"

                    ( ( "Basics", "Int" ), _ ) ->
                        Just "0"

                    ( ( "Basics", "Float" ), _ ) ->
                        Just "0"

                    ( ( "String", "String" ), _ ) ->
                        Just "\"\""

                    ( ( "Maybe", "Maybe" ), _ ) ->
                        Just "Nothing"

                    ( ( "List", "List" ), _ ) ->
                        Just "[]"

                    ( ( "Quantity", "Quantity" ), _ ) ->
                        Just "Quantity.unsafe 0"

                    ( ( container, _ ), Nothing ) ->
                        if List.member container [ "Array", "Set", "Dict", "SeqSet", "SeqDict", "Kv", "Interned" ] then
                            Just (container ++ ".empty")

                        else
                            Nothing

                    ( _, Just def ) ->
                        case ( startFor mig key, expandAlias mig.defs ty, def.body ) of
                            ( Just start, _, _ ) ->
                                Just start.name

                            ( Nothing, Just body, _ ) ->
                                startOf mig (depth - 1) body

                            ( Nothing, Nothing, Custom variants ) ->
                                case List.filter saysNothing variants of
                                    [ ( ctor, _ ) ] ->
                                        Just (mig.newHome (Tuple.first key) ++ "." ++ ctor)

                                    _ ->
                                        Nothing

                            ( Nothing, Nothing, Alias _ ) ->
                                Nothing

            TVar _ ->
                Nothing

            TFunction ->
                Nothing

            TExtensibleRecord ->
                Nothing

            TUnknown _ ->
                Nothing


{-| Whether a variant is the one for having nothing yet: `NoNotice`, `NotAsked`, `AskedNothing`.
-}
saysNothing : ( String, List Ty ) -> Bool
saysNothing ( ctor, args ) =
    let
        after prefix =
            String.startsWith prefix ctor && startsUpper (String.dropLeft (String.length prefix) ctor)
    in
    List.isEmpty args && (after "No" || after "Not" || ctor == "None" || String.endsWith "Nothing" ctor)



-- TYPES THAT WERE RENAMED OR MOVED


{-| The old version's type that each new one comes from that only the new version has, by the
new one's name in the program. `sure` is whether they are the same but for the name.
-}
type alias Renames =
    Dict Key { old : Key, sure : Bool }


guessedRenames : Renames -> Set Key
guessedRenames renames =
    Dict.filter (\_ renamed -> not renamed.sure) renames |> Dict.keys |> Set.fromList


{-| Each type `root` is made of, by its name in the program.
-}
typesOf : Dict Key Def -> Dict Key (List Bool) -> Key -> Dict Key Key
typesOf defs used root =
    reach defs used [ ( root, keyName root ) ] Set.empty []
        |> Tuple.first
        |> Set.toList
        |> List.map (\key -> ( Tuple.mapFirst unfreezeAny key, key ))
        |> Dict.fromList


{-| `olds` and `news` are the types (`typesOf`) of the two versions' Models, `oldRoot` and
`newRoot`. A type comes from the only one that's gone of the same name and structure, or else
from the one that's gone from where it is now, if they have much in common.
-}
renamesOf : Dict Key Def -> Dict Key (List Bool) -> Dict Key Key -> Dict Key Key -> Key -> Key -> Renames
renamesOf defs used olds news oldRoot newRoot =
    let
        gone =
            Dict.diff olds news

        structure =
            rootStructure defs used

        moved =
            Dict.diff news olds
                |> Dict.keys
                |> List.filterMap
                    (\new ->
                        case
                            Dict.toList gone
                                |> List.filter
                                    (\( old, home ) ->
                                        Tuple.second old == Tuple.second new && structure home == structure new
                                    )
                        of
                            [ ( _, home ) ] ->
                                Just ( new, home )

                            _ ->
                                Nothing
                    )
                |> Dict.fromList
    in
    renamesFrom { defs = defs, olds = olds, news = news } [ ( TNamed oldRoot [], TNamed newRoot [] ) ] Set.empty moved
        |> Dict.map (\new old -> { old = old, sure = Dict.member new moved || structure old == structure new })


renamesFrom :
    { defs : Dict Key Def, olds : Dict Key Key, news : Dict Key Key }
    -> List ( Ty, Ty )
    -> Set Key
    -> Dict Key Key
    -> Dict Key Key
renamesFrom versions queue seen found =
    case queue of
        [] ->
            found

        pair :: rest ->
            -- The recursion is out here, as a tail call: there are thousands of pairs.
            let
                { more, same } =
                    comparePair versions seen found pair
            in
            renamesFrom versions
                (more ++ rest)
                (same |> Maybe.map (\( _, new ) -> Set.insert new seen) |> Maybe.withDefault seen)
                (case same of
                    Just ( old, new ) ->
                        if Dict.member new versions.olds then
                            found

                        else
                            Dict.insert new old found

                    Nothing ->
                        found
                )


{-| The pairs of types in a pair of types that are in the same place in the two versions, and
their names (old, new) if they're the same type.
-}
comparePair :
    { defs : Dict Key Def, olds : Dict Key Key, news : Dict Key Key }
    -> Set Key
    -> Dict Key Key
    -> ( Ty, Ty )
    -> { more : List ( Ty, Ty ), same : Maybe ( Key, Key ) }
comparePair versions seen found ( oldTy, newTy ) =
    let
        only more =
            { more = more, same = Nothing }

        expanded () =
            case ( expandAlias versions.defs oldTy, expandAlias versions.defs newTy ) of
                ( Nothing, Nothing ) ->
                    only []

                ( o, n ) ->
                    only [ ( Maybe.withDefault oldTy o, Maybe.withDefault newTy n ) ]
    in
    case ( oldTy, newTy ) of
        ( TNamed oldKey oldArgs, TNamed newKey newArgs ) ->
            let
                args =
                    List.map2 Tuple.pair oldArgs newArgs

                isGone =
                    not (Dict.member newKey versions.olds)
                        && not (Dict.member newKey found)
                        && not (Dict.member (Tuple.mapFirst unfreezeAny oldKey) versions.news)
            in
            case Maybe.map2 Tuple.pair (Dict.get oldKey versions.defs) (Dict.get newKey versions.defs) of
                Nothing ->
                    if normalise oldKey == normalise newKey then
                        only args

                    else
                        expanded ()

                Just ( oldDef, newDef ) ->
                    if
                        Dict.get newKey versions.olds
                            == Just oldKey
                            || Dict.get newKey found
                            == Just oldKey
                            || (isGone && inCommon oldKey oldDef newKey newDef)
                    then
                        if Set.member newKey seen then
                            only args

                        else
                            { more = args ++ insidePairs oldDef.body newDef.body, same = Just ( oldKey, newKey ) }

                    else
                        expanded ()

        ( TRecord olds, TRecord news ) ->
            only (matching olds news)

        ( TTuple olds, TTuple news ) ->
            only (List.map2 Tuple.pair olds news)

        _ ->
            expanded ()


insidePairs : Body -> Body -> List ( Ty, Ty )
insidePairs oldBody newBody =
    case ( oldBody, newBody ) of
        ( Alias old, Alias new ) ->
            [ ( old, new ) ]

        ( Custom olds, Custom news ) ->
            matching olds news
                |> List.concatMap
                    (\( old, new ) ->
                        if List.length old == List.length new then
                            List.map2 Tuple.pair old new

                        else
                            []
                    )

        ( Alias _, Custom _ ) ->
            []

        ( Custom _, Alias _ ) ->
            []


{-| The values of the same name in both.
-}
matching : List ( String, a ) -> List ( String, a ) -> List ( a, a )
matching olds news =
    let
        byOldName =
            Dict.fromList olds
    in
    List.filterMap (\( name, new ) -> Dict.get name byOldName |> Maybe.map (\old -> ( old, new ))) news


{-| Whether two types are likely one that was renamed: they have the same name, or at least half
of the names in the smaller one (fields or variants), or are both a wrapper around something.
-}
inCommon : Key -> Def -> Key -> Def -> Bool
inCommon oldKey old newKey new =
    let
        share olds news =
            2 * List.length (matching olds news) >= max 1 (min (List.length olds) (List.length news))
    in
    (List.length old.generics == List.length new.generics)
        && (case ( old.body, new.body ) of
                ( Custom olds, Custom news ) ->
                    Tuple.second oldKey
                        == Tuple.second newKey
                        || share olds news
                        || (List.length olds == 1 && List.length news == 1)

                ( Alias (TRecord olds), Alias (TRecord news) ) ->
                    Tuple.second oldKey == Tuple.second newKey || share olds news

                ( Alias _, Alias _ ) ->
                    Tuple.second oldKey == Tuple.second newKey

                ( Alias _, Custom _ ) ->
                    False

                ( Custom _, Alias _ ) ->
                    False
           )



-- CONVERSIONS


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

    else if
        String.endsWith (" " ++ v) c.expr
            && not (String.contains v (String.dropRight (String.length v) c.expr))
    then
        -- `\\x -> f x` is `f`.
        ( wrapArg (String.dropRight (String.length v + 1) c.expr), False, needs )

    else
        ( "(\\" ++ v ++ " -> " ++ c.expr ++ ")", False, needs )


conv : Env -> Int -> Ty -> Ty -> String -> ( Conv, Set Key )
conv env depth oldTy newTy value =
    let
        -- Functions, as working one out for every type would take minutes.
        hint () =
            let
                why =
                    "was " ++ describeTy env.mig.old oldTy ++ ", is " ++ describeTy env.mig.new newTy
            in
            case ( wrappedBy env oldTy newTy, guessConv env depth oldTy newTy value ) of
                ( Just key, _ ) ->
                    -- Its function is marked, so that it's looked at once and not at every use.
                    changedConv (migrateName key ++ " " ++ wrapArg value) (Set.singleton key)

                ( Nothing, Just ( expr, needs ) ) ->
                    if isGuessOrHole expr then
                        -- What's inside is marked already.
                        changedConv expr needs

                    else
                        changedConv (guess why expr) needs

                ( Nothing, Nothing ) ->
                    changedConv (hole why) Set.empty

        -- Before giving up, look through the user's aliases: a type alias is only another
        -- name for its type (a record that moved into an alias in another module is the
        -- same record).
        mismatch () =
            case ( expandAlias env.mig.defs oldTy, expandAlias env.mig.defs newTy ) of
                ( Nothing, Nothing ) ->
                    hint ()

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
                mismatch ()

        ( TTuple olds, TTuple news ) ->
            if List.length olds /= List.length news then
                mismatch ()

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
                        ("(\\( "
                            ++ String.join ", " vars
                            ++ " ) -> ( "
                            ++ String.join ", " (List.map (Tuple.first >> .expr) parts)
                            ++ " )) "
                            ++ value
                        )
                        (List.foldl (\( _, n ) acc -> Set.union n acc) Set.empty parts)

        ( TRecord olds, TRecord news ) ->
            let
                v =
                    "w3_r" ++ String.fromInt depth

                r =
                    convRecordFields env Nothing (depth + 1) olds news v
            in
            if r.same then
                sameConv value

            else
                changedConv ("(\\" ++ v ++ " -> { " ++ String.join ", " r.fields ++ " }) " ++ value) r.needs

        ( TNamed oldKey oldArgs, TNamed newKey newArgs ) ->
            case convNamed env depth ( oldKey, oldArgs ) ( newKey, newArgs ) value of
                Just converted ->
                    converted

                Nothing ->
                    mismatch ()

        _ ->
            mismatch ()


{-| `conv`, unless there's something it can't do or has to guess.
-}
sureConv : Env -> Int -> Ty -> Ty -> String -> Maybe ( String, Set Key )
sureConv env depth oldTy newTy value =
    let
        ( c, needs ) =
            conv { env | guessing = False } depth oldTy newTy value
    in
    if isGuessOrHole c.expr then
        Nothing

    else
        Just ( c.expr, needs )


{-| How a value most likely becomes one of another type: put in a type of its own (an id that
was a String), or taken out of one, or made a Maybe, a Float or a SeqDict.
-}
guessConv : Env -> Int -> Ty -> Ty -> String -> Maybe ( String, Set Key )
guessConv env depth oldTy newTy value =
    let
        mig =
            env.mig

        isMaybe ty =
            case ty of
                TNamed ( "Maybe", "Maybe" ) _ ->
                    True

                _ ->
                    False

        wrapping () =
            case ( wrapperOf mig.defs newTy, newTy ) of
                ( Just ( ctor, inside ), _ ) ->
                    sureConv env (depth + 1) oldTy inside value
                        |> Maybe.map (Tuple.mapFirst (\expr -> homeName mig newTy ctor ++ " " ++ wrapArg expr))

                ( Nothing, TNamed ( "Maybe", "Maybe" ) [ inside ] ) ->
                    if isMaybe oldTy then
                        Nothing

                    else
                        sureConv env (depth + 1) oldTy inside value
                            |> Maybe.map (Tuple.mapFirst (\expr -> "Just " ++ wrapArg expr))

                _ ->
                    Nothing

        unwrapping () =
            let
                v =
                    "w3_u" ++ String.fromInt depth
            in
            wrapperOf mig.defs oldTy
                |> Maybe.andThen
                    (\( ctor, inside ) ->
                        sureConv env (depth + 1) inside newTy v
                            |> Maybe.map
                                (Tuple.mapFirst
                                    (\expr ->
                                        "(\\("
                                            ++ oldVariant oldTy ctor
                                            ++ " "
                                            ++ v
                                            ++ ") -> "
                                            ++ expr
                                            ++ ") "
                                            ++ wrapArg value
                                    )
                                )
                    )

        through container old =
            let
                ( c, needs ) =
                    conv
                        env
                        depth
                        (TNamed ( container, container ) old)
                        newTy
                        ("("
                            ++ container
                            ++ ".fromList ("
                            ++ String.dropLeft (String.length "Seq") container
                            ++ ".toList "
                            ++ value
                            ++ "))"
                        )
            in
            Just ( c.expr, needs )
    in
    if not env.guessing then
        Nothing

    else
        case ( oldTy, newTy ) of
            ( TNamed ( "Basics", "Int" ) _, TNamed ( "Basics", "Float" ) _ ) ->
                Just ( "toFloat " ++ wrapArg value, Set.empty )

            ( TNamed ( "Dict", "Dict" ) old, TNamed ( "SeqDict", "SeqDict" ) _ ) ->
                through "SeqDict" old

            ( TNamed ( "Set", "Set" ) old, TNamed ( "SeqSet", "SeqSet" ) _ ) ->
                through "SeqSet" old

            _ ->
                case wrapping () of
                    Just wrapped ->
                        Just wrapped

                    Nothing ->
                        unwrapping ()


{-| The new type of the program's that a value is now in, if all it has is that value: an id that
was a String. `migrationFunction` writes a function for each.
-}
wrappedBy : Env -> Ty -> Ty -> Maybe Key
wrappedBy env oldTy newTy =
    case ( newTy, wrapperOf env.mig.defs newTy ) of
        ( TNamed key [], Just ( _, inside ) ) ->
            if env.guessing && inside == oldTy && fixed inside && bothVersions env.mig key == Nothing then
                Just key

            else
                Nothing

        _ ->
            Nothing


{-| The only variant of a type that has just one, with one thing in it.
-}
wrapperOf : Dict Key Def -> Ty -> Maybe ( String, Ty )
wrapperOf defs ty =
    case ty of
        TNamed key args ->
            case Dict.get key defs |> Maybe.map (\def -> ( def.body, def.generics )) of
                Just ( Custom [ ( ctor, [ inside ] ) ], generics ) ->
                    if List.length generics == List.length args then
                        Just ( ctor, substituteVars (Dict.fromList (List.map2 Tuple.pair generics args)) inside )

                    else
                        Nothing

                _ ->
                    Nothing

        _ ->
            Nothing


{-| A variant's full name, where the new version has the type.
-}
homeName : Mig -> Ty -> String -> String
homeName mig ty ctor =
    case ty of
        TNamed ( moduleName, _ ) _ ->
            mig.newHome moduleName ++ "." ++ ctor

        _ ->
            ctor


{-| The same, of a type of the old version.
-}
oldVariant : Ty -> String -> String
oldVariant ty ctor =
    case ty of
        TNamed ( moduleName, _ ) _ ->
            moduleName ++ "." ++ ctor

        _ ->
            ctor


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
    in
    if Dict.member newKey mig.defs && not (isFrozen (Tuple.first newKey)) then
        -- One of the user's types: its function, when it's in both versions.
        if mig.oldKey newKey == oldKey && bothVersions mig newKey /= Nothing then
            let
                flags =
                    Dict.get newKey mig.used |> Maybe.withDefault (List.map (\_ -> True) newArgs)

                mappers =
                    List.map3 (\flag o n -> ( flag, o, n )) flags oldArgs newArgs
                        |> List.filter (\( flag, _, _ ) -> flag)
                        |> List.map (\( _, o, n ) -> convFn env depth o n)
            in
            if
                homeKey mig.newHome newKey
                    == oldKey
                    && List.all
                        (\( o, n ) -> convFn env depth o n |> (\( _, isSame, _ ) -> isSame))
                        (List.map2 Tuple.pair oldArgs newArgs)
            then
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
                            ("SeqDict.fromList (List.map (\\( "
                                ++ pair
                                ++ "_k, "
                                ++ pair
                                ++ "_v ) -> ( "
                                ++ applyFn fk (pair ++ "_k")
                                ++ ", "
                                ++ applyFn f (pair ++ "_v")
                                ++ " )) (SeqDict.toList "
                                ++ value
                                ++ "))"
                            )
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
                            ("Kv.fromList (Kv.foldUnordered (\\"
                                ++ pair
                                ++ "_k "
                                ++ pair
                                ++ "_v "
                                ++ pair
                                ++ "_acc -> ( "
                                ++ applyFn fk (pair ++ "_k")
                                ++ ", "
                                ++ applyFn f (pair ++ "_v")
                                ++ " ) :: "
                                ++ pair
                                ++ "_acc) [] "
                                ++ value
                                ++ ")"
                            )
                            (Set.union needsK needs)
                        )

            ( ( "Interned", "Interner" ), [ o ], [ n ] ) ->
                let
                    ( f, isSame, needs ) =
                        convFn env depth o n

                    p =
                        "w3_p" ++ String.fromInt depth
                in
                if isSame then
                    Just (sameConv value)

                else
                    -- Each value converted and interned again in id order, so each keeps
                    -- its id and the ids kept elsewhere (a recording's frames, a node's
                    -- children) still point at it. Unless two different old values
                    -- convert to equal ones: then the ids after the second move down.
                    Just
                        (changedConv
                            ("List.foldl (\\"
                                ++ p
                                ++ "_v "
                                ++ p
                                ++ "_acc -> Tuple.second (Interned.intern ("
                                ++ applyFn f ("(Interned.value " ++ p ++ "_v)")
                                ++ ") "
                                ++ p
                                ++ "_acc)) Interned.empty (List.filterMap (\\"
                                ++ p
                                ++ "_i -> Interned.byId "
                                ++ p
                                ++ "_i "
                                ++ value
                                ++ ") (List.range 0 (Interned.size "
                                ++ value
                                ++ " - 1)))"
                            )
                            needs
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
                    Just
                        (changedConv
                            ("Result.mapError " ++ fe ++ " (Result.map " ++ fa ++ " " ++ value ++ ")")
                            (Set.union needsE needsA)
                        )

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



-- VALUES WITHOUT THEIR TYPES (elm/src/Inspect.elm)


{-| The functions asked for with `Inspect.byWire` and `Inspect.changesByWire`: where, and what
goes there; and the ones written for that, by the module they go in.
-}
type alias Inspections =
    { stubs : List { moduleName : String, row : Int, placeholder : String, code : String }
    , added : Dict String (List InspectFunction)
    }


type alias InspectFunction =
    { name : String, code : String }


inspectionsOf : Ctx -> Dict String Module -> Inspections
inspectionsOf ctx modules =
    let
        found : List { module_ : Module, row : Int, placeholder : String, ty : Ty }
        found =
            Dict.values modules
                |> List.filter (\m -> not (isFrozen m.name) && String.contains "yWire" m.source)
                |> List.concatMap (\m -> List.filterMap (inspectStub m) m.file.declarations)

        values : Set Key
        values =
            inspectReach
                ctx
                isOpaque
                (List.concatMap (.ty >> namedIn) (List.filter (\stub -> not (isRead stub)) found))
                Set.empty

        isRead : { a | placeholder : String } -> Bool
        isRead stub =
            stub.placeholder == "readByWire" || stub.placeholder == "rereadByWire"

        reread : Set Key
        reread =
            List.filter (\stub -> stub.placeholder == "rereadByWire") found
                |> List.concatMap (.ty >> namedIn)
                |> List.foldl (changesReach ctx) Set.empty

        read : Set Key
        read =
            inspectReach ctx isInOnePiece (List.concatMap (.ty >> namedIn) (List.filter isRead found)) Set.empty

        changes : Set Key
        changes =
            List.filter (\stub -> stub.placeholder == "changesByWire") found
                |> List.concatMap (.ty >> namedIn)
                |> List.foldl (changesReach ctx) Set.empty

        functions : Set Key -> (Module -> Def -> InspectFunction) -> List ( String, InspectFunction )
        functions keys write =
            Set.toList keys
                |> List.filterMap
                    (\(( moduleName, _ ) as key) ->
                        Maybe.map2
                            (\m def -> ( moduleName, write m def ))
                            (Dict.get moduleName modules)
                            (Dict.get key ctx.defs)
                    )
    in
    { stubs =
        List.map
            (\stub ->
                { moduleName = stub.module_.name
                , row = stub.row
                , placeholder = "Inspect." ++ stub.placeholder
                , code =
                    case ( stub.placeholder, stub.ty ) of
                        ( "changesByWire", TNamed key _ ) ->
                            qualify stub.module_ (Tuple.first key) ("w3_changes_" ++ Tuple.second key)

                        ( "changesByWire", _ ) ->
                            "Inspect.changesByWire"

                        ( "rereadByWire", TNamed key _ ) ->
                            qualify stub.module_ (Tuple.first key) ("w3_reread_" ++ Tuple.second key) ++ " []"

                        ( "rereadByWire", _ ) ->
                            "Inspect.rereadByWire"

                        ( "readByWire", ty ) ->
                            readFn ctx stub.module_ 1 ty

                        ( _, ty ) ->
                            inspectFn ctx stub.module_ 1 ty
                }
            )
            found
    , added =
        functions values (inspectFunction ctx)
            ++ functions changes (changesFunction ctx)
            ++ functions read (readFunction ctx)
            ++ functions reread (rereadFunction ctx)
            |> List.foldl
                (\( moduleName, function ) ->
                    Dict.update moduleName (\others -> Just (Maybe.withDefault [] others ++ [ function ]))
                )
                Dict.empty
    }


{-| A declaration whose body is one of the placeholders, with the type in its signature.
-}
inspectStub : Module -> Node Declaration -> Maybe { module_ : Module, row : Int, placeholder : String, ty : Ty }
inspectStub m declaration =
    case Syntax.value declaration of
        FunctionDeclaration f ->
            case ( f.signature, Syntax.value (Syntax.value f.declaration).expression ) of
                ( Just signature, FunctionOrValue [ "Inspect" ] name ) ->
                    case
                        ( List.member name [ "byWire", "changesByWire", "readByWire", "rereadByWire" ]
                        , Syntax.value (Syntax.value signature).typeAnnotation
                        )
                    of
                        ( True, FunctionTypeAnnotation argument result ) ->
                            Just
                                { module_ = m
                                , row = (Syntax.range (Syntax.value f.declaration).expression).start.row
                                , placeholder = name
                                , ty =
                                    case ( name, canonical m (Syntax.value result) ) of
                                        ( "readByWire", TNamed ( "Maybe", "Maybe" ) [ item ] ) ->
                                            item

                                        _ ->
                                            canonical m (Syntax.value argument)
                                }

                        _ ->
                            Nothing

                _ ->
                    Nothing

        _ ->
            Nothing


{-| The program's types a value of these is made of, without going into those `isLeftOut` says.
-}
inspectReach : Ctx -> (Key -> Bool) -> List Key -> Set Key -> Set Key
inspectReach ctx isLeftOut queue seen =
    case queue of
        [] ->
            seen

        key :: others ->
            case ( Set.member key seen || isLeftOut key, Dict.get key ctx.defs ) of
                ( False, Just def ) ->
                    inspectReach
                        ctx
                        isLeftOut
                        (List.concatMap namedIn (bodyTypes def.body) ++ others)
                        (Set.insert key seen)

                _ ->
                    inspectReach ctx isLeftOut others seen


{-| The records whose changes are looked for field by field, from the one named: those that are
fields of it, and of those.
-}
changesReach : Ctx -> Key -> Set Key -> Set Key
changesReach ctx key seen =
    if Set.member key seen then
        seen

    else
        case changedFields ctx (TNamed key []) of
            Just fields ->
                List.foldl
                    (\( _, ty ) acc ->
                        case ty of
                            TNamed inner [] ->
                                changesReach ctx inner acc

                            _ ->
                                acc
                    )
                    (Set.insert key seen)
                    fields

            Nothing ->
                seen


changedFields : Ctx -> Ty -> Maybe (List ( String, Ty ))
changedFields ctx ty =
    case ty of
        TNamed key [] ->
            case Dict.get key ctx.defs |> Maybe.map .body of
                Just (Alias (TRecord fields)) ->
                    Just fields

                _ ->
                    Nothing

        _ ->
            Nothing


changesFunction : Ctx -> Module -> Def -> InspectFunction
changesFunction ctx m def =
    let
        name : String
        name =
            "w3_changes_" ++ def.name

        fields : List ( String, Ty )
        fields =
            changedFields ctx (TNamed ( def.moduleName, def.name ) []) |> Maybe.withDefault []

        isUnsavedType : Ty -> Bool
        isUnsavedType ty =
            case ty of
                TNamed key _ ->
                    isUnsaved key

                _ ->
                    False

        field : ( String, Ty ) -> String
        field ( fieldName, ty ) =
            let
                before =
                    "w3_a." ++ fieldName

                after =
                    "w3_b." ++ fieldName

                difference =
                    case ( ty, changedFields ctx ty ) of
                        ( TNamed key _, Just _ ) ->
                            "Inspect.inField "
                                ++ stringLiteral fieldName
                                ++ " ("
                                ++ qualify m (Tuple.first key) ("w3_changes_" ++ Tuple.second key)
                                ++ " "
                                ++ before
                                ++ " "
                                ++ after
                                ++ ")"

                        _ ->
                            "[ Inspect.changed "
                                ++ stringLiteral fieldName
                                ++ " "
                                ++ inspectLazy ctx m 1 ty before
                                ++ " "
                                ++ inspectLazy ctx m 1 ty after
                                ++ " ]"
            in
            if mentionsAny ctx.pieces.opaque ty then
                difference

            else
                "if " ++ before ++ " == " ++ after ++ " then [] else " ++ difference
    in
    { name = name
    , code =
        name
            ++ " : "
            ++ def.name
            ++ " -> "
            ++ def.name
            ++ " -> List Inspect.Change\n"
            ++ name
            ++ " w3_a w3_b =\n    "
            ++ layoutList 4 "List.concat" (List.map field (List.filter (\( _, ty ) -> not (isUnsavedType ty)) fields))
    }


inspectFunction : Ctx -> Module -> Def -> InspectFunction
inspectFunction ctx m def =
    let
        generics : List String
        generics =
            usedOf ctx def

        name : String
        name =
            "w3_value_" ++ def.name

        body : String
        body =
            case inspectedBody ( m.name, def.name ) def.body of
                Custom variants ->
                    "    case w3_v of\n"
                        ++ String.join "\n\n"
                            (List.map
                                (\( ctor, tys ) ->
                                    let
                                        vars =
                                            List.indexedMap (\i _ -> "w3_x" ++ String.fromInt i) tys
                                    in
                                    "        "
                                        ++ String.join " " (ctor :: vars)
                                        ++ " ->\n            "
                                        ++ layoutList
                                            12
                                            ("Inspect.VariantValue " ++ stringLiteral ctor)
                                            (List.map2 (inspectLazy ctx m 1) tys vars)
                                )
                                variants
                            )

                Alias (TRecord fields) ->
                    "    " ++ inspectRecord ctx m 1 fields "w3_v"

                Alias ty ->
                    "    " ++ inspectFn ctx m 1 ty ++ " w3_v"
    in
    { name = name
    , code =
        name
            ++ " : "
            ++ String.concat (List.map (\g -> "Inspect.Show " ++ g ++ " -> ") generics)
            ++ typeExpr def
            ++ " -> Inspect.Value\n"
            ++ name
            ++ String.concat (List.map (\g -> " (Inspect.Show w3_show_" ++ g ++ ")") generics)
            ++ " w3_v =\n"
            ++ body
    }


inspectRecord : Ctx -> Module -> Int -> List ( String, Ty ) -> String -> String
inspectRecord ctx m depth fields v =
    "Inspect.RecordValue [ "
        ++ String.join
            ", "
            (List.map
                (\( name, ty ) ->
                    "( " ++ stringLiteral name ++ ", " ++ inspectLazy ctx m depth ty (v ++ "." ++ name) ++ " )"
                )
                fields
            )
        ++ " ]"


{-| The `Value` of an expression of type `ty`, made only when it is looked at.
-}
inspectLazy : Ctx -> Module -> Int -> Ty -> String -> String
inspectLazy ctx m depth ty expression =
    "(Inspect.Lazy (\\() -> " ++ inspectFn ctx m depth ty ++ " " ++ expression ++ "))"


{-| An expression for a function that makes a `Value` of a `ty` (see `encFn`).
-}
inspectFn : Ctx -> Module -> Int -> Ty -> String
inspectFn ctx m depth ty =
    let
        show : Ty -> String
        show item =
            " (Inspect.Show " ++ inspectFn ctx m depth item ++ ")"
    in
    case ty of
        TVar v ->
            "w3_show_" ++ v

        TUnit ->
            "(\\() -> Inspect.UnitValue)"

        TTuple items ->
            let
                vars : List String
                vars =
                    List.indexedMap (\i _ -> "w3_t" ++ String.fromInt depth ++ "_" ++ String.fromInt i) items
            in
            "(\\( "
                ++ String.join ", " vars
                ++ " ) -> Inspect.TupleValue [ "
                ++ String.join ", " (List.map2 (inspectLazy ctx m (depth + 1)) items vars)
                ++ " ])"

        TRecord fields ->
            let
                v : String
                v =
                    "w3_r" ++ String.fromInt depth
            in
            "(\\" ++ v ++ " -> " ++ inspectRecord ctx m (depth + 1) fields v ++ ")"

        TNamed key args ->
            case ( Dict.get key inspectBuiltins, Dict.get key ctx.defs ) of
                ( Just "", _ ) ->
                    "(Inspect.opaque " ++ stringLiteral (keyName key) ++ ")"

                ( Just builtin, _ ) ->
                    "(" ++ builtin ++ String.concat (List.map show (dataArgs ctx.used key args)) ++ ")"

                ( Nothing, Just _ ) ->
                    if isOpaque key then
                        "(Inspect.opaque " ++ stringLiteral (keyName key) ++ ")"

                    else
                        "("
                            ++ qualify m (Tuple.first key) ("w3_value_" ++ Tuple.second key)
                            ++ String.concat (List.map show (dataArgs ctx.used key args))
                            ++ ")"

                ( Nothing, Nothing ) ->
                    "(Inspect.opaque " ++ stringLiteral (keyName key) ++ ")"

        TFunction ->
            "(Inspect.opaque \"function\")"

        TExtensibleRecord ->
            "(Inspect.opaque \"record\")"

        TUnknown name ->
            "(Inspect.opaque " ++ stringLiteral name ++ ")"


{-| A function that makes a value of the type again from its `Inspect.Value`.
-}
readFunction : Ctx -> Module -> Def -> InspectFunction
readFunction ctx m def =
    let
        name : String
        name =
            "w3_read_" ++ def.name

        header : String -> String
        header value =
            name
                ++ String.concat (List.map (\g -> " (Inspect.Read w3_read_" ++ g ++ ")") (usedOf ctx def))
                ++ " "
                ++ value
                ++ " =\n"

        variant : ( String, List Ty ) -> String
        variant ( ctor, tys ) =
            let
                vars : List String
                vars =
                    List.indexedMap (\i _ -> "w3_x" ++ String.fromInt i) tys
            in
            "        "
                ++ layoutList 8 ("Inspect.VariantValue " ++ stringLiteral ctor) vars
                ++ " ->\n            "
                ++ readAll
                    (\values -> String.join " " (ctor :: values))
                    (List.map2 (\ty var -> "(" ++ readFn ctx m 1 ty ++ " " ++ var ++ ")") tys vars)
    in
    { name = name
    , code =
        case ( unsavedValue m def.name, inspectedBody ( m.name, def.name ) (Custom []), def.body ) of
            ( Just empty, Custom [], _ ) ->
                header "_" ++ "    Just " ++ empty

            ( _, Custom ((_ :: _) as variants), _ ) ->
                readVariants (header "w3_v") (List.map variant variants)

            ( _, _, Custom variants ) ->
                readVariants (header "w3_v") (List.map variant variants)

            ( _, _, Alias ty ) ->
                header "w3_v" ++ "    " ++ readFn ctx m 1 ty ++ " w3_v"
    }


readVariants : String -> List String -> String
readVariants header variants =
    header
        ++ "    case Inspect.force w3_v of\n"
        ++ String.join "\n\n" variants
        ++ "\n\n        _ ->\n            Nothing"


{-| A function that makes a record of the Model again: those of its fields that changed, and of the records in it.
-}
rereadFunction : Ctx -> Module -> Def -> InspectFunction
rereadFunction ctx m def =
    let
        name : String
        name =
            "w3_reread_" ++ def.name

        fields : List ( String, Ty )
        fields =
            changedFields ctx (TNamed ( def.moduleName, def.name ) []) |> Maybe.withDefault []

        field : ( String, Ty ) -> String
        field ( fieldName, ty ) =
            let
                before : String
                before =
                    "w3_a." ++ fieldName

                changed : String -> String
                changed reader =
                    "(Inspect.rereadField "
                        ++ stringLiteral fieldName
                        ++ " w3_path "
                        ++ before
                        ++ " (Inspect.Read "
                        ++ reader
                        ++ ") w3_d)"
            in
            case ( ty, changedFields ctx ty ) of
                ( TNamed key _, Just _ ) ->
                    changed
                        ("("
                            ++ qualify m (Tuple.first key) ("w3_reread_" ++ Tuple.second key)
                            ++ " ("
                            ++ stringLiteral fieldName
                            ++ " :: w3_path) "
                            ++ before
                            ++ ")"
                        )

                ( TNamed key _, Nothing ) ->
                    if isUnsaved key then
                        -- The interpreter doesn't have it as it is.
                        "(Just " ++ before ++ ")"

                    else
                        changed (readFn ctx m 1 ty)

                _ ->
                    changed (readFn ctx m 1 ty)
    in
    { name = name
    , code =
        name
            ++ " : List String -> "
            ++ def.name
            ++ " -> Inspect.Value -> Maybe "
            ++ def.name
            ++ "\n"
            ++ name
            ++ " w3_path w3_a w3_v =\n    let\n        w3_d =\n            Inspect.fieldsOf w3_v\n    in\n    "
            ++ readAll (recordOf fields) (List.map field fields)
    }


recordOf : List ( String, Ty ) -> List String -> String
recordOf fields values =
    if List.isEmpty values then
        "{}"

    else
        "{ " ++ String.join ", " (List.map2 (\( name, _ ) value -> name ++ " = " ++ value) fields values) ++ " }"


{-| `decAll` for readers, which give a Maybe.
-}
readAll : (List String -> String) -> List String -> String
readAll build readers =
    case decAll build readers of
        [ value ] ->
            String.replace "Wire.succeed " "Just (" value ++ ")"

        parts ->
            String.join " " parts |> String.replace "Wire.map1 " "Maybe.map " |> String.replace "Wire.map" "Maybe.map"


readBox : Ctx -> Module -> Int -> Ty -> String
readBox ctx m depth ty =
    "(Inspect.Read " ++ readFn ctx m depth ty ++ ")"


{-| An expression for a function that makes a `ty` of an `Inspect.Value`.
-}
readFn : Ctx -> Module -> Int -> Ty -> String
readFn ctx m depth ty =
    let
        call : String -> List Ty -> String
        call function items =
            "(" ++ function ++ String.concat (List.map (\item -> " " ++ readBox ctx m depth item) items) ++ ")"
    in
    case ty of
        TVar v ->
            "w3_read_" ++ v

        TUnit ->
            "Inspect.readUnit"

        TTuple items ->
            call ("Inspect.readTuple" ++ String.fromInt (List.length items)) items

        TRecord fields ->
            let
                found : String
                found =
                    "w3_d" ++ String.fromInt depth

                value : String
                value =
                    "w3_v" ++ String.fromInt depth
            in
            "(\\"
                ++ value
                ++ " -> let "
                ++ found
                ++ " = Inspect.fieldsOf "
                ++ value
                ++ " in "
                ++ readAll (recordOf fields)
                    (List.map
                        (\( name, item ) ->
                            "(Inspect.readField "
                                ++ stringLiteral name
                                ++ " "
                                ++ readBox ctx m (depth + 1) item
                                ++ " "
                                ++ found
                                ++ ")"
                        )
                        fields
                    )
                ++ ")"

        TNamed key args ->
            case ( Dict.get key readBuiltins, Dict.get key ctx.defs ) of
                ( Just builtin, _ ) ->
                    call builtin (dataArgs ctx.used key args)

                ( Nothing, Just _ ) ->
                    if isInOnePiece key then
                        -- Inspect has only its name.
                        "Inspect.readNothing"

                    else
                        call (qualify m (Tuple.first key) ("w3_read_" ++ Tuple.second key)) (dataArgs ctx.used key args)

                ( Nothing, Nothing ) ->
                    "Inspect.readNothing"

        TFunction ->
            "Inspect.readNothing"

        TExtensibleRecord ->
            "Inspect.readNothing"

        TUnknown _ ->
            "Inspect.readNothing"


{-| Inspect.elm's function for each of the packages' types. Those that aren't here can't be made.
-}
readBuiltins : Dict Key String
readBuiltins =
    Dict.fromList
        [ ( ( "Basics", "Int" ), "Inspect.readInt" )
        , ( ( "Basics", "Float" ), "Inspect.readFloat" )
        , ( ( "Basics", "Bool" ), "Inspect.readBool" )
        , ( ( "Basics", "Order" ), "Inspect.readOrder" )
        , ( ( "String", "String" ), "Inspect.readString" )
        , ( ( "Char", "Char" ), "Inspect.readChar" )
        , ( ( "Bytes", "Bytes" ), "Inspect.readBytes" )
        , ( ( "LargeData", "LargeData" ), "Inspect.readLargeData" )
        , ( ( "List", "List" ), "Inspect.readList" )
        , ( ( "Array", "Array" ), "Inspect.readArray" )
        , ( ( "Set", "Set" ), "Inspect.readSet" )
        , ( ( "Dict", "Dict" ), "Inspect.readDict" )
        , ( ( "SeqSet", "SeqSet" ), "Inspect.readSeqSet" )
        , ( ( "SeqDict", "SeqDict" ), "Inspect.readSeqDict" )
        , ( ( "Maybe", "Maybe" ), "Inspect.readMaybe" )
        , ( ( "Result", "Result" ), "Inspect.readResult" )
        , ( ( "Quantity", "Quantity" ), "Inspect.readQuantity" )
        , ( ( "Date", "Date" ), "Inspect.readDate" )
        , ( ( "Time", "Posix" ), "Inspect.readPosix" )
        ]


{-| Whether Inspect shows only the type's name: the caches that are never saved, which can be big or hold
functions. But a module's text is just a string, and the Code app's code can't be stepped into without it.
-}
isOpaque : Key -> Bool
isOpaque key =
    (isUnsaved key && inspectedBody key (Custom []) == Custom []) || isInOnePiece key


{-| What a type is made of, for Inspect to show. A type that is never saved doesn't have that from its module
(`unsavedBody`), so it is here for the one that isn't opaque.
-}
inspectedBody : Key -> Body -> Body
inspectedBody key body =
    if key == ( "Code.Module", "Text" ) then
        Custom [ ( "Made", [ TNamed ( "String", "String" ) [] ] ), ( "NotMade", [] ) ]

    else
        body


{-| Inspect.elm's function for each of the packages' types; "" for one that isn't looked into.
-}
inspectBuiltins : Dict Key String
inspectBuiltins =
    Dict.fromList
        [ ( ( "Basics", "Int" ), "Inspect.int" )
        , ( ( "Basics", "Float" ), "Inspect.float" )
        , ( ( "Basics", "Bool" ), "Inspect.bool" )
        , ( ( "Basics", "Never" ), "never" )
        , ( ( "Basics", "Order" ), "Inspect.order" )
        , ( ( "String", "String" ), "Inspect.string" )
        , ( ( "Char", "Char" ), "Inspect.CharValue" )
        , ( ( "Bytes", "Bytes" ), "Inspect.BytesValue" )
        , ( ( "LargeData", "LargeData" ), "Inspect.largeData" )
        , ( ( "List", "List" ), "Inspect.list" )
        , ( ( "Array", "Array" ), "Inspect.array" )
        , ( ( "Set", "Set" ), "Inspect.set" )
        , ( ( "Dict", "Dict" ), "Inspect.dict" )
        , ( ( "SeqSet", "SeqSet" ), "Inspect.seqSet" )
        , ( ( "SeqDict", "SeqDict" ), "Inspect.seqDict" )
        , ( ( "Kv", "Kv" ), "Inspect.kv" )
        , ( ( "Interned", "Interner" ), "Inspect.interner" )
        , ( ( "Maybe", "Maybe" ), "Inspect.maybe" )
        , ( ( "Result", "Result" ), "Inspect.result" )
        , ( ( "Quantity", "Quantity" ), "Inspect.quantity" )
        , ( ( "Date", "Date" ), "Inspect.date" )
        , ( ( "Time", "Posix" ), "Inspect.posix" )
        , ( ( "Json.Encode", "Value" ), "Inspect.json" )
        , ( ( "Json.Decode", "Value" ), "Inspect.json" )
        ]


{-| Writes the functions into the modules' texts, which may have codecs in them already: lines
stay where they were.
-}
addInspection : Inspections -> Dict String Module -> List SourceFile -> List SourceFile
addInspection inspections modules files =
    let
        byPath : Dict String Module
        byPath =
            Dict.values modules |> List.map (\m -> ( m.path, m )) |> Dict.fromList

        fill : Module -> List String -> List String
        fill m lines =
            case List.filter (\stub -> stub.moduleName == m.name) inspections.stubs of
                [] ->
                    lines

                stubs ->
                    let
                        byRow : Dict Int { moduleName : String, row : Int, placeholder : String, code : String }
                        byRow =
                            List.map (\stub -> ( stub.row, stub )) stubs |> Dict.fromList
                    in
                    List.indexedMap
                        (\i line ->
                            case Dict.get (i + 1) byRow of
                                Just stub ->
                                    String.replace stub.placeholder stub.code line

                                Nothing ->
                                    line
                        )
                        lines

        import_ : Module -> List String -> List String
        import_ m lines =
            if List.any (\i -> Syntax.value (Syntax.value i).moduleName == [ "Inspect" ]) m.file.imports then
                lines

            else
                addImportAfter m "import Inspect" lines

        write : Module -> String -> String
        write m source =
            case Dict.get m.name inspections.added of
                Just functions ->
                    (String.lines source
                        |> fill m
                        |> exposeNames m (List.map .name functions)
                        |> import_ m
                        |> String.join "\n"
                    )
                        ++ "\n\n\n-- VALUES WITHOUT THEIR TYPES, written by tools/wire (Inspect.elm)\n\n\n"
                        ++ String.join "\n\n\n" (List.map .code functions)
                        ++ "\n"

                Nothing ->
                    if List.any (\stub -> stub.moduleName == m.name) inspections.stubs then
                        String.lines source |> fill m |> String.join "\n"

                    else
                        source
    in
    List.map
        (\file ->
            case Dict.get file.path byPath of
                Just m ->
                    { file | source = write m file.source }

                Nothing ->
                    file
        )
        files



-- THE MODEL AS A TREE


{-| Where `modelTreeModule` is written, in the source directory: it is checked in, as
it is a source like any other (the code rules see what it uses), and `make` writes it again.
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


{-| Whether the module exposes `init : Model`.
-}
startsAsInit : Module -> Bool
startsAsInit m =
    exposesValue m "init" && String.contains "\ninit : Model\n" m.source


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
                                pattern ( ctor, args )
                                    ++ " ->\n            "
                                    ++ indexExpr 12 (List.indexedMap (argTree ctor args) args)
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
                            ++ indexCases
                                4
                                (List.map (\( ctor, _ ) -> "ModelTree.apply put " ++ qualified ctor) nullary)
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
            "(ModelTree.tuple"
                ++ String.fromInt (List.length items)
                ++ String.concat (List.map (\t -> " " ++ treeExpr env depth t) items)
                ++ ")"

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

        ( "Interned", "Interner" ) ->
            "interner"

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
