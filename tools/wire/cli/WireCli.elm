module WireCli exposing (main)

{-| tools/wire: writes encoders and decoders for Elm OS's Model and Msg (see
elm/src/WireGen/Generate.elm), so Persist.elm can save them without hand-written codecs.

    wire --src elm/src --out build/wire/src --runtime elm/src/Wire.elm \
        --entry ElmOs --config Main.persistConfig --model Main.Model --msg Main.Msg

It copies every .elm file under --src to --out, adding the encoders and decoders to
the modules that define the types, and writes the Wire module (--runtime) and the
program's entry module (--entry), and Generated/ModelTree.elm, the Model as a tree for
the Model viewer app (`make` copies it back into elm/src, where it is checked in). A
file whose text hasn't changed isn't written
again, so eco only recompiles what changed, and .elm files in --out that are no
longer in --src are deleted.

With `--cache <file>`, what it parsed is kept in the file, and a module whose text
hasn't changed since isn't parsed again (most of the time it takes otherwise).

-}

import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Dict exposing (Dict)
import FileSystem
import Path
import Set
import Stream
import System
import Task exposing (Task)
import WireGen.Generate as Generate
import WireGen.Syntax as Syntax


main : Platform.Program System.Environment () ()
main =
    System.simpleProgram run


type alias Flags =
    { src : String
    , out : String
    , runtime : String
    , options : Generate.Options

    -- `--draft yes` (in options): build even if the Model's types changed with no migration.
    -- `--freeze yes`: freeze the program as a new version instead (`make migration`),
    -- `--version <n>` as that version rather than the one after the newest.
    , freeze : Bool
    , version : Maybe Int

    -- `--freeze-local <dir>`: freeze the running build's sources, in <dir>, as
    -- Evergreen.Local, with a migration from them to --src's types (Generate.freezeLocal),
    -- and write those files into --src. For a build made on the computer.
    , freezeLocal : Maybe String

    -- `--cache <file>`: what was parsed before (Generate.Parsed).
    , cache : Maybe String

    -- `--assets <dir>`: the asset modules (elm/assets, without its files/), see
    -- Generate.Asset. `--asset-keys <file>`: the keys AssetGen.elm gave last time, a line
    -- each, "Module.name key".
    , assets : Maybe String
    , assetKeys : Maybe String
    }


