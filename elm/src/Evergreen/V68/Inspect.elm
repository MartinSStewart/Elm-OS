module Evergreen.V68.Inspect exposing (..)

{-| Any value of the program as a `Value`: what it is made of, without its Elm type, for the
Msgs tab of the Code app to show (Replay.elm).

tools/wire writes a function `w3_value_T : T -> Inspect.Value` for each type `T` that something
asks for with `byWire`:

    inspectModel : Model -> Inspect.Value
    inspectModel =
        Inspect.byWire

It puts it in the module that defines `T`, so an opaque type is seen as well as any other.

A `Value` shares the value it is made from: it is made one level at a time, as something looks
at it (`Lazy`), so the Model as a `Value` costs next to nothing until then.

-}

import Array exposing (Array)
import Bytes exposing (Bytes)
import Date exposing (Date)
import Dict exposing (Dict)
import Interned
import Json.Encode
import Kv exposing (Kv)
import LargeData exposing (LargeData)
import Quantity exposing (Quantity(..))
import SeqDict exposing (SeqDict)
import SeqSet exposing (SeqSet)
import Set exposing (Set)
import Time


type Value
    = IntValue Int
    | FloatValue Float
    | BoolValue Bool
    | CharValue Char
    | StringValue String
    | BytesValue Bytes
    | UnitValue
    | TupleValue (List Value)
    | RecordValue (List ( String, Value ))
      -- A custom type's variant, by its name, and what it holds.
    | VariantValue String (List Value)
    | ListValue (List Value)
      -- A collection with keys, and its entries in its own order.
    | EntriesValue Entries (List ( Value, Value ))
      -- A collection without keys, by its type's name.
    | ItemsValue String (List Value)
      -- A value that isn't looked into: what to say instead.
    | OpaqueValue String
      -- What a LargeData keeps, perhaps in a file. Reading it stops the program if the file is gone: see
      -- `withoutLargeData`.
    | LargeDataValue (() -> Value)
    | Lazy (() -> Value)
      -- Where in the Model the value is from: the fields that lead to it, the last first.
    | At (List String) Value


type Entries
    = DictEntries
    | SeqDictEntries


{-| A part of the Model that isn't what it was: the fields that lead to it, and it before and after.
-}
type alias Change =
    { path : List String, before : Value, after : Value }


{-| Functions of the program by name, such as "Main.displayUi", that can be called with any values. Nothing for those
that can't be made into what the function takes.
-}
type alias Calls =
    Dict String (List Value -> Maybe Value)


noCalls : Calls
noCalls =
    Dict.empty



-- FOR GENERATED CODE


{-| In place of what a LargeData kept, once that is gone.
-}
unavailable : Value
unavailable =
    OpaqueValue unavailableText


unavailableText : String
unavailableText =
    "not kept: LargeData from before the Model was last saved"



-- A VALUE WITH ITS TYPE AGAIN
-- LOOKING AT A VALUE
-- WHAT CHANGED
