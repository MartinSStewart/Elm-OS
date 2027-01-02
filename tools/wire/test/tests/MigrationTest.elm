module MigrationTest exposing (suite)

{-| A Model saved by version 1 of the fixture's types (tools/wire/test/src/Evergreen)
is read by the current build through the migration to version 2.
-}

import Array
import Bytes exposing (Bytes)
import Bytes.Encode as BE
import Dict
import ElmOs
import Evergreen.V1.Sub.Things
import Evergreen.V1.WireApp
import Evergreen.V2.WireApp
import Expect
import Json.Encode as E
import LargeData
import Migrations
import Persist
import Quantity
import SeqDict
import SeqSet
import Set
import Snapshot
import Test exposing (Test, describe, test)
import Time
import Wire
import WireApp


v1Sample : Evergreen.V1.WireApp.Model
v1Sample =
    { int = 5
    , float = 1.5
    , string = "s"
    , bool = True
    , char = 'c'
    , unit = ()
    , pair = ( 1, "one" )
    , triple = ( False, 2, 'z' )
    , list = [ Just 1 ]
    , nested = Nothing
    , array = Array.fromList [ "a" ]
    , set = Set.fromList [ 1 ]
    , dict = Dict.empty
    , result = Ok 3
    , quantity = Quantity.unsafe 2.5
    , time = Time.millisToPosix 0
    , json = E.null
    , record = { a = 1, inner = { b = "b" } }
    , tree = Evergreen.V1.Sub.Things.Node 1 [ Evergreen.V1.Sub.Things.Leaf ]
    , opaque =
        Evergreen.V1.Sub.Things.Opaque
            7
            { value = 7, extra = Nothing }
            (Evergreen.V1.Sub.Things.Chain { value = 7, next = Nothing })
    , box = { value = "b", extra = Nothing }
    , labelled = ( Quantity.unsafe 1, Quantity.unsafe 2 )
    , removed = 9
    , kind = Evergreen.V1.WireApp.Gamma "abc"
    , kinds = [ Evergreen.V1.WireApp.Alpha, Evergreen.V1.WireApp.Gamma "x" ]
    , kindDict = Dict.fromList [ ( "a", Just (Evergreen.V1.WireApp.Beta 4) ), ( "b", Nothing ) ]
    , seqSet = SeqSet.fromList [ 2, 1 ]
    , seqDict = SeqDict.empty
    , kindSeqDict = SeqDict.fromList [ ( "z", Just (Evergreen.V1.WireApp.Gamma "y") ), ( "a", Nothing ) ]
    , kindData = [ LargeData.set (Evergreen.V1.WireApp.Gamma "four"), LargeData.set Evergreen.V1.WireApp.Alpha ]
    }


{-| A snapshot as a build of version 1 would have written it.
-}
v1Snapshot : Maybe Bytes
v1Snapshot =
    v1SnapshotWith v1NamedHash []