{-| Fails, which makes the exit code 1, when anything is wrong.
-}
run : System.Environment -> Task () ()
run env =
    case flags (List.drop 1 env.args) of
        Err problem ->
            fail env [ problem ]

        Ok f0 ->
            Task.map3 (\runtime ( srcFiles, assetFiles ) keys -> ( runtime, srcFiles ++ assetFiles, ( List.map .path assetFiles, keys ) ))
                (readText f0.runtime)
                (Task.map2 Tuple.pair
                    (elmFiles f0.src "" |> Task.andThen (List.map (\p -> readText (f0.src ++ "/" ++ p) |> Task.map (Generate.SourceFile p)) >> Task.sequence))
                    (case f0.assets of
                        Just dir ->
                            elmFiles dir ""
                                |> Task.onError (\_ -> Task.succeed [])
                                |> Task.map (List.filter (\p -> not (String.startsWith "files/" p)))
                                |> Task.andThen (List.map (\p -> readText (dir ++ "/" ++ p) |> Task.map (Generate.SourceFile p)) >> Task.sequence)

                        Nothing ->
                            Task.succeed []
                    )
                )
                (case f0.assetKeys of
                    Just path ->
                        readText path |> Task.onError (\_ -> Task.succeed "")

                    Nothing ->
                        Task.succeed ""
                )
                |> Task.andThen
                    (\( runtime, sources, ( assetPaths, keysText ) ) ->
                        let
                            options =
                                f0.options

                            f =
                                { f0
                                    | options =
                                        { options
                                            | assets = Set.fromList assetPaths
                                            , assetKeys =
                                                keysText
                                                    |> String.lines
                                                    |> List.filterMap
                                                        (\line ->
                                                            case String.words line of
                                                                [ name, key ] ->
                                                                    Just ( name, key )

                                                                _ ->
                                                                    Nothing
                                                        )
                                                    |> Dict.fromList
                                        }
                                }

                            clashes =
                                sources
                                    |> List.map .path
                                    |> List.foldl
                                        (\p ( seen, dup ) ->
                                            ( Set.insert p seen
                                            , if Set.member p seen then
                                                p :: dup

                                              else
                                                dup
                                            )
                                        )
                                        ( Set.empty, [] )
                                    |> Tuple.second
                        in
                        if not (List.isEmpty clashes) then
                            Task.succeed (List.map (\p -> p ++ " is both in " ++ f.src ++ " and in the assets") clashes)

                        else
                            case f.freezeLocal of
                                Just runningDir ->
                                    elmFiles runningDir ""
                                        |> Task.andThen (List.map (\p -> readText (runningDir ++ "/" ++ p) |> Task.map (Generate.SourceFile p)) >> Task.sequence)
                                        |> Task.andThen
                                            (\running ->
                                                case Generate.freezeLocal f.options running sources of
                                                    Err problems ->
                                                        Task.succeed problems

                                                    Ok outputs ->
                                                        -- In place of the copies there were.
                                                        sources
                                                            |> List.filter (\file -> Generate.isLocalCopyPath file.path)
                                                            |> List.map (\file -> FileSystem.remove { recursive = False } (Path.fromPosixString (f.src ++ "/" ++ file.path)))
                                                            |> Task.sequence
                                                            |> Task.andThen (\_ -> outputs |> List.map (writeIfChanged f.src) |> Task.sequence)
                                                            |> Task.andThen (\_ -> Stream.logLine ("wire: wrote " ++ String.join ", " (List.map .path outputs)) env.stdout)
                                                            |> Task.map (\_ -> [])
                                            )

                                Nothing ->
                                    runOther f env runtime sources
                    )
                |> Task.onError (\e -> Task.succeed [ FileSystem.errorToString e ])
                |> Task.andThen
                    (\problems ->
                        if List.isEmpty problems then
                            Task.succeed ()

                        else
                            fail env problems
                    )


runOther : Flags -> System.Environment -> String -> List Generate.SourceFile -> Task FileSystem.Error (List String)
runOther f env runtime sources =
    if f.freeze then
        case Generate.freeze f.options f.version sources of
            Err problems ->
                Task.succeed problems

            Ok outputs ->
                outputs
                    |> List.map (\file -> writeIfChanged f.src file |> Task.andThen (\_ -> Stream.logLine ("wire: wrote " ++ f.src ++ "/" ++ file.path) env.stdout))
                    |> Task.sequence
                    |> Task.map (\_ -> [])

    else
        readCache f.cache
            |> Task.andThen
                (\before ->
                    let
                        ( parsed, result ) =
                            Generate.generate f.options before sources
                    in
                    writeCache f.cache before parsed
                        |> Task.andThen (\_ -> writeGenerated f env runtime sources result)
                )


writeGenerated : Flags -> System.Environment -> String -> List Generate.SourceFile -> Result (List String) { files : List Generate.SourceFile, warnings : List String } -> Task FileSystem.Error (List String)
writeGenerated f env runtime sources result =
    case result of
        Err problems ->
            -- Still write something the compiler can check (see
            -- Generate.placeholder), as its errors are often better.
            writeAll f.out ({ path = "Wire.elm", source = runtime } :: Generate.placeholder f.options sources)
                |> Task.map (\_ -> problems)

        Ok { files, warnings } ->
            writeAll f.out ({ path = "Wire.elm", source = runtime } :: files)
                |> Task.andThen
                    (\_ ->
                        if List.isEmpty warnings then
                            Task.succeed ()

                        else
                            Stream.logLine (String.join "\n" (List.map (\w -> "wire: WARNING: " ++ w) warnings)) env.stderr
                    )
                |> Task.map (\_ -> [])


