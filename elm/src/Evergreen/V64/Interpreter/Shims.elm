module Evergreen.V64.Interpreter.Shims exposing (..)

{-| Elm code in place of package modules that are mostly kernel code: the interpreter runs these
instead. They give the same results, but not as fast for large collections. What even these leave
to Interpreter.Native is under `Elm.Kernel.Shim`. They have no types, as nothing checks them.
-}

import Evergreen.V63.Interpreter.Shims exposing (array, bytesDecoding, bytesEncoding, elmKernelList, elmKernelParser, elmKernelString, flatarray, hash, jsonEncoding, kv, seqdict, seqset)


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
