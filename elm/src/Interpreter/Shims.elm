module Interpreter.Shims exposing (source)

{-| Elm code in place of package modules that are mostly kernel code: the interpreter runs these
instead. They give the same results, but not as fast for large collections. What even these leave
to Interpreter.Native is under `Elm.Kernel.Shim`. They have no types, as nothing checks them.
-}


source : String -> Maybe String
source name =
    case name of
        "Array" ->
            Just array

        "Bytes.Decode" ->
            Just bytesDecoding

        "Bytes.Encode" ->
            Just bytesEncoding

        "Elm.Kernel.List" ->
            Just elmKernelList

        "Elm.Kernel.Parser" ->
            Just elmKernelParser

        "Elm.Kernel.String" ->
            Just elmKernelString

        "FlatArray" ->
            Just flatarray

        "Hash" ->
            Just hash

        "Json.Decode" ->
            Just jsonDecoding

        "Json.Encode" ->
            Just jsonEncoding

        "Kv" ->
            Just kv

        "LargeData" ->
            Just largeData

        "SeqDict" ->
            Just seqdict

        "SeqSet" ->
            Just seqset

        _ ->
            Nothing


array : String
array =
    """module Array exposing (..)

empty =
    fromList []

fromList list =
    Elm.Kernel.Shim.arrayFromList list

toList array =
    Elm.Kernel.Shim.arrayToList array

length array =
    Elm.Kernel.Shim.arrayLength array

isEmpty array =
    length array == 0

get index array =
    Elm.Kernel.Shim.arrayGet index array

append a b =
    Elm.Kernel.Shim.arrayAppend a b

slice from to array =
    Elm.Kernel.Shim.arraySlice from to array

initialize count f =
    fromList (List.map f (List.range 0 (count - 1)))

repeat count item =
    fromList (List.repeat count item)

toIndexedList array =
    List.indexedMap Tuple.pair (toList array)

foldl f start array =
    List.foldl f start (toList array)

foldr f start array =
    List.foldr f start (toList array)

map f array =
    fromList (List.map f (toList array))

indexedMap f array =
    fromList (List.indexedMap f (toList array))

filter f array =
    fromList (List.filter f (toList array))

set index item array =
    Elm.Kernel.Shim.arraySet index item array

push item array =
    Elm.Kernel.Shim.arrayPush item array
"""


bytesDecoding : String
bytesDecoding =
    """module Bytes.Decode exposing (..)

decode decoder bytes =
    Maybe.map Tuple.second (decoder bytes 0)

succeed item _ offset =
    Just ( offset, item )

fail _ _ =
    Nothing

read size reader bytes offset =
    Maybe.map (\\item -> ( offset + size, item )) (reader bytes offset)

signedInt8 =
    read 1 (Elm.Kernel.Shim.readI8 LE)

unsignedInt8 =
    read 1 (Elm.Kernel.Shim.readU8 LE)

signedInt16 endianness =
    read 2 (Elm.Kernel.Shim.readI16 endianness)

unsignedInt16 endianness =
    read 2 (Elm.Kernel.Shim.readU16 endianness)

signedInt32 endianness =
    read 4 (Elm.Kernel.Shim.readI32 endianness)

unsignedInt32 endianness =
    read 4 (Elm.Kernel.Shim.readU32 endianness)

float32 endianness =
    read 4 (Elm.Kernel.Shim.readF32 endianness)

float64 endianness =
    read 8 (Elm.Kernel.Shim.readF64 endianness)

bytes count =
    read count (Elm.Kernel.Shim.readBytes count)

string count =
    read count (Elm.Kernel.Shim.readString count)

andThen f decoder input offset =
    case decoder input offset of
        Just ( after, item ) ->
            f item input after

        Nothing ->
            Nothing

map f decoder input offset =
    case decoder input offset of
        Just ( after, item ) ->
            Just ( after, f item )

        Nothing ->
            Nothing

map2 f a b =
    andThen (\\x -> map (f x) b) a

map3 f a b c =
    andThen (\\x -> map2 (f x) b c) a

map4 f a b c d =
    andThen (\\x -> map3 (f x) b c d) a

map5 f a b c d e =
    andThen (\\x -> map4 (f x) b c d e) a

type Step state a
    = Loop state
    | Done a

loop state callback input offset =
    case callback state input offset of
        Just ( after, Loop next ) ->
            loop next callback input after

        Just ( after, Done item ) ->
            Just ( after, item )

        Nothing ->
            Nothing
"""