{-| Format of the cache file: changed when Generate.Parsed's encoding or what
WireGen.Syntax makes of a module does (the Makefile also deletes the file whenever
tools/wire is rebuilt).
-}
cacheVersion : Int
cacheVersion =
    1


readCache : Maybe String -> Task FileSystem.Error Generate.Parsed
readCache maybePath =
    case maybePath of
        Just path ->
            FileSystem.readFile (Path.fromPosixString path)
                |> Task.map (\bytes -> Bytes.Decode.decode cacheDecoder bytes |> Maybe.withDefault Dict.empty)
                |> Task.onError (\_ -> Task.succeed Dict.empty)

        Nothing ->
            Task.succeed Dict.empty


{-| Written only when it changed.
-}
writeCache : Maybe String -> Generate.Parsed -> Generate.Parsed -> Task FileSystem.Error ()
writeCache maybePath before parsed =
    case maybePath of
        Just path ->
            if Dict.keys before == Dict.keys parsed && List.all identity (List.map2 (\( a, _ ) ( b, _ ) -> a == b) (Dict.values before) (Dict.values parsed)) then
                Task.succeed ()

            else
                FileSystem.writeFile (Bytes.Encode.encode (encodeCache parsed)) (Path.fromPosixString path)
                    |> Task.map (\_ -> ())

        Nothing ->
            Task.succeed ()


encodeCache : Generate.Parsed -> Bytes.Encode.Encoder
encodeCache parsed =
    let
        string s =
            Bytes.Encode.sequence [ Bytes.Encode.unsignedInt32 Bytes.BE (Bytes.Encode.getStringWidth s), Bytes.Encode.string s ]
    in
    Bytes.Encode.sequence
        (Bytes.Encode.unsignedInt32 Bytes.BE cacheVersion
            :: Bytes.Encode.unsignedInt32 Bytes.BE (Dict.size parsed)
            :: List.map (\( key, ( text, file ) ) -> Bytes.Encode.sequence [ string key, string text, Syntax.encode file ]) (Dict.toList parsed)
        )


cacheDecoder : Bytes.Decode.Decoder Generate.Parsed
cacheDecoder =
    let
        string =
            Bytes.Decode.unsignedInt32 Bytes.BE |> Bytes.Decode.andThen Bytes.Decode.string

        entry =
            Bytes.Decode.map3 (\key text file -> ( key, ( text, file ) )) string string Syntax.decoder
    in
    Bytes.Decode.unsignedInt32 Bytes.BE
        |> Bytes.Decode.andThen
            (\version ->
                if version /= cacheVersion then
                    Bytes.Decode.fail

                else
                    Bytes.Decode.unsignedInt32 Bytes.BE
                        |> Bytes.Decode.andThen
                            (\count ->
                                Bytes.Decode.loop ( count, [] )
                                    (\( left, acc ) ->
                                        if left <= 0 then
                                            Bytes.Decode.succeed (Bytes.Decode.Done (Dict.fromList acc))

                                        else
                                            Bytes.Decode.map (\e -> Bytes.Decode.Loop ( left - 1, e :: acc )) entry
                                    )
                            )
            )


flags : List String -> Result String Flags
flags args =
    let
        pairs list acc =
            case list of
                key :: value :: rest ->
                    if String.startsWith "--" key then
                        pairs rest (Dict.insert (String.dropLeft 2 key) value acc)

                    else
                        Err ("unexpected " ++ key)

                [ key ] ->
                    Err ("no value after " ++ key)

                [] ->
                    Ok acc

        need d name =
            Dict.get name d |> Result.fromMaybe ("--" ++ name ++ " is missing")
    in
    pairs args Dict.empty
        |> Result.andThen
            (\d ->
                Result.map4 (\src out runtime entry -> ( src, out, ( runtime, entry ) ))
                    (need d "src")
                    (need d "out")
                    (need d "runtime")
                    (need d "entry")
                    |> Result.andThen
                        (\( src, out, ( runtime, entry ) ) ->
                            Result.map3
                                (\config model msg ->
                                    { src = src
                                    , out = out
                                    , runtime = runtime
                                    , options = { entry = entry, config = config, model = model, msg = msg, draft = Dict.get "draft" d == Just "yes", assets = Set.empty, assetKeys = Dict.empty }
                                    , freeze = Dict.get "freeze" d == Just "yes"
                                    , version = Dict.get "version" d |> Maybe.andThen String.toInt
                                    , freezeLocal = Dict.get "freeze-local" d
                                    , cache = Dict.get "cache" d
                                    , assets = Dict.get "assets" d
                                    , assetKeys = Dict.get "asset-keys" d
                                    }
                                )
                                (need d "config")
                                (need d "model")
                                (need d "msg")
                        )
            )


