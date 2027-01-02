module WireFuzzTest exposing (suite)

{-| Random saved Models of every version (build/wire/src/WireFuzz.elm, which tools/wire
writes from the types): each version's decoder and encoder give back the bytes they were
given, a Model of each frozen version migrates to the newest version's, and a
migration that only adds to the types keeps everything. tools/wire/test has
the same test, on its own program.
-}

import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import ElmOs
import Expect
import Migrations
import Test exposing (Test)
import WireFuzz


suite : Test
suite =
    Test.describe "saved Models" (List.concatMap (\v -> versionTests v ++ keepsData v) WireFuzz.versions)


{-| The newest frozen version: a draft build (types changed, no migration yet) can't
read the Models before it, so the migrations are checked up to that version's types,
and on to this build's only when they are the same.
-}
newest : Maybe WireFuzz.Version
newest =
    WireFuzz.versions
        |> List.filterMap (\v -> Maybe.map (\k -> ( k, v )) v.version)
        |> List.sortBy Tuple.first
        |> List.reverse
        |> List.head
        |> Maybe.map Tuple.second


versionTests : WireFuzz.Version -> List Test
versionTests v =
    let
        name =
            case v.version of
                Just k ->
                    "version " ++ String.fromInt k

                Nothing ->
                    "this build"

        roundTrip =
            Test.fuzzWith { runs = 20, distribution = Test.noDistribution }
                v.model
                (name ++ "'s Model reads back as the bytes it was read from")
                (\encoder ->
                    let
                        bytes =
                            Bytes.Encode.encode encoder
                    in
                    v.roundTrip bytes |> Maybe.map byteList |> Expect.equal (Just (byteList bytes))
                )
    in
    case ( v.version, Maybe.andThen .version newest, newest ) of
        ( Just k, Just last, Just lastVersion ) ->
            if k < last then
                [ roundTrip
                , Test.fuzzWith { runs = 20, distribution = Test.noDistribution }
                    v.model
                    (name
                        ++ "'s Model migrates to version "
                        ++ String.fromInt last
                        ++ "'s"
                        ++ (if ElmOs.codecs.version == last then
                                " (this build's)"

                            else
                                ""
                           )
                    )
                    (\encoder ->
                        migrateFrom k last (Bytes.Encode.encode encoder)
                            |> Maybe.andThen
                                (\bytes ->
                                    if ElmOs.codecs.version == last then
                                        Bytes.Decode.decode ElmOs.codecs.modelDecoder bytes |> Maybe.map (\_ -> ())

                                    else
                                        lastVersion.roundTrip bytes |> Maybe.map (\_ -> ())
                                )
                            |> Expect.equal (Just ())
                    )
                ]

            else
                [ roundTrip ]

        _ ->
            [ roundTrip ]


{-| A migration to a version that only adds to the types (`project` brings it back)
must keep everything it was given.
-}
keepsData : WireFuzz.Version -> List Test
keepsData v =
    case ( v.version, v.project ) of
        ( Just k, Just project ) ->
            [ Test.fuzzWith { runs = 20, distribution = Test.noDistribution }
                v.model
                ("version " ++ String.fromInt k ++ "'s migration only adds, so it keeps everything")
                (\encoder ->
                    let
                        bytes =
                            Bytes.Encode.encode encoder
                    in
                    Migrations.migrate k bytes
                        |> Maybe.andThen project
                        |> Maybe.map byteList
                        |> Expect.equal (Just (byteList bytes))
                )
            ]

        _ ->
            []


{-| One version at a time. The migration program (Snapshot.migrate) does the steps in between without
encoding what they give.
-}
migrateFrom : Int -> Int -> Bytes -> Maybe Bytes
migrateFrom version last model =
    if version >= last then
        Just model

    else
        Migrations.migrate version model |> Maybe.andThen (migrateFrom (version + 1) last)


byteList : Bytes -> List Int
byteList bytes =
    Bytes.Decode.decode (Bytes.Decode.loop ( Bytes.width bytes, [] ) byteStep) bytes |> Maybe.withDefault []


byteStep : ( Int, List Int ) -> Bytes.Decode.Decoder (Bytes.Decode.Step ( Int, List Int ) (List Int))
byteStep ( left, acc ) =
    if left <= 0 then
        Bytes.Decode.succeed (Bytes.Decode.Done (List.reverse acc))

    else
        Bytes.Decode.map (\b -> Bytes.Decode.Loop ( left - 1, b :: acc )) Bytes.Decode.unsignedInt8