bytesEncoding : String
bytesEncoding =
    """module Bytes.Encode exposing (..)

encode encoder =
    encoder

signedInt8 number =
    Elm.Kernel.Shim.writeI8 number

unsignedInt8 number =
    Elm.Kernel.Shim.writeU8 number

signedInt16 endianness number =
    Elm.Kernel.Shim.writeI16 endianness number

unsignedInt16 endianness number =
    Elm.Kernel.Shim.writeU16 endianness number

signedInt32 endianness number =
    Elm.Kernel.Shim.writeI32 endianness number

unsignedInt32 endianness number =
    Elm.Kernel.Shim.writeU32 endianness number

float32 endianness number =
    Elm.Kernel.Shim.writeF32 endianness number

float64 endianness number =
    Elm.Kernel.Shim.writeF64 endianness number

bytes data =
    data

string text =
    Elm.Kernel.Shim.writeString text

sequence encoders =
    Elm.Kernel.Shim.writeAll encoders
"""


elmKernelList : String
elmKernelList =
    """module Elm.Kernel.List exposing (..)

toArray list =
    list

fromArray list =
    list

map2 f a b =
    map2Help f a b []

map2Help f a b done =
    case a of
        x :: xs ->
            case b of
                y :: ys ->
                    map2Help f xs ys (f x y :: done)

                [] ->
                    List.reverse done

        [] ->
            List.reverse done

map3 f a b c =
    map2 (\\g z -> g z) (map2 f a b) c

map4 f a b c d =
    map2 (\\g z -> g z) (map3 f a b c) d

map5 f a b c d e =
    map2 (\\g z -> g z) (map4 f a b c d) e

sortBy f list =
    Elm.Kernel.Shim.sortPairs (List.map (\\item -> ( f item, item )) list)

sortWith f list =
    case list of
        [] ->
            list

        [ _ ] ->
            list

        _ ->
            let
                half =
                    List.length list // 2
            in
            merge f (sortWith f (List.take half list)) (sortWith f (List.drop half list)) []

merge f a b done =
    case a of
        [] ->
            List.reverse done ++ b

        x :: xs ->
            case b of
                [] ->
                    List.reverse done ++ a

                y :: ys ->
                    if f x y == GT then
                        merge f a ys (y :: done)

                    else
                        merge f xs b (x :: done)
"""


elmKernelParser : String
elmKernelParser =
    """module Elm.Kernel.Parser exposing (..)

isSubChar predicate offset string =
    case String.uncons (String.slice offset (offset + 2) string) of
        Just ( char, _ ) ->
            if predicate char then
                if char == '\\n' then
                    -2

                else
                    offset + String.length (String.fromChar char)

            else
                -1

        Nothing ->
            -1

isAsciiCode code offset string =
    String.slice offset (offset + 1) string == String.fromChar (Char.fromCode code)

isSubString small offset row col string =
    if String.slice offset (offset + String.length small) string == small then
        let
            lines =
                String.lines small

            last =
                String.length (Maybe.withDefault "" (List.head (List.reverse lines)))
        in
        if List.length lines == 1 then
            ( offset + String.length small, row, col + last )

        else
            ( offset + String.length small, row + List.length lines - 1, last + 1 )

    else
        ( -1, row, col )
"""


elmKernelString : String
elmKernelString =
    """module Elm.Kernel.String exposing (..)

map f string =
    String.fromList (List.map f (String.toList string))

filter f string =
    String.fromList (List.filter f (String.toList string))

foldl f start string =
    List.foldl f start (String.toList string)

foldr f start string =
    List.foldr f start (String.toList string)

any f string =
    List.any f (String.toList string)

all f string =
    List.all f (String.toList string)
"""


flatarray : String
flatarray =
    """module FlatArray exposing (..)

empty =
    fromList []

fromList list =
    Elm.Kernel.Shim.arrayFromList list

toList array =
    Elm.Kernel.Shim.arrayToList array

length array =
    Elm.Kernel.Shim.arrayLength array

isEmpty array =
    length array == 0

get index array =
    Elm.Kernel.Shim.arrayGet index array

append a b =
    Elm.Kernel.Shim.arrayAppend a b

slice from to array =
    Elm.Kernel.Shim.arraySlice from to array

initialize count f =
    fromList (List.map f (List.range 0 (count - 1)))

repeat count item =
    fromList (List.repeat count item)

toIndexedList array =
    List.indexedMap Tuple.pair (toList array)

foldl f start array =
    List.foldl f start (toList array)

foldr f start array =
    List.foldr f start (toList array)

map f array =
    fromList (List.map f (toList array))

indexedMap f array =
    fromList (List.indexedMap f (toList array))

filter f array =
    fromList (List.filter f (toList array))

fromArray array =
    array

toArray array =
    array

toIndexedArray array =
    indexedMap Tuple.pair array
"""


