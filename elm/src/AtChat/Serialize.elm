module AtChat.Serialize exposing
    ( Codec(..)
    , CustomTypeCodec(..)
    , Error(..)
    , RecordCodec(..)
    , VariantEncoder(..)
    , array
    , build
    , bytes
    , customType
    , decodeFromBytesWithoutVersion
    , encodeList
    , encodeToBytesWithoutVersion
    , endian
    , enum
    , field
    , findIndex
    , findIndexHelp
    , finishCustomType
    , finishRecord
    , float
    , getAt
    , getBytesDecoderHelper
    , getBytesEncoderHelper
    , int
    , lazy
    , list
    , listStep
    , map
    , mapHelper
    , mapValid
    , maybe
    , record
    , result1
    , result2
    , result3
    , string
    , tuple
    , unsignedInt16
    , unsignedInt32
    , variant
    , variant0
    , variant1
    , variant2
    , variant3
    )

{-| MartinSStewart/elm-serialize 1.3.1, as at-chat vendors it, with only the bytes half: Elm OS
has no use for the JSON and base64 encodings, and they made every codec bigger. Kept by hand
(tools/at-chat/copy.sh's HAND_WRITTEN); the bytes it writes and reads are the same.
-}

import Array exposing (Array)
import Bytes
import Bytes.Decode as BD
import Bytes.Encode as BE


{-| A value that knows how to encode and decode an Elm data structure.
-}
type Codec e a
    = Codec
        { encoder : a -> BE.Encoder
        , decoder : BD.Decoder (Result (Error e) a)
        }


{-| Possible errors that can occur when decoding.

  - `CustomError` - An error caused by `andThen` returning an Err value.
  - `DataCorrupted` - This most likely will occur if you make breaking changes to your codec and try to decode old data\*. Have a look at `How do I change my codecs and still be able to decode old data?` in the readme for how to avoid introducing breaking changes.
  - `SerializerOutOfDate` - When encoding, this package will include a version number. This makes it possible for me to make improvements to how data gets encoded without introducing breaking changes to your codecs. This error then, says that you're trying to decode data encoded with a newer version of elm-serialize.

\*It's possible for corrupted data to still succeed in decoding (but with nonsense Elm values).
This is because internally we're just encoding Elm values and not storing any kind of structural information.
So if you encoded an Int and then a Float, and then tried decoding it as a Float and then an Int, there's no way for the decoder to know it read the data in the wrong order.

-}
type Error e
    = CustomError e
    | DataCorrupted
    | SerializerOutOfDate


endian : Bytes.Endianness
endian =
    Bytes.BE


{-| Extracts the `Decoder` contained inside the `Codec`.
-}
getBytesDecoderHelper : Codec e a -> BD.Decoder (Result (Error e) a)
getBytesDecoderHelper (Codec m) =
    m.decoder


decodeFromBytesWithoutVersion : Codec e a -> Bytes.Bytes -> Result (Error e) a
decodeFromBytesWithoutVersion codec bytes_ =
    case BD.decode (getBytesDecoderHelper codec) bytes_ of
        Just value ->
            value

        Nothing ->
            Err DataCorrupted


{-| Extracts the encoding function contained inside the `Codec`.
-}
getBytesEncoderHelper : Codec e a -> a -> BE.Encoder
getBytesEncoderHelper (Codec m) =
    m.encoder


encodeToBytesWithoutVersion : Codec e a -> a -> Bytes.Bytes
encodeToBytesWithoutVersion codec value =
    getBytesEncoderHelper codec value |> BE.encode


build :
    (a -> BE.Encoder)
    -> BD.Decoder (Result (Error e) a)
    -> Codec e a
build encoder_ decoder_ =
    Codec
        { encoder = encoder_
        , decoder = decoder_
        }


{-| Codec for serializing a `String`
-}
string : Codec e String
string =
    build
        (\text ->
            BE.sequence
                [ BE.unsignedInt32 endian (BE.getStringWidth text)
                , BE.string text
                ]
        )
        (BD.unsignedInt32 endian
            |> BD.andThen
                (\charCount -> BD.string charCount |> BD.map Ok)
        )


{-| Codec for serializing an `Int`
-}
int : Codec e Int
int =
    build
        (toFloat >> BE.float64 endian)
        (BD.float64 endian |> BD.map (round >> Ok))


{-| Codec for serializing an `Int` (when encoding/decoding to Bytes, the range will be restricted to an unsigned int32 )
-}
unsignedInt32 : Codec e Int
unsignedInt32 =
    build
        (BE.unsignedInt32 endian)
        (BD.unsignedInt32 endian |> BD.map Ok)


{-| Codec for serializing an `Int` (when encoding/decoding to Bytes, the range will be restricted to an unsigned int32 )
-}
unsignedInt16 : Codec e Int
unsignedInt16 =
    build
        (BE.unsignedInt16 endian)
        (BD.unsignedInt16 endian |> BD.map Ok)


{-| Codec for serializing a `Float`
-}
float : Codec e Float
float =
    build
        (BE.float64 endian)
        (BD.float64 endian |> BD.map Ok)


{-| Codec for serializing a `Maybe`

    import Serialize as S

    maybeIntCodec : S.Codec e (Maybe Int)
    maybeIntCodec =
        S.maybe S.int

-}
maybe : Codec e a -> Codec e (Maybe a)
maybe justCodec =
    customType
        (\nothingEncoder justEncoder value ->
            case value of
                Nothing ->
                    nothingEncoder

                Just value_ ->
                    justEncoder value_
        )
        |> variant0 Nothing
        |> variant1 Just justCodec
        |> finishCustomType


{-| Codec for serializing a `List`

    import Serialize as S

    listOfStringsCodec : S.Codec e (List String)
    listOfStringsCodec =
        S.list S.string

-}
list : Codec e a -> Codec e (List a)
list codec =
    build
        (encodeList (getBytesEncoderHelper codec))
        (BD.unsignedInt32 endian
            |> BD.andThen
                (\length -> BD.loop ( length, [] ) (listStep (getBytesDecoderHelper codec)))
        )


encodeList : (a -> BE.Encoder) -> List a -> BE.Encoder
encodeList encoder_ list_ =
    list_
        |> List.map encoder_
        |> (::) (BE.unsignedInt32 endian (List.length list_))
        |> BE.sequence


listStep :
    BD.Decoder (Result (Error e) a)
    -> ( Int, List a )
    -> BD.Decoder (BD.Step ( Int, List a ) (Result (Error e) (List a)))
listStep decoder_ ( n, xs ) =
    if n <= 0 then
        BD.succeed (BD.Done (xs |> List.reverse |> Ok))

    else
        BD.map
            (\x ->
                case x of
                    Ok ok ->
                        BD.Loop ( n - 1, ok :: xs )

                    Err err ->
                        BD.Done (Err err)
            )
            decoder_


{-| Codec for serializing an `Array`
-}
array : Codec e a -> Codec e (Array a)
array codec =
    list codec |> mapHelper (Result.map Array.fromList) Array.toList


{-| Codec for serializing a tuple with 2 elements

    import Serialize as S

    pointCodec : S.Codec e ( Float, Float )
    pointCodec =
        S.tuple S.float S.float

-}
tuple : Codec e a -> Codec e b -> Codec e ( a, b )
tuple codecFirst codecSecond =
    record Tuple.pair
        |> field Tuple.first codecFirst
        |> field Tuple.second codecSecond
        |> finishRecord


{-| Codec for serializing [`Bytes`](https://package.elm-lang.org/packages/elm/bytes/latest/).
This is useful in combination with `mapValid` for encoding and decoding data using some specialized format.

    import Image exposing (Image)
    import Serialize as S

    imageCodec : S.Codec String Image
    imageCodec =
        S.bytes
            |> S.mapValid
                (Image.decode >> Result.fromMaybe "Failed to decode PNG image.")
                Image.toPng

-}
bytes : Codec e Bytes.Bytes
bytes =
    build
        (\bytes_ ->
            BE.sequence
                [ BE.unsignedInt32 endian (Bytes.width bytes_)
                , BE.bytes bytes_
                ]
        )
        (BD.unsignedInt32 endian |> BD.andThen (\length -> BD.bytes length |> BD.map Ok))


{-| A codec for serializing an item from a list of possible items.
If you try to encode an item that isn't in the list then the first item is defaulted to.

    import Serialize as S

    type DaysOfWeek
        = Monday
        | Tuesday
        | Wednesday
        | Thursday
        | Friday
        | Saturday
        | Sunday

    daysOfWeekCodec : S.Codec e DaysOfWeek
    daysOfWeekCodec =
        S.enum Monday [ Tuesday, Wednesday, Thursday, Friday, Saturday, Sunday ]

Note that inserting new items in the middle of the list or removing items is a breaking change.
It's safe to add items to the end of the list though.

-}
enum : a -> List a -> Codec e a
enum defaultItem items =
    let
        getIndex value =
            items
                |> findIndex ((==) value)
                |> Maybe.withDefault -1
                |> (+) 1

        getItem index =
            if index < 0 then
                Err DataCorrupted

            else if index > List.length items then
                Err DataCorrupted

            else
                getAt (index - 1) items |> Maybe.withDefault defaultItem |> Ok
    in
    build
        (getIndex >> BE.unsignedInt32 endian)
        (BD.unsignedInt32 endian |> BD.map getItem)


getAt : Int -> List a -> Maybe a
getAt idx xs =
    if idx < 0 then
        Nothing

    else
        List.head <| List.drop idx xs


{-| <https://github.com/elm-community/list-extra/blob/f9faf1cfa1cec24f977313b1b63e2a1064c36eed/src/List/Extra.elm#L620>
-}
findIndex : (a -> Bool) -> List a -> Maybe Int
findIndex =
    findIndexHelp 0


{-| <https://github.com/elm-community/list-extra/blob/f9faf1cfa1cec24f977313b1b63e2a1064c36eed/src/List/Extra.elm#L625>
-}
findIndexHelp : Int -> (a -> Bool) -> List a -> Maybe Int
findIndexHelp index predicate list_ =
    case list_ of
        [] ->
            Nothing

        x :: xs ->
            if predicate x then
                Just index

            else
                findIndexHelp (index + 1) predicate xs


{-| A partially built Codec for a record.
-}
type RecordCodec e a b
    = RecordCodec
        { encoder : a -> List BE.Encoder
        , decoder : BD.Decoder (Result (Error e) b)
        }


{-| Start creating a codec for a record.
-}
record : b -> RecordCodec e a b
record ctor =
    RecordCodec
        { encoder = \_ -> []
        , decoder = BD.succeed (Ok ctor)
        }


{-| Add a field to the record we are creating a codec for.
-}
field : (a -> f) -> Codec e f -> RecordCodec e a (f -> b) -> RecordCodec e a b
field getter codec (RecordCodec recordCodec) =
    RecordCodec
        { encoder = \v -> (getBytesEncoderHelper codec <| getter v) :: recordCodec.encoder v
        , decoder = BD.map2 (result2 identity) recordCodec.decoder (getBytesDecoderHelper codec)
        }


{-| Finish creating a codec for a record.
-}
finishRecord : RecordCodec e a a -> Codec e a
finishRecord (RecordCodec codec) =
    Codec
        { encoder = codec.encoder >> List.reverse >> BE.sequence
        , decoder = codec.decoder
        }


{-| A partially built codec for a custom type.
-}
type CustomTypeCodec a e match v
    = CustomTypeCodec
        { match : match
        , decoder : Int -> BD.Decoder (Result (Error e) v) -> BD.Decoder (Result (Error e) v)
        , idCounter : Int
        }


{-| Starts building a `Codec` for a custom type.
-}
customType : match -> CustomTypeCodec { youNeedAtLeastOneVariant : () } e match value
customType match =
    CustomTypeCodec
        { match = match
        , decoder = \_ -> identity
        , idCounter = 0
        }


{-| -}
type VariantEncoder
    = VariantEncoder BE.Encoder


variant :
    ((List BE.Encoder -> VariantEncoder) -> a)
    -> BD.Decoder (Result (Error error) v)
    -> CustomTypeCodec z error (a -> b) v
    -> CustomTypeCodec () error b v
variant matchPiece decoderPiece (CustomTypeCodec am) =
    let
        enc : List BE.Encoder -> VariantEncoder
        enc v =
            BE.unsignedInt16 endian am.idCounter :: v |> BE.sequence |> VariantEncoder

        decoder_ : Int -> BD.Decoder (Result (Error error) v) -> BD.Decoder (Result (Error error) v)
        decoder_ tag orElse =
            if tag == am.idCounter then
                decoderPiece

            else
                am.decoder tag orElse
    in
    CustomTypeCodec
        { match = am.match <| matchPiece enc
        , decoder = decoder_
        , idCounter = am.idCounter + 1
        }


{-| Define a variant with 0 parameters for a custom type.
-}
variant0 : v -> CustomTypeCodec z e (VariantEncoder -> a) v -> CustomTypeCodec () e a v
variant0 ctor =
    variant (\c -> c []) (BD.succeed (Ok ctor))


{-| Define a variant with 1 parameters for a custom type.
-}
variant1 :
    (a -> v)
    -> Codec error a
    -> CustomTypeCodec z error ((a -> VariantEncoder) -> b) v
    -> CustomTypeCodec () error b v
variant1 ctor m1 =
    variant
        (\c v -> c [ getBytesEncoderHelper m1 v ])
        (BD.map (result1 ctor) (getBytesDecoderHelper m1))


result1 :
    (value -> a)
    -> Result error value
    -> Result error a
result1 ctor value =
    Result.map ctor value


{-| Define a variant with 2 parameters for a custom type.
-}
variant2 :
    (a -> b -> v)
    -> Codec error a
    -> Codec error b
    -> CustomTypeCodec z error ((a -> b -> VariantEncoder) -> c) v
    -> CustomTypeCodec () error c v
variant2 ctor m1 m2 =
    variant
        (\c v1 v2 -> c [ getBytesEncoderHelper m1 v1, getBytesEncoderHelper m2 v2 ])
        (BD.map2 (result2 ctor) (getBytesDecoderHelper m1) (getBytesDecoderHelper m2))


result2 :
    (value -> a -> b)
    -> Result error value
    -> Result error a
    -> Result error b
result2 ctor v1 v2 =
    Result.andThen (\ok1 -> Result.map (ctor ok1) v2) v1


{-| Define a variant with 3 parameters for a custom type.
-}
variant3 :
    (a -> b -> c -> v)
    -> Codec error a
    -> Codec error b
    -> Codec error c
    -> CustomTypeCodec z error ((a -> b -> c -> VariantEncoder) -> partial) v
    -> CustomTypeCodec () error partial v
variant3 ctor m1 m2 m3 =
    variant
        (\c v1 v2 v3 -> c [ getBytesEncoderHelper m1 v1, getBytesEncoderHelper m2 v2, getBytesEncoderHelper m3 v3 ])
        (BD.map3 (result3 ctor) (getBytesDecoderHelper m1) (getBytesDecoderHelper m2) (getBytesDecoderHelper m3))


result3 :
    (value -> a -> b -> c)
    -> Result error value
    -> Result error a
    -> Result error b
    -> Result error c
result3 ctor v1 v2 v3 =
    Result.andThen (\ok1 -> Result.andThen (\ok2 -> Result.map (ctor ok1 ok2) v3) v2) v1


{-| Finish creating a codec for a custom type.
-}
finishCustomType : CustomTypeCodec () e (a -> VariantEncoder) a -> Codec e a
finishCustomType (CustomTypeCodec am) =
    build
        (am.match >> (\(VariantEncoder a) -> a))
        (BD.unsignedInt16 endian |> BD.andThen (\tag -> am.decoder tag (BD.succeed (Err DataCorrupted))))


{-| Map from one codec to another codec
-}
map : (a -> b) -> (b -> a) -> Codec e a -> Codec e b
map fromBytes_ toBytes_ codec =
    mapHelper (Result.map fromBytes_) toBytes_ codec


mapHelper : (Result (Error e) a -> Result (Error e) b) -> (b -> a) -> Codec e a -> Codec e b
mapHelper fromBytes_ toBytes_ codec =
    build
        (\v -> toBytes_ v |> getBytesEncoderHelper codec)
        (getBytesDecoderHelper codec |> BD.map fromBytes_)


{-| Map from one codec to another codec in a way that can potentially fail when decoding.
-}
mapValid : (a -> Result e b) -> (b -> a) -> Codec e a -> Codec e b
mapValid fromBytes_ toBytes_ codec =
    build
        (\v -> toBytes_ v |> getBytesEncoderHelper codec)
        (getBytesDecoderHelper codec |> BD.map (Result.andThen (fromBytes_ >> Result.mapError CustomError)))


lazy : (() -> Codec e a) -> Codec e a
lazy f =
    build
        (\value -> getBytesEncoderHelper (f ()) value)
        (BD.succeed () |> BD.andThen (\() -> getBytesDecoderHelper (f ())))
