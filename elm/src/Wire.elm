module Wire exposing
    ( Decoder
    , Value
    , afterSnapshot
    , asset
    , assetAsSaved
    , decodeArray
    , decodeBool
    , decodeBytes
    , decodeChar
    , decodeCustom
    , decodeDate
    , decodeDict
    , decodeFloat
    , decodeInt
    , decodeInterner
    , decodeJson
    , decodeKv
    , decodeLargeCustom
    , decodeLargeData
    , decodeList
    , decodeMaybe
    , decodeOrder
    , decodePosix
    , decodeQuantity
    , decodeResult
    , decodeSeqDict
    , decodeSeqSet
    , decodeSet
    , decodeSnapshotDate
    , decodeSnapshotInt
    , decodeSnapshotPosix
    , decodeString
    , decodeTuple2
    , decodeTuple3
    , decodeUnit
    , encodeArray
    , encodeBool
    , encodeBytes
    , encodeChar
    , encodeCustom
    , encodeDate
    , encodeDict
    , encodeFloat
    , encodeInt
    , encodeInterner
    , encodeJson
    , encodeKv
    , encodeLargeCustom
    , encodeLargeData
    , encodeList
    , encodeMaybe
    , encodeOrder
    , encodePosix
    , encodeQuantity
    , encodeRecord
    , encodeResult
    , encodeSeqDict
    , encodeSeqSet
    , encodeSet
    , encodeSnapshotDate
    , encodeSnapshotInt
    , encodeSnapshotPosix
    , encodeString
    , encodeTuple2
    , encodeTuple3
    , encodeUnit
    , evict
    , fail
    , fromBytes
    , kvEntries
    , lazy
    , map1
    , map2
    , map3
    , map4
    , map5
    , refsIn
    , storeBytes
    , storedBytes
    , succeed
    , toBytes
    )

{-| What the encoders and decoders that tools/wire writes are made of. tools/wire
copies this module next to the code it writes.

The format is Lamdera's Wire3, byte for byte, so that these codecs can talk to a
Lamdera app's backend (and read what its frontend writes). It's how Lamdera's
runtime (lamdera/codecs' Lamdera.Wire3, and the compiler's direct-runtime.js, a
transcription of it) writes each kind of value:

  - an Int is zigzagged (0, -1, 1, -2 ... become 0, 1, 2, 3 ...) to n, then: n up to
    215 is one byte; up to 9431 two bytes, 216 + (n - 216) // 256 and (n - 216) mod
    256; then 252, 253 or 254 and n in 2, 3 or 4 bytes, big-endian; past 2^32, 255
    and the Int as a little-endian 64-bit float
  - a Float is 8 bytes, a little-endian 64-bit float
  - a Bool is a byte, 0 or 1; an Order a byte, 0 (LT), 1 (EQ) or 2 (GT)
  - a String is its length in UTF-8 bytes, as an Int, then those bytes; a Char is its
    code point, as an Int
  - Bytes are their length, as an Int, then themselves
  - a List, an Array, a Set (ascending) and a SeqSet (in insertion order) are their
    length, as an Int, then each item; a Dict, a SeqDict and a Kv (in no particular
    order) the same, with each key and then its value; an Interner the same as a List
    of its values in id order, which interning them again in that order gives the
    same ids
  - Maybe is a byte, 0 for Nothing or 1 and the value; Result is 0 and the Ok value,
    or 1 and the Err value
  - a tuple is its items one after the other, and () is nothing
  - a record is its fields' values one after the other, in the order of the fields'
    names (sorted as Elm compares Strings), not the order the type lists them in
  - any other custom type is a byte, the variant's number counting from 0 in the
    order of the variants' names (sorted the same way), then its arguments in order.
    So a Quantity (`Quantity number`) is 0 and its number, and a Date (`RD Int`) is
    0 and its Rata Die
  - Time.Posix is its milliseconds, as an Int

Snapshots (Persist.elm) differ in two ways. The number of a variant is two bytes, big-endian, in a type with more
than 256 of them (`encodeLargeCustom`). And an Int past 32 bits is 255 and the Int as
a big-endian 64-bit integer (`encodeSnapshotInt`), since eco's Ints are 64-bit and a
float would round those past 2^53. Every other Int is written the same either way.
tools/wire writes snapshot codecs (`w3_encode_T`) for the Model's types, and Lamdera
ones (`w3l_encode_T`) for WireCodecs'.

Nothing says which type or field a value is, so data must only be read with the
codecs of the types it was written with (see `shape` in elm/src/WireGen/Generate.elm).

A JSON value (Json.Encode.Value), which Lamdera can't send, is written here as its
JSON text, as a String.


## What apps can't use

This is also the only module that can use the functions of packages that defeat an opaque type:
`Kv.foldUnordered`, and those of LargeData that aren't for keeping a value and reading it back. So
only the OS's own modules can import it: tools/wire refuses to build anything else (`restricted` in
elm/src/WireGen/Generate.elm).