hash : String
hash =
    """module Hash exposing (..)

type Hashed a
    = Hashed a

hashed item =
    Hashed item

value (Hashed item) =
    item
"""


jsonDecoding : String
jsonDecoding =
    """module Json.Decode exposing (..)

type Value
    = JsonNull
    | JsonBool Bool
    | JsonNumber Float
    | JsonString String
    | JsonArray (List Value)
    | JsonObject (List ( String, Value ))

type Error
    = Field String Error
    | Index Int Error
    | OneOf (List Error)
    | Failure String Value

decodeString decoder text =
    case Elm.Kernel.Shim.parseJson text of
        Ok tree ->
            decoder tree

        Err problem ->
            Err (Failure problem JsonNull)

decodeValue decoder item =
    decoder (Elm.Kernel.Shim.jsonTree item)

errorToString error =
    case error of
        Field name inner ->
            "Problem with the field " ++ name ++ ": " ++ errorToString inner

        Index index inner ->
            "Problem with the item " ++ String.fromInt index ++ ": " ++ errorToString inner

        OneOf errors ->
            String.join ", or " (List.map errorToString errors)

        Failure problem _ ->
            problem

succeed item _ =
    Ok item

fail problem tree =
    Err (Failure problem tree)

value tree =
    Ok tree

string tree =
    case tree of
        JsonString text ->
            Ok text

        _ ->
            fail "Expecting a STRING" tree

bool tree =
    case tree of
        JsonBool item ->
            Ok item

        _ ->
            fail "Expecting a BOOL" tree

int tree =
    case tree of
        JsonNumber number ->
            if toFloat (round number) == toFloat number then
                Ok (round number)

            else
                fail "Expecting an INT" tree

        _ ->
            fail "Expecting an INT" tree

float tree =
    case tree of
        JsonNumber number ->
            Ok (toFloat number)

        _ ->
            fail "Expecting a FLOAT" tree

null item tree =
    case tree of
        JsonNull ->
            Ok item

        _ ->
            fail "Expecting null" tree

nullable decoder tree =
    case tree of
        JsonNull ->
            Ok Nothing

        _ ->
            Result.map Just (decoder tree)

maybe decoder tree =
    Ok (Result.toMaybe (decoder tree))

lazy make tree =
    make () tree

list decoder tree =
    case tree of
        JsonArray items ->
            listHelp decoder 0 items []

        _ ->
            fail "Expecting a LIST" tree

listHelp decoder index items done =
    case items of
        item :: rest ->
            case decoder item of
                Ok decoded ->
                    listHelp decoder (index + 1) rest (decoded :: done)

                Err error ->
                    Err (Index index error)

        [] ->
            Ok (List.reverse done)

array decoder tree =
    Result.map Array.fromList (list decoder tree)

find name pairs =
    case pairs of
        ( key, item ) :: rest ->
            if key == name then
                Just item

            else
                find name rest

        [] ->
            Nothing

field name decoder tree =
    case tree of
        JsonObject pairs ->
            case find name (List.reverse pairs) of
                Just item ->
                    Result.mapError (Field name) (decoder item)

                Nothing ->
                    fail ("Expecting an OBJECT with a field named `" ++ name ++ "`") tree

        _ ->
            fail ("Expecting an OBJECT with a field named `" ++ name ++ "`") tree

at names decoder =
    List.foldr field decoder names

index number decoder tree =
    case tree of
        JsonArray items ->
            case List.head (List.drop number items) of
                Just item ->
                    Result.mapError (Index number) (decoder item)

                Nothing ->
                    fail "Expecting a LONGER array" tree

        _ ->
            fail "Expecting an ARRAY" tree

keyValuePairs decoder tree =
    case tree of
        JsonObject pairs ->
            keyValueHelp decoder pairs []

        _ ->
            fail "Expecting an OBJECT" tree

keyValueHelp decoder pairs done =
    case pairs of
        ( key, item ) :: rest ->
            case decoder item of
                Ok decoded ->
                    keyValueHelp decoder rest (( key, decoded ) :: done)

                Err error ->
                    Err (Field key error)

        [] ->
            Ok (List.reverse done)

dict decoder tree =
    Result.map Dict.fromList (keyValuePairs decoder tree)

oneOf decoders tree =
    oneOfHelp decoders tree []

oneOfHelp decoders tree errors =
    case decoders of
        decoder :: rest ->
            case decoder tree of
                Ok item ->
                    Ok item

                Err error ->
                    oneOfHelp rest tree (error :: errors)

        [] ->
            Err (OneOf (List.reverse errors))

andThen f decoder tree =
    case decoder tree of
        Ok item ->
            f item tree

        Err error ->
            Err error

map f decoder tree =
    Result.map f (decoder tree)

map2 f a b =
    andThen (\\x -> map (f x) b) a

map3 f a b c =
    andThen (\\x -> map2 (f x) b c) a

map4 f a b c d =
    andThen (\\x -> map3 (f x) b c d) a

map5 f a b c d e =
    andThen (\\x -> map4 (f x) b c d e) a

map6 make a b c d e f =
    andThen (\\x -> map5 (make x) b c d e f) a

map7 make a b c d e f g =
    andThen (\\x -> map6 (make x) b c d e f g) a

map8 make a b c d e f g h =
    andThen (\\x -> map7 (make x) b c d e f g h) a
"""


