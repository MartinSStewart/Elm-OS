module Snapshot exposing
    ( Saved
    , after
    , answer
    , before
    , crc32
    , decode
    , hash
    , migrate
    , sameTypes
    )

{-| What a saved Model looks like on the disk: what is around the Model's own bytes, and how
to tell which types they are of.

The program writes and reads these (Persist.elm), and so does the migration program, which
turns a snapshot of older types into one of a newer build's: tools/wire writes it
(`--migration-from`), with only the migrations it needs, and the host compiles it and runs it
before that build starts (host/common/src/migration.rs). So this module imports only Wire, and
the migration program is made of it, Wire and the frozen versions (Evergreen).

-}

import Array exposing (Array)
import Bitwise
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Wire


{-| Changes whenever this file's format does. Since elmos-persist-6 a snapshot is
Wire3 (Wire.elm): earlier ones were JSON, and can't be read. Since elmos-persist-7 its
Ints past 32 bits are 64-bit integers rather than Lamdera's floats
(Wire.encodeSnapshotInt).
-}
format : String
format =
    "elmos-persist-7"


hash : String -> String
hash shape =
    hex8 (crc32 (Bytes.Encode.encode (Bytes.Encode.string shape)))


{-| The shape with the types' names in a shape from tools/wire (`Persist.Codecs`,
the migration program). tools/wire gives two lines, its structure and then that, and gave
only that before structures.
-}
namedShape : String -> String
namedShape shape =
    String.lines shape |> List.filter (String.startsWith "root=") |> List.head |> Maybe.withDefault shape