-}

import Array exposing (Array)
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Date exposing (Date)
import Dict exposing (Dict)
import Interned
import Json.Decode
import Json.Encode
import Kv exposing (Kv)
import LargeData exposing (LargeData)
import Quantity exposing (Quantity)
import SeqDict exposing (SeqDict)
import SeqSet exposing (SeqSet)
import Set exposing (Set)
import Time


type alias Value =
    Bytes.Encode.Encoder


type alias Decoder a =
    Bytes.Decode.Decoder a


toBytes : Value -> Bytes
toBytes =
    Bytes.Encode.encode


fromBytes : Decoder a -> Bytes -> Maybe a
fromBytes =
    Bytes.Decode.decode



-- ENCODING


encodeInt : Int -> Value
encodeInt i =
    encodeIntWith
        (\_ -> Bytes.Encode.sequence [ Bytes.Encode.unsignedInt8 255, Bytes.Encode.float64 Bytes.LE (toFloat i) ])
        i


{-| An Int in a snapshot: as `encodeInt`, apart from one past 32 bits, which is 255
and the Int as a big-endian 64-bit integer, high half first.
-}
encodeSnapshotInt : Int -> Value
encodeSnapshotInt i =
    encodeIntWith
        (\_ ->
            Bytes.Encode.sequence
                [ Bytes.Encode.unsignedInt8 255
                , Bytes.Encode.signedInt32 Bytes.BE (intDiv (i - modBy 4294967296 i) 4294967296)
                , Bytes.Encode.unsignedInt32 Bytes.BE (modBy 4294967296 i)
                ]
        )
        i