jsonEncoding : String
jsonEncoding =
    """module Json.Encode exposing (..)

type Value
    = JsonNull
    | JsonBool Bool
    | JsonNumber Float
    | JsonString String
    | JsonArray (List Value)
    | JsonObject (List ( String, Value ))

encode indent item =
    Elm.Kernel.Shim.encodeJson indent item

string text =
    JsonString text

int number =
    JsonNumber number

float number =
    JsonNumber number

bool item =
    JsonBool item

null =
    JsonNull

list f items =
    JsonArray (List.map f items)

array f items =
    JsonArray (List.map f (Array.toList items))

set f items =
    JsonArray (List.map f (Set.toList items))

object pairs =
    JsonObject pairs

dict toKey f items =
    JsonObject (List.map (\\( key, item ) -> ( toKey key, f item )) (Dict.toList items))
"""


kv : String
kv =
    """module Kv exposing (..)

type SeqDict k v
    = SeqDict_elm_builtin (List ( k, v ))

empty =
    SeqDict_elm_builtin []

fromPairs pairs =
    SeqDict_elm_builtin pairs

singleton key item =
    SeqDict_elm_builtin [ ( key, item ) ]

toList (SeqDict_elm_builtin pairs) =
    pairs

fromList pairs =
    List.foldl (\\( key, item ) dict -> insert key item dict) empty pairs

insert key item (SeqDict_elm_builtin pairs) =
    SeqDict_elm_builtin (Elm.Kernel.Shim.pairsInsert key item pairs)

remove key (SeqDict_elm_builtin pairs) =
    SeqDict_elm_builtin (Elm.Kernel.Shim.pairsRemove key pairs)

get key (SeqDict_elm_builtin pairs) =
    Elm.Kernel.Shim.pairsGet key pairs

lookup key (SeqDict_elm_builtin pairs) =
    List.head (List.filter (\\( candidate, _ ) -> candidate == key) pairs)

member key dict =
    case get key dict of
        Just _ ->
            True

        Nothing ->
            False

isEmpty dict =
    List.isEmpty (toList dict)

size dict =
    List.length (toList dict)

keys dict =
    List.map Tuple.first (toList dict)

values dict =
    List.map Tuple.second (toList dict)

update key f dict =
    case f (get key dict) of
        Just item ->
            insert key item dict

        Nothing ->
            remove key dict

updateIfExists key f dict =
    case get key dict of
        Just item ->
            insert key (f item) dict

        Nothing ->
            dict

foldl f start dict =
    List.foldl (\\( key, item ) done -> f key item done) start (toList dict)

foldr f start dict =
    List.foldr (\\( key, item ) done -> f key item done) start (toList dict)

foldUnordered f start dict =
    foldl f start dict

map f dict =
    fromPairs (List.map (\\( key, item ) -> ( key, f key item )) (toList dict))

filter f dict =
    fromPairs (List.filter (\\( key, item ) -> f key item) (toList dict))

filterMap f dict =
    fromPairs (List.filterMap (\\( key, item ) -> Maybe.map (Tuple.pair key) (f key item)) (toList dict))

partition f dict =
    ( filter f dict, filter (\\key item -> not (f key item)) dict )

union first second =
    foldl insert second (foldl (\\key item kept -> insert key item kept) empty first)
        |> foldl (\\key item kept -> insert key (Maybe.withDefault item (get key first)) kept) first

intersect first second =
    filter (\\key _ -> member key second) first

diff first second =
    filter (\\key _ -> not (member key second)) first

unorderedEquals first second =
    size first == size second && List.all (\\( key, item ) -> get key second == Just item) (toList first)
"""