{-| A snapshot of version 1 with the hash of its shape `modelHash`, and then `more`
(a newer build writes its structure's hash).
-}
v1SnapshotWith : String -> List BE.Encoder -> Maybe Bytes
v1SnapshotWith modelHash more =
    Just
        (Wire.toBytes
            (BE.sequence
                ([ Wire.encodeString "elmos-persist-7"
                 , Wire.encodeSnapshotInt 1
                 , Wire.encodeString modelHash
                 , Wire.encodeSnapshotInt 4
                 , Wire.encodeBytes (Wire.toBytes (Evergreen.V1.WireApp.w3_encode_Model v1Sample))
                 , Wire.encodeList Wire.encodeString []
                 ]
                    ++ more
                )
            )
        )


{-| A snapshot that says it is of version `version`, with these Model bytes.
-}
snapshotWith : Int -> Bytes -> List BE.Encoder -> Maybe Bytes
snapshotWith version model more =
    Just
        (Wire.toBytes
            (BE.sequence
                ([ Wire.encodeString "elmos-persist-7"
                 , Wire.encodeSnapshotInt version
                 , Wire.encodeString "00000000"
                 , Wire.encodeSnapshotInt 4
                 , Wire.encodeBytes model
                 , Wire.encodeList Wire.encodeString []
                 ]
                    ++ more
                )
            )
        )


v1Shape : String
v1Shape =
    Maybe.withDefault "" (Migrations.versionShape 1)


{-| The hash of version 1's structure: its types without their names.
-}
v1StructureHash : String
v1StructureHash =
    String.lines v1Shape |> List.filter (String.startsWith "structure;") |> List.map Snapshot.hash |> String.concat


{-| The hash of version 1's shape with the types' names, which a snapshot without a structure's hash has.
-}
v1NamedHash : String
v1NamedHash =
    String.lines v1Shape |> List.filter (String.startsWith "root=") |> List.map Snapshot.hash |> String.concat


{-| The snapshot as the migration program gives it, which the host puts in place of it before it
starts this build, or why there is none.
-}
migrated : Bytes -> Result String Bytes
migrated snapshot =
    Snapshot.migrate
        { from = v1Shape, to = ElmOs.codecs.modelShape, version = 2, model = Migrations.migrate 1 }
        snapshot
        |> Result.map
            (\{ before, model, after } ->
                Wire.toBytes (BE.sequence [ BE.bytes before, BE.bytes model, BE.bytes after ])
            )


{-| What this build makes of a snapshot of version 1, once the migration program has run on it.
-}
restoreMigrated : Maybe Bytes -> Persist.Restored WireApp.Model
restoreMigrated snapshot =
    Persist.restore WireApp.config ElmOs.codecs (snapshot |> Maybe.andThen (migrated >> Result.toMaybe))


text : String -> Bytes
text string =
    BE.encode (BE.string string)


suite : Test
suite =
    describe "migrations"
        [ test "the newest version is 2" (\_ -> ElmOs.codecs.version |> Expect.equal 2)
        , test
            "version 2's shape is the current one"
            (\_ -> Migrations.versionShape 2 |> Expect.equal (Just ElmOs.codecs.modelShape))
        , test "a version 1 Model migrates"
            (\_ ->
                case
                    Migrations.migrate 1 (Wire.toBytes (Evergreen.V1.WireApp.w3_encode_Model v1Sample))
                        |> Maybe.andThen (Wire.fromBytes ElmOs.codecs.modelDecoder)
                of
                    Just m ->
                        Expect.all
                            [ \_ ->
                                ( ( m.int, m.order, m.kind )
                                , ( m.kinds, Dict.toList m.kindDict, Quantity.unwrap m.quantity )
                                )
                                    |> Expect.equal
                                        ( ( 5, GT, WireApp.Beta 3 )
                                        , ( [ WireApp.Alpha, WireApp.Beta 1 ]
                                          , [ ( "a", Just (WireApp.Beta 4) ), ( "b", Nothing ) ]
                                          , 2.5
                                          )
                                        )
                            , \_ ->
                                ( SeqSet.toList m.seqSet, SeqDict.toList m.kindSeqDict )
                                    |> Expect.equal ( [ 2, 1 ], [ ( "z", Just (WireApp.Beta 1) ), ( "a", Nothing ) ] )
                            ]
                            ()

                    _ ->
                        Expect.fail "didn't migrate"
            )
        , test "a version 1 LargeData is migrated when it is first read, from its version 1 file"
            (\_ ->
                let
                    v2 =
                        Migrations.migrate 1 (Wire.toBytes (Evergreen.V1.WireApp.w3_encode_Model v1Sample))
                in
                Expect.all
                    [ \_ ->
                        v2
                            |> Maybe.andThen (Wire.fromBytes ElmOs.codecs.modelDecoder)
                            |> Maybe.map (.kindData >> List.map LargeData.get)
                            |> Expect.equal (Just [ WireApp.Beta 4, WireApp.Alpha ])

                    -- Version 2's Model names the file version 1 wrote: nothing was read
                    -- or written again by the migration.
                    , \_ ->
                        v2
                            |> Maybe.andThen (Wire.fromBytes Evergreen.V2.WireApp.w3_decode_Model)
                            |> Maybe.map (.kindData >> List.length)
                            |> Expect.equal (Just 2)
                    ]
                    ()
            )
        , test "the migration program makes a version 1 snapshot one of this build's"
            (\_ ->
                let
                    restored =
                        restoreMigrated v1Snapshot
                in
                Expect.all
                    [ \r -> r.model.kind |> Expect.equal (WireApp.Beta 3)

                    -- The host's log carries on from the snapshot's place in it.
                    , \r -> r.seq |> Expect.equal (Just 4)
                    , \r -> r.unreadable |> Expect.equal Nothing
                    , \r -> r.notes |> Expect.equal []
                    ]
                    restored
            )
        , test "without the migration program, a version 1 snapshot is kept and the Model starts afresh"
            (\_ ->
                Persist.restore WireApp.config ElmOs.codecs v1Snapshot
                    |> (\r -> ( r.unreadable, r.seq ))
                    |> Expect.equal ( v1Snapshot, Nothing )
            )
        , test "a snapshot with its structure's hash is read by that, whatever its types are called"
            (\_ ->
                restoreMigrated (v1SnapshotWith "00000000" [ Wire.encodeString v1StructureHash ])
                    |> (\r -> ( r.model.kind, r.unreadable ))
                    |> Expect.equal ( WireApp.Beta 3, Nothing )
            )
        , test "a snapshot of another structure isn't migrated, even with the same names"
            (\_ ->
                v1SnapshotWith v1NamedHash [ Wire.encodeString "00000000" ]
                    |> Maybe.map migrated
                    |> Expect.equal (Just (Err "the saved data isn't of the types this migrates from"))
            )
        , test "version 1's shape has a structure" (\_ -> v1StructureHash |> String.isEmpty |> Expect.equal False)
        , test "a draft build reads the newest version's snapshot as it is"
            (\_ ->
                let
                    codecs =
                        ElmOs.codecs

                    sample =
                        WireApp.sample
                in
                Persist.restore
                    WireApp.config
                    { codecs | draftOf = Just "structure;before" }
                    (snapshotWith
                        2
                        (Wire.toBytes (WireApp.w3_encode_Model { sample | int = 42 }))
                        [ Wire.encodeString (Snapshot.hash "structure;before") ]
                    )
                    |> (\r -> ( r.model.int, r.unreadable ))
                    |> Expect.equal ( 42, Nothing )
            )
        , test "a snapshot of this build's very types is read as it is, whatever version it says"
            (\_ ->
                let
                    structureHash =
                        String.lines ElmOs.codecs.modelShape
                            |> List.filter (String.startsWith "structure;")
                            |> List.map Snapshot.hash
                            |> String.concat

                    sample =
                        WireApp.sample
                in
                Persist.restore
                    WireApp.config
                    ElmOs.codecs
                    (snapshotWith
                        7
                        (Wire.toBytes (WireApp.w3_encode_Model { sample | int = 43 }))
                        [ Wire.encodeString structureHash ]
                    )
                    |> (\r -> ( r.model.int, r.unreadable ))
                    |> Expect.equal ( 43, Nothing )
            )
        , test "a snapshot in an older format is kept, and the Model starts afresh"
            (\_ ->
                let
                    old =
                        text "[\"0123abcd\",3,[]]"

                    restored =
                        Persist.restore WireApp.config ElmOs.codecs (Just old)
                in
                ( restored.unreadable, restored.seq ) |> Expect.equal ( Just old, Nothing )
            )
        , test "a snapshot from a newer version is kept, and the Model starts afresh"
            (\_ ->
                let
                    newer =
                        Wire.toBytes
                            (BE.sequence
                                [ Wire.encodeString "elmos-persist-7"
                                , Wire.encodeSnapshotInt 3
                                , Wire.encodeString "00000000"
                                , Wire.encodeSnapshotInt 0
                                , Wire.encodeBytes (text "")
                                , Wire.encodeList Wire.encodeString []
                                ]
                            )
                in
                (Persist.restore WireApp.config ElmOs.codecs (Just newer)).notes
                    |> Expect.equal
                        [ "the snapshot's Model (version 3) isn't of this build's types, and it should have been migrated before this build started; starting afresh, and keeping it as snapshot-unreadable" ]
            )
        ]