{-| Says what's wrong, and fails. (Not with System.setExitCode: eco 0.2's native
backend crashes compiling this program when it is used.)
-}
fail : System.Environment -> List String -> Task () ()
fail env problems =
    Stream.logLine (String.join "\n" (List.map (\p -> "wire: " ++ p) problems)) env.stderr
        |> Task.andThen (\_ -> Task.fail ())


{-| The .elm files under a directory, as paths relative to it.
-}
elmFiles : String -> String -> Task FileSystem.Error (List String)
elmFiles root dir =
    FileSystem.listDirectory (Path.fromPosixString (join root dir))
        |> Task.andThen
            (\entries ->
                entries
                    |> List.map
                        (\entry ->
                            let
                                name =
                                    Path.filenameWithExtension entry.path

                                relative =
                                    join dir name
                            in
                            case entry.entityType of
                                FileSystem.Directory ->
                                    elmFiles root relative

                                _ ->
                                    Task.succeed
                                        (if String.endsWith ".elm" name then
                                            [ relative ]

                                         else
                                            []
                                        )
                        )
                    |> Task.sequence
                    |> Task.map (List.concat >> List.sort)
            )


join : String -> String -> String
join a b =
    if a == "" then
        b

    else if b == "" then
        a

    else
        a ++ "/" ++ b


readText : String -> Task FileSystem.Error String
readText path =
    FileSystem.readFile (Path.fromPosixString path)
        |> Task.map (\bytes -> Bytes.Decode.decode (Bytes.Decode.string (Bytes.width bytes)) bytes |> Maybe.withDefault "")


writeAll : String -> List Generate.SourceFile -> Task FileSystem.Error ()
writeAll out files =
    let
        wanted =
            Set.fromList (List.map .path files)
    in
    FileSystem.makeDirectory { recursive = True } (Path.fromPosixString out)
        |> Task.andThen (\_ -> files |> List.map (writeIfChanged out) |> Task.sequence)
        |> Task.andThen (\_ -> elmFiles out "")
        |> Task.andThen
            (\existing ->
                existing
                    |> List.filter (\p -> not (Set.member p wanted))
                    |> List.map (\p -> FileSystem.remove { recursive = False } (Path.fromPosixString (out ++ "/" ++ p)))
                    |> Task.sequence
            )
        |> Task.map (\_ -> ())


writeIfChanged : String -> Generate.SourceFile -> Task FileSystem.Error ()
writeIfChanged out file =
    let
        path =
            out ++ "/" ++ file.path

        dir =
            String.split "/" path |> List.reverse |> List.drop 1 |> List.reverse |> String.join "/"

        bytes : Bytes
        bytes =
            Bytes.Encode.encode (Bytes.Encode.string file.source)
    in
    readText path
        |> Task.map Just
        |> Task.onError (\_ -> Task.succeed Nothing)
        |> Task.andThen
            (\existing ->
                if existing == Just file.source then
                    Task.succeed ()

                else
                    FileSystem.makeDirectory { recursive = True } (Path.fromPosixString dir)
                        |> Task.andThen (\_ -> FileSystem.writeFile bytes (Path.fromPosixString path))
                        |> Task.map (\_ -> ())
            )