{-| The structure in a shape from tools/wire, if it has one: the Model's types without
their names (tools/wire's `rootStructure`), so a type moved to another module keeps it.
-}
structureShape : String -> Maybe String
structureShape shape =
    String.lines shape |> List.filter (String.startsWith "structure;") |> List.head


{-| Whether a snapshot's Model is of the types `shape` describes, so its bytes read as
them: the same structure, or for a snapshot with no structure hash, the same shape.
The same shape means the same structure too, but not the other way: moving a type to
another module changes the shape only.
-}
sameTypes : String -> Saved -> Bool
sameTypes shape snapshot =
    case ( structureShape shape, snapshot.structureHash ) of
        ( Just structure, Just savedStructure ) ->
            hash structure == savedStructure

        _ ->
            hash (namedShape shape) == snapshot.modelHash


{-| What comes before the Model's bytes: those of a Model of `width` bytes, of version
`version` and the types `shape` describes, which has the logged messages up to `seq`.
-}
before : { version : Int, shape : String, seq : Int, width : Int } -> Bytes
before { version, shape, seq, width } =
    Wire.toBytes
        (Bytes.Encode.sequence
            [ Wire.encodeString format
            , Wire.encodeSnapshotInt version
            , Wire.encodeString (hash shape)
            , Wire.encodeSnapshotInt seq
            , Wire.encodeInt width
            ]
        )


{-| What comes after the Model's bytes: the ids of the HTTP requests not yet answered, and the
hash of its structure (the host reads that too: the last 8 bytes).
-}
after : { shape : String, pending : List String } -> Bytes
after { shape, pending } =
    Wire.toBytes
        (Bytes.Encode.sequence
            [ Wire.encodeList Wire.encodeString pending
            , Wire.encodeString (structureShape shape |> Maybe.map hash |> Maybe.withDefault "")
            ]
        )


{-| What the migration program does: a snapshot of the types `from` as a build of the types `to` would have
written it, in three parts, or why there is none. `model` migrates the Model's bytes.
-}
migrate :
    { from : String, to : String, version : Int, model : Bytes -> Maybe Bytes }
    -> Bytes
    -> Result String { before : Bytes, model : Bytes, after : Bytes }
migrate { from, to, version, model } data =
    case decode data of
        Nothing ->
            Err "the saved data isn't in a format this can read"

        Just saved ->
            if sameTypes from saved then
                case model saved.model of
                    Just new ->
                        Ok
                            { before =
                                before
                                    { version = version, shape = to, seq = saved.seq, width = Bytes.width new }
                            , model = new
                            , after = after { shape = to, pending = saved.pending }
                            }

                    Nothing ->
                        Err "the saved data couldn't be read as the types it says it is of"

            else
                Err "the saved data isn't of the types this migrates from"


{-| What `migrate` gives, for the host (host/common/src/migration.rs): a 1 and the snapshot after the names of
the LargeData files it needs (as Wire.afterSnapshot gives them, and their length), or a 0 and why there is none.
-}
answer : Result String { before : Bytes, model : Bytes, after : Bytes } -> Bytes
answer result =
    Bytes.Encode.encode
        (Bytes.Encode.sequence
            (case result of
                Ok parts ->
                    let
                        large : Bytes
                        large =
                            Wire.afterSnapshot parts.before [ Wire.refsIn parts.model ]
                    in
                    [ Bytes.Encode.unsignedInt8 1
                    , Bytes.Encode.unsignedInt32 Bytes.BE (Bytes.width large)
                    , Bytes.Encode.bytes large
                    , Bytes.Encode.bytes parts.before
                    , Bytes.Encode.bytes parts.model
                    , Bytes.Encode.bytes parts.after
                    ]

                Err problem ->
                    [ Bytes.Encode.unsignedInt8 0, Bytes.Encode.string problem ]
            )
        )


type alias Saved =
    { version : Int, modelHash : String, seq : Int, model : Bytes, pending : List String, structureHash : Maybe String }


{-| This format only: earlier ones (JSON) can't be read.
-}
decode : Bytes -> Maybe Saved
decode data =
    case Bytes.Decode.decode (decodeSaved True) data of
        Just saved ->
            Just saved

        Nothing ->
            Bytes.Decode.decode (decodeSaved False) data


{-| With its structure hash, or without when it has none (`withStructure` False).
-}
decodeSaved : Bool -> Bytes.Decode.Decoder Saved
decodeSaved withStructure =
    Wire.decodeString
        |> Bytes.Decode.andThen
            (\savedFormat ->
                if savedFormat == format then
                    Bytes.Decode.map5
                        (\version modelHash seq model pending -> Saved version modelHash seq model pending Nothing)
                        Wire.decodeSnapshotInt
                        Wire.decodeString
                        Wire.decodeSnapshotInt
                        Wire.decodeBytes
                        (Wire.decodeList Wire.decodeString)
                        |> Bytes.Decode.andThen
                            (\base ->
                                if withStructure then
                                    Wire.decodeString
                                        |> Bytes.Decode.map
                                            (\structureHash ->
                                                { base
                                                    | structureHash =
                                                        if structureHash == "" then
                                                            Nothing

                                                        else
                                                            Just structureHash
                                                }
                                            )

                                else
                                    Bytes.Decode.succeed base
                            )

                else
                    Bytes.Decode.fail
            )


hex8 : Int -> String
hex8 n =
    String.fromList
        (List.map
            (\shift -> hexDigit (Bitwise.and 15 (Bitwise.shiftRightZfBy shift n)))
            [ 28, 24, 20, 16, 12, 8, 4, 0 ]
        )


hexDigit : Int -> Char
hexDigit d =
    if d < 10 then
        Char.fromCode (48 + d)

    else
        Char.fromCode (87 + d)



-- CRC-32


{-| The CRC-32 (as zlib and PNG use) of the bytes, from 0 to 2^32 - 1.
-}
crc32 : Bytes -> Int
crc32 data =
    Bytes.Decode.decode (Bytes.Decode.loop ( Bytes.width data, 0xFFFFFFFF ) crcStep) data
        |> Maybe.withDefault 0
        |> Bitwise.xor 0xFFFFFFFF
        |> Bitwise.shiftRightZfBy 0


crcStep : ( Int, Int ) -> Bytes.Decode.Decoder (Bytes.Decode.Step ( Int, Int ) Int)
crcStep ( left, crc ) =
    if left >= 4 then
        Bytes.Decode.map
            (\word ->
                Bytes.Decode.Loop
                    ( left - 4
                    , crc
                        |> crcByte (Bitwise.and 0xFF (Bitwise.shiftRightZfBy 24 word))
                        |> crcByte (Bitwise.and 0xFF (Bitwise.shiftRightZfBy 16 word))
                        |> crcByte (Bitwise.and 0xFF (Bitwise.shiftRightZfBy 8 word))
                        |> crcByte (Bitwise.and 0xFF word)
                    )
            )
            (Bytes.Decode.unsignedInt32 Bytes.BE)

    else if left > 0 then
        Bytes.Decode.map (\byte -> Bytes.Decode.Loop ( left - 1, crcByte byte crc )) Bytes.Decode.unsignedInt8

    else
        Bytes.Decode.succeed (Bytes.Decode.Done crc)


crcByte : Int -> Int -> Int
crcByte byte crc =
    let
        entry =
            Array.get (Bitwise.and 0xFF (Bitwise.xor crc byte)) crcTable |> Maybe.withDefault 0
    in
    Bitwise.xor entry (Bitwise.shiftRightZfBy 8 crc) |> Bitwise.shiftRightZfBy 0


crcTable : Array Int
crcTable =
    Array.initialize 256
        (\n ->
            List.foldl
                (\_ c ->
                    if Bitwise.and c 1 == 1 then
                        Bitwise.xor 0xEDB88320 (Bitwise.shiftRightZfBy 1 c) |> Bitwise.shiftRightZfBy 0

                    else
                        Bitwise.shiftRightZfBy 1 c
                )
                n
                (List.range 1 8)
        )