{-| Lamdera's Int, with `big` for one whose zigzagged value takes more than 32 bits.
-}
encodeIntWith : (() -> Value) -> Int -> Value
encodeIntWith big i =
    let
        n : Int
        n =
            if i < 0 then
                -2 * i - 1

            else
                2 * i
    in
    -- Tested on i rather than n, which overflows for an i past 62 bits.
    if i < -2147483648 || i >= 2147483648 then
        big ()

    else if n <= 215 then
        Bytes.Encode.unsignedInt8 n

    else if n <= 9431 then
        Bytes.Encode.sequence
            [ Bytes.Encode.unsignedInt8 (216 + (n - 216) // 256)
            , Bytes.Encode.unsignedInt8 (modBy 256 (n - 216))
            ]

    else if n < 65536 then
        Bytes.Encode.sequence [ Bytes.Encode.unsignedInt8 252, Bytes.Encode.unsignedInt16 Bytes.BE n ]

    else if n < 16777216 then
        Bytes.Encode.sequence
            [ Bytes.Encode.unsignedInt8 253
            , Bytes.Encode.unsignedInt8 (intDiv n 65536)
            , Bytes.Encode.unsignedInt16 Bytes.BE (modBy 65536 n)
            ]

    else
        Bytes.Encode.sequence
            [ Bytes.Encode.unsignedInt8 254
            , Bytes.Encode.unsignedInt8 (intDiv n 16777216)
            , Bytes.Encode.unsignedInt8 (modBy 256 (intDiv n 65536))
            , Bytes.Encode.unsignedInt16 Bytes.BE (modBy 65536 n)
            ]


encodeFloat : Float -> Value
encodeFloat =
    Bytes.Encode.float64 Bytes.LE


encodeString : String -> Value
encodeString s =
    Bytes.Encode.sequence [ encodeInt (Bytes.Encode.getStringWidth s), Bytes.Encode.string s ]


encodeBytes : Bytes -> Value
encodeBytes bytes =
    Bytes.Encode.sequence [ encodeInt (Bytes.width bytes), Bytes.Encode.bytes bytes ]


{-| A LargeData, as the key of its file (LargeData.store). `typeName` names the value's type and
`format` the format of the types whose codecs these are (tools/wire's `moduleFormat`): the key
says which format the file is in, so a later version can read it with the decoder of the types
that wrote it and the migrations since (`decodeLargeData`).
-}
encodeLargeData : String -> Int -> (a -> Value) -> Decoder a -> LargeData a -> Value
encodeLargeData typeName format enc dec data =
    encodeString (LargeData.store typeName format (\value -> Bytes.Encode.encode (enc value)) dec data)


encodeBool : Bool -> Value
encodeBool b =
    Bytes.Encode.unsignedInt8
        (if b then
            1

         else
            0
        )


encodeChar : Char -> Value
encodeChar c =
    encodeInt (Char.toCode c)


encodeOrder : Order -> Value
encodeOrder order =
    Bytes.Encode.unsignedInt8
        (case order of
            LT ->
                0

            EQ ->
                1

            GT ->
                2
        )


encodeUnit : () -> Value
encodeUnit () =
    Bytes.Encode.sequence []


encodeList : (a -> Value) -> List a -> Value
encodeList enc list =
    Bytes.Encode.sequence (encodeInt (List.length list) :: List.map enc list)


encodeArray : (a -> Value) -> Array a -> Value
encodeArray enc array =
    encodeList enc (Array.toList array)


encodeSet : (comparable -> Value) -> Set comparable -> Value
encodeSet enc set =
    encodeList enc (Set.toList set)


encodeSeqSet : (a -> Value) -> SeqSet a -> Value
encodeSeqSet enc set =
    encodeList enc (SeqSet.toList set)


encodeDict : (comparable -> Value) -> (v -> Value) -> Dict comparable v -> Value
encodeDict encKey encValue dict =
    encodeList (encodeTuple2 encKey encValue) (Dict.toList dict)


encodeSeqDict : (k -> Value) -> (v -> Value) -> SeqDict k v -> Value
encodeSeqDict encKey encValue dict =
    encodeList (encodeTuple2 encKey encValue) (SeqDict.toList dict)


{-| In the order Kv.foldUnordered visits the entries, which differs between the native and the
JavaScript build: the bytes may differ, but each decodes to the same Kv.
-}
encodeKv : (k -> Value) -> (v -> Value) -> Kv k v -> Value
encodeKv encKey encValue kv =
    encodeList (encodeTuple2 encKey encValue) (kvEntries kv)


encodeMaybe : (a -> Value) -> Maybe a -> Value
encodeMaybe enc maybe =
    case maybe of
        Nothing ->
            Bytes.Encode.unsignedInt8 0

        Just a ->
            Bytes.Encode.sequence [ Bytes.Encode.unsignedInt8 1, enc a ]


encodeResult : (e -> Value) -> (a -> Value) -> Result e a -> Value
encodeResult encError encValue result =
    case result of
        Ok a ->
            Bytes.Encode.sequence [ Bytes.Encode.unsignedInt8 0, encValue a ]

        Err e ->
            Bytes.Encode.sequence [ Bytes.Encode.unsignedInt8 1, encError e ]


encodeTuple2 : (a -> Value) -> (b -> Value) -> ( a, b ) -> Value
encodeTuple2 encA encB ( a, b ) =
    Bytes.Encode.sequence [ encA a, encB b ]


encodeTuple3 : (a -> Value) -> (b -> Value) -> (c -> Value) -> ( a, b, c ) -> Value
encodeTuple3 encA encB encC ( a, b, c ) =
    Bytes.Encode.sequence [ encA a, encB b, encC c ]


encodeQuantity : (number -> Value) -> Quantity number units -> Value
encodeQuantity enc quantity =
    Bytes.Encode.sequence [ Bytes.Encode.unsignedInt8 0, enc (Quantity.unwrap quantity) ]


encodeDate : Date -> Value
encodeDate date =
    Bytes.Encode.sequence [ Bytes.Encode.unsignedInt8 0, encodeInt (Date.toRataDie date) ]


encodePosix : Time.Posix -> Value
encodePosix time =
    encodeInt (Time.posixToMillis time)


encodeSnapshotDate : Date -> Value
encodeSnapshotDate date =
    Bytes.Encode.sequence [ Bytes.Encode.unsignedInt8 0, encodeSnapshotInt (Date.toRataDie date) ]


encodeSnapshotPosix : Time.Posix -> Value
encodeSnapshotPosix time =
    encodeSnapshotInt (Time.posixToMillis time)


encodeJson : Json.Encode.Value -> Value
encodeJson json =
    encodeString (Json.Encode.encode 0 json)


{-| The fields' values, already in the order of their names.
-}
encodeRecord : List Value -> Value
encodeRecord =
    Bytes.Encode.sequence


{-| The variant's number (in the order of the variants' names) and its arguments.
-}
encodeCustom : Int -> List Value -> Value
encodeCustom tag args =
    Bytes.Encode.sequence (Bytes.Encode.unsignedInt8 tag :: args)


{-| Of a type with more than 256 variants: the number is two bytes, big-endian. (Lamdera's Wire3 writes only the
lower byte, so it can't read those back.)
-}
encodeLargeCustom : Int -> List Value -> Value
encodeLargeCustom tag args =
    Bytes.Encode.sequence (Bytes.Encode.unsignedInt16 Bytes.BE tag :: args)



-- DECODING


decodeInt : Decoder Int
decodeInt =
    decodeIntWith
        (Bytes.Decode.float64 Bytes.LE
            |> Bytes.Decode.andThen
                (\f ->
                    if isNaN f || isInfinite f then
                        fail

                    else
                        Bytes.Decode.succeed (floor f)
                )
        )


{-| An Int in a snapshot (`encodeSnapshotInt`).
-}
decodeSnapshotInt : Decoder Int
decodeSnapshotInt =
    decodeIntWith
        (Bytes.Decode.map2 (\high low -> high * 4294967296 + low)
            (Bytes.Decode.signedInt32 Bytes.BE)
            (Bytes.Decode.unsignedInt32 Bytes.BE)
        )


decodeIntWith : Decoder Int -> Decoder Int
decodeIntWith big =
    Bytes.Decode.unsignedInt8
        |> Bytes.Decode.andThen
            (\n0 ->
                if n0 <= 215 then
                    Bytes.Decode.succeed (unzigzag n0)

                else if n0 < 252 then
                    Bytes.Decode.map (\b0 -> unzigzag ((n0 - 216) * 256 + b0 + 216)) Bytes.Decode.unsignedInt8

                else if n0 == 252 then
                    Bytes.Decode.map unzigzag (Bytes.Decode.unsignedInt16 Bytes.BE)

                else if n0 == 253 then
                    Bytes.Decode.map2
                        (\high low -> unzigzag (high * 65536 + low))
                        Bytes.Decode.unsignedInt8
                        (Bytes.Decode.unsignedInt16 Bytes.BE)

                else if n0 == 254 then
                    Bytes.Decode.map unzigzag (Bytes.Decode.unsignedInt32 Bytes.BE)

                else
                    big
            )


{-| `a // b` for a past 32 bits too: in JavaScript (elm-test, the dev runner) `//`
truncates to 32 bits. Exact while `a` is a multiple of `b` or under 2^53.
-}
intDiv : Int -> Int -> Int
intDiv a b =
    floor (toFloat a / toFloat b)


unzigzag : Int -> Int
unzigzag n =
    if modBy 2 n == 1 then
        -(intDiv (n + 1) 2)

    else
        intDiv n 2


decodeFloat : Decoder Float
decodeFloat =
    Bytes.Decode.float64 Bytes.LE


decodeString : Decoder String
decodeString =
    decodeInt |> Bytes.Decode.andThen Bytes.Decode.string


decodeBytes : Decoder Bytes
decodeBytes =
    decodeInt |> Bytes.Decode.andThen Bytes.Decode.bytes


{-| A Kv's entries, in an order that comes from the keys' hashes. It gives away what is in an opaque
key, by trying guesses in a type that looks the same; and it changes when a variant is renamed or
moved, and between the native and the JavaScript build. So it is only for what is read back as the
same Kv, or shown.
-}
kvEntries : Kv k v -> List ( k, v )
kvEntries kv =
    Kv.foldUnordered (\k v acc -> ( k, v ) :: acc) [] kv


{-| The name Bytes are saved under in LargeData's files.
-}
bytesType : String
bytesType =
    "Bytes.Bytes"


{-| Writes the Bytes to a file, if they aren't in one yet, and gives its key. The file's format is 0:
every version reads it the same way, as it does the host's.
-}
storeBytes : LargeData Bytes -> String
storeBytes data =
    LargeData.store bytesType 0 (\bytes -> Bytes.Encode.encode (encodeBytes bytes)) decodeBytes data


{-| The Bytes in the file with this key, from `storeBytes` or the host, read when they are first used.
Nothing when there is no such file.
-}
storedBytes : String -> Maybe (LargeData Bytes)
storedBytes key =
    LargeData.stored { typeName = bytesType, current = hasValueHash key } (Bytes.Decode.decode decodeBytes) key


{-| Whether a key says what its value's hash is. It doesn't for a file the host wrote ("h"), or one of
those that was saved again without having been read whole ("u"). Told that such a file is `current`,
the next `LargeData.set`, of anything, reads the whole file to hash it: far too slow with a folder of
songs and videos. Otherwise it is hashed if it's ever read whole, and until then `set` of the same
value only gives another handle.
-}
hasValueHash : String -> Bool
hasValueHash key =
    case String.split "-" key of
        _ :: tag :: _ ->
            tag /= "h" && tag /= "u"

        _ ->
            False


{-| The LargeData whose keys are in some bytes made with the encoders here, for `afterSnapshot`.
-}
refsIn : Bytes -> LargeData.Refs
refsIn bytes =
    LargeData.refsIn bytes


{-| See LargeData: called once a snapshot is encoded, it gives the files the snapshot needs, and drops
the values that nothing saved. `kept` are those in the pieces that weren't encoded again.
Each file's name is 64 letters, after a byte with that number.
-}
afterSnapshot : Bytes -> List LargeData.Refs -> Bytes
afterSnapshot snapshot kept =
    LargeData.afterSnapshot snapshot kept


{-| Takes values that are in files out of memory, to be read again when used, until this many bytes
are left. Gives how many bytes it took out.
-}
evict : Int -> Int
evict keep =
    LargeData.evict keep


{-| Reads what `encodeLargeData` wrote, lazily: the file is read when the value is first used.
Fails when the file isn't there. A file in format `format` (or with none: one the host wrote)
is read with `dec`; one in another format is first brought up to `format` with what
`older` gives for it (tools/wire writes these from the frozen versions' codecs and
migrations). With no `older` (a frozen version's codec, which only migrations use), the
value can't be read at all, only passed on (`LargeData.migrate`): every file is read by the
running build's types, so every value is migrated the same way.
-}
decodeLargeData : String -> Int -> Maybe (Int -> Maybe (Bytes -> Maybe Bytes)) -> Decoder a -> Decoder (LargeData a)
decodeLargeData typeName format older dec =
    decodeString
        |> Bytes.Decode.andThen
            (\key ->
                let
                    ( current, read ) =
                        case ( LargeData.keyFormat key, older ) of
                            ( _, Nothing ) ->
                                ( False, \_ -> Nothing )

                            ( Nothing, Just _ ) ->
                                ( hasValueHash key, Bytes.Decode.decode dec )

                            ( Just keyFormat, Just upgrades ) ->
                                if keyFormat == format then
                                    ( hasValueHash key, Bytes.Decode.decode dec )

                                else
                                    case upgrades keyFormat of
                                        Just upgrade ->
                                            ( False
                                            , \bytes -> upgrade bytes |> Maybe.andThen (Bytes.Decode.decode dec)
                                            )

                                        Nothing ->
                                            ( False, \_ -> Nothing )
                in
                case LargeData.stored { typeName = typeName, current = current } read key of
                    Just data ->
                        if older == Nothing then
                            Bytes.Decode.succeed (LargeData.migrate data)

                        else
                            Bytes.Decode.succeed data

                    Nothing ->
                        fail
            )


{-| A file of elm/assets (tools/assets/gen.js writes the Assets modules, made of these):
`key` names its copy in the build's assets, saved as `encodeBytes` writes it, read with
`dec` when it is first used.
-}
asset : String -> Decoder a -> String -> LargeData a
asset typeName dec key =
    LargeData.asset typeName (Bytes.Decode.decode dec) key


{-| The whole of a file of elm/assets, as `encodeBytes` wrote it.
-}
assetAsSaved : String -> LargeData Bytes
assetAsSaved key =
    LargeData.asset "Wire.assetAsSaved" Just key


decodeBool : Decoder Bool
decodeBool =
    Bytes.Decode.unsignedInt8
        |> Bytes.Decode.andThen
            (\n ->
                case n of
                    0 ->
                        Bytes.Decode.succeed False

                    1 ->
                        Bytes.Decode.succeed True

                    _ ->
                        fail
            )


decodeChar : Decoder Char
decodeChar =
    Bytes.Decode.map Char.fromCode decodeInt


decodeOrder : Decoder Order
decodeOrder =
    Bytes.Decode.unsignedInt8
        |> Bytes.Decode.andThen
            (\n ->
                case n of
                    0 ->
                        Bytes.Decode.succeed LT

                    1 ->
                        Bytes.Decode.succeed EQ

                    2 ->
                        Bytes.Decode.succeed GT

                    _ ->
                        fail
            )


decodeUnit : Decoder ()
decodeUnit =
    Bytes.Decode.succeed ()


{-| A self-tail-recursive loop, so a long list doesn't make a deep stack (which is
slow in eco: see the deep-stack SSCCE in the project files).
-}
decodeList : Decoder a -> Decoder (List a)
decodeList dec =
    decodeInt
        |> Bytes.Decode.andThen
            (\count ->
                Bytes.Decode.loop ( count, [] )
                    (\( left, done ) ->
                        if left <= 0 then
                            Bytes.Decode.succeed (Bytes.Decode.Done (List.reverse done))

                        else
                            Bytes.Decode.map (\a -> Bytes.Decode.Loop ( left - 1, a :: done )) dec
                    )
            )


decodeArray : Decoder a -> Decoder (Array a)
decodeArray dec =
    Bytes.Decode.map Array.fromList (decodeList dec)


decodeSet : Decoder comparable -> Decoder (Set comparable)
decodeSet dec =
    Bytes.Decode.map Set.fromList (decodeList dec)


decodeSeqSet : Decoder a -> Decoder (SeqSet a)
decodeSeqSet dec =
    Bytes.Decode.map SeqSet.fromList (decodeList dec)


decodeDict : Decoder comparable -> Decoder v -> Decoder (Dict comparable v)
decodeDict decKey decValue =
    Bytes.Decode.map Dict.fromList (decodeList (decodeTuple2 decKey decValue))


decodeSeqDict : Decoder k -> Decoder v -> Decoder (SeqDict k v)
decodeSeqDict decKey decValue =
    Bytes.Decode.map SeqDict.fromList (decodeList (decodeTuple2 decKey decValue))


encodeInterner : (a -> Value) -> Interned.Interner a -> Value
encodeInterner enc interner =
    encodeList enc
        (List.filterMap
            (\i -> Interned.byId i interner |> Maybe.map Interned.value)
            (List.range 0 (Interned.size interner - 1))
        )


{-| A list of distinct values, interned in order, so that each gets back its id.
-}
decodeInterner : Decoder a -> Decoder (Interned.Interner a)
decodeInterner dec =
    Bytes.Decode.map
        (List.foldl (\a interner -> Tuple.second (Interned.intern a interner)) Interned.empty)
        (decodeList dec)


decodeKv : Decoder k -> Decoder v -> Decoder (Kv k v)
decodeKv decKey decValue =
    Bytes.Decode.map Kv.fromList (decodeList (decodeTuple2 decKey decValue))


decodeMaybe : Decoder a -> Decoder (Maybe a)
decodeMaybe dec =
    Bytes.Decode.unsignedInt8
        |> Bytes.Decode.andThen
            (\tag ->
                case tag of
                    0 ->
                        Bytes.Decode.succeed Nothing

                    1 ->
                        Bytes.Decode.map Just dec

                    _ ->
                        fail
            )


decodeResult : Decoder e -> Decoder a -> Decoder (Result e a)
decodeResult decError decValue =
    Bytes.Decode.unsignedInt8
        |> Bytes.Decode.andThen
            (\tag ->
                case tag of
                    0 ->
                        Bytes.Decode.map Ok decValue

                    1 ->
                        Bytes.Decode.map Err decError

                    _ ->
                        fail
            )


decodeTuple2 : Decoder a -> Decoder b -> Decoder ( a, b )
decodeTuple2 decA decB =
    Bytes.Decode.map2 Tuple.pair decA decB


decodeTuple3 : Decoder a -> Decoder b -> Decoder c -> Decoder ( a, b, c )
decodeTuple3 decA decB decC =
    Bytes.Decode.map3 (\a b c -> ( a, b, c )) decA decB decC


decodeQuantity : Decoder number -> Decoder (Quantity number units)
decodeQuantity dec =
    decodeCustom
        (\tag ->
            if tag == 0 then
                Bytes.Decode.map Quantity.unsafe dec

            else
                fail
        )


decodeDate : Decoder Date
decodeDate =
    decodeCustom
        (\tag ->
            if tag == 0 then
                Bytes.Decode.map Date.fromRataDie decodeInt

            else
                fail
        )


decodePosix : Decoder Time.Posix
decodePosix =
    Bytes.Decode.map Time.millisToPosix decodeInt


decodeSnapshotDate : Decoder Date
decodeSnapshotDate =
    decodeCustom
        (\tag ->
            if tag == 0 then
                Bytes.Decode.map Date.fromRataDie decodeSnapshotInt

            else
                fail
        )


decodeSnapshotPosix : Decoder Time.Posix
decodeSnapshotPosix =
    Bytes.Decode.map Time.millisToPosix decodeSnapshotInt


decodeJson : Decoder Json.Encode.Value
decodeJson =
    decodeString
        |> Bytes.Decode.andThen
            (\text ->
                case Json.Decode.decodeString Json.Decode.value text of
                    Ok json ->
                        Bytes.Decode.succeed json

                    Err _ ->
                        fail
            )


{-| A custom type: the variant's number picks how to decode the rest.
-}
decodeCustom : (Int -> Decoder a) -> Decoder a
decodeCustom forTag =
    Bytes.Decode.unsignedInt8 |> Bytes.Decode.andThen forTag


decodeLargeCustom : (Int -> Decoder a) -> Decoder a
decodeLargeCustom forTag =
    Bytes.Decode.unsignedInt16 Bytes.BE |> Bytes.Decode.andThen forTag


succeed : a -> Decoder a
succeed =
    Bytes.Decode.succeed


map1 : (a -> value) -> Decoder a -> Decoder value
map1 =
    Bytes.Decode.map


map2 : (a -> b -> value) -> Decoder a -> Decoder b -> Decoder value
map2 =
    Bytes.Decode.map2


map3 : (a -> b -> c -> value) -> Decoder a -> Decoder b -> Decoder c -> Decoder value
map3 =
    Bytes.Decode.map3


map4 : (a -> b -> c -> d -> value) -> Decoder a -> Decoder b -> Decoder c -> Decoder d -> Decoder value
map4 =
    Bytes.Decode.map4


map5 :
    (a -> b -> c -> d -> e -> value)
    -> Decoder a
    -> Decoder b
    -> Decoder c
    -> Decoder d
    -> Decoder e
    -> Decoder value
map5 =
    Bytes.Decode.map5


fail : Decoder a
fail =
    Bytes.Decode.fail


lazy : (() -> Decoder a) -> Decoder a
lazy thunk =
    Bytes.Decode.succeed () |> Bytes.Decode.andThen thunk