seqdict : String
seqdict =
    """module SeqDict exposing (..)

type SeqDict k v
    = SeqDict_elm_builtin (List ( k, v ))

empty =
    SeqDict_elm_builtin []

fromPairs pairs =
    SeqDict_elm_builtin pairs

singleton key item =
    SeqDict_elm_builtin [ ( key, item ) ]

toList (SeqDict_elm_builtin pairs) =
    pairs

fromList pairs =
    List.foldl (\\( key, item ) dict -> insert key item dict) empty pairs

insert key item (SeqDict_elm_builtin pairs) =
    SeqDict_elm_builtin (Elm.Kernel.Shim.pairsInsert key item pairs)

remove key (SeqDict_elm_builtin pairs) =
    SeqDict_elm_builtin (Elm.Kernel.Shim.pairsRemove key pairs)

get key (SeqDict_elm_builtin pairs) =
    Elm.Kernel.Shim.pairsGet key pairs

lookup key (SeqDict_elm_builtin pairs) =
    List.head (List.filter (\\( candidate, _ ) -> candidate == key) pairs)

member key dict =
    case get key dict of
        Just _ ->
            True

        Nothing ->
            False

isEmpty dict =
    List.isEmpty (toList dict)

size dict =
    List.length (toList dict)

keys dict =
    List.map Tuple.first (toList dict)

values dict =
    List.map Tuple.second (toList dict)

update key f dict =
    case f (get key dict) of
        Just item ->
            insert key item dict

        Nothing ->
            remove key dict

updateIfExists key f dict =
    case get key dict of
        Just item ->
            insert key (f item) dict

        Nothing ->
            dict

foldl f start dict =
    List.foldl (\\( key, item ) done -> f key item done) start (toList dict)

foldr f start dict =
    List.foldr (\\( key, item ) done -> f key item done) start (toList dict)

foldUnordered f start dict =
    foldl f start dict

map f dict =
    fromPairs (List.map (\\( key, item ) -> ( key, f key item )) (toList dict))

filter f dict =
    fromPairs (List.filter (\\( key, item ) -> f key item) (toList dict))

filterMap f dict =
    fromPairs (List.filterMap (\\( key, item ) -> Maybe.map (Tuple.pair key) (f key item)) (toList dict))

partition f dict =
    ( filter f dict, filter (\\key item -> not (f key item)) dict )

union first second =
    foldl insert second (foldl (\\key item kept -> insert key item kept) empty first)
        |> foldl (\\key item kept -> insert key (Maybe.withDefault item (get key first)) kept) first

intersect first second =
    filter (\\key _ -> member key second) first

diff first second =
    filter (\\key _ -> not (member key second)) first

unorderedEquals first second =
    size first == size second && List.all (\\( key, item ) -> get key second == Just item) (toList first)
"""


seqset : String
seqset =
    """module SeqSet exposing (..)

empty =
    SeqDict.empty

singleton item =
    SeqDict.singleton item ()

insert item set =
    if SeqDict.member item set then
        set

    else
        SeqDict.insert item () set

remove item set =
    SeqDict.remove item set

isEmpty set =
    SeqDict.isEmpty set

member item set =
    SeqDict.member item set

size set =
    SeqDict.size set

union first second =
    SeqDict.union first second

intersect first second =
    SeqDict.intersect first second

diff first second =
    SeqDict.diff first second

toList set =
    SeqDict.keys set

fromList items =
    List.foldl insert empty items

foldl f start set =
    List.foldl f start (toList set)

foldr f start set =
    List.foldr f start (toList set)

map f set =
    fromList (List.map f (toList set))

filter f set =
    SeqDict.filter (\\item _ -> f item) set

partition f set =
    ( filter f set, filter (\\item -> not (f item)) set )

orderedEquals first second =
    toList first == toList second

unorderedEquals first second =
    SeqDict.unorderedEquals first second
"""


largeData : String
largeData =
    """module LargeData exposing (..)

import Bytes
import Bytes.Decode

get data =
    Elm.Kernel.Shim.largeDataGet data

set value =
    Elm.Kernel.Shim.largeDataSet value

asset _ read key =
    case read (Elm.Kernel.Shim.assetBytes key) of
        Just value ->
            set value

        Nothing ->
            Debug.todo "a file of the program can't be read"

decodeBytes decoder data =
    Bytes.Decode.decode decoder (get data)

width data =
    Bytes.width (get data)

slice start end data =
    let
        total =
            width data

        place index =
            if index < 0 then
                max 0 (total + index)

            else
                min total index

        from =
            place start

        length =
            max 0 (place end - from)
    in
    get data
        |> Bytes.Decode.decode (Bytes.Decode.map2 (\\_ bytes -> bytes) (Bytes.Decode.bytes from) (Bytes.Decode.bytes length))
        |> Maybe.withDefault (get data)

evict _ =
    0
"""
