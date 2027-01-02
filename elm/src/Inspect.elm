module Inspect exposing
    ( Calls
    , Change
    , Entries(..)
    , Read(..)
    , Show(..)
    , Value(..)
    , array
    , bool
    , byWire
    , changed
    , changesByWire
    , children
    , codeDeclarations
    , date
    , dict
    , fieldsOf
    , float
    , force
    , inField
    , int
    , interner
    , isUnavailable
    , json
    , kv
    , largeData
    , list
    , maybe
    , noCalls
    , opaque
    , order
    , posix
    , preview
    , quantity
    , readArray
    , readBool
    , readByWire
    , readBytes
    , readChar
    , readDate
    , readDict
    , readField
    , readFloat
    , readInt
    , readLargeData
    , readList
    , readMaybe
    , readNothing
    , readOrder
    , readPosix
    , readQuantity
    , readResult
    , readSeqDict
    , readSeqSet
    , readSet
    , readString
    , readTuple2
    , readTuple3
    , readUnit
    , readWith
    , refine
    , refineAll
    , rereadByWire
    , rereadField
    , result
    , seqDict
    , seqSet
    , set
    , string
    , unavailable
    , withRecordsMade
    , withoutLargeData
    )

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


{-| How to show an `a`, in a box: eco makes a copy of a function for each different function it
is given, and in a box it is only data (see ModelTree.Put).
-}
type Show a
    = Show (a -> Value)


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


{-| A placeholder: tools/wire writes the function for the type in the signature in its place.
-}
byWire : a -> Value
byWire _ =
    OpaqueValue "not built by tools/wire"


{-| A placeholder, as `byWire`, for a function that gives what differs between two records.
-}
changesByWire : a -> a -> List Change
changesByWire _ _ =
    []


{-| A placeholder, as `byWire`, for a function that makes a value of its type again.
-}
readByWire : Value -> Maybe a
readByWire _ =
    Nothing


{-| A placeholder, as `byWire`, for a function that makes a record again that was the first one, which is `At []`. What
didn't change is taken from that.
-}
rereadByWire : a -> Value -> Maybe a
rereadByWire _ _ =
    Nothing


{-| SkipHaltCheck: what is behind a `Lazy` is made from a value that is there, so it ends.

The value itself, not `Lazy` or `At`.
-}
force : Value -> Value
force value =
    case value of
        Lazy make ->
            force (make ())

        At _ found ->
            force found

        _ ->
            value


{-| SkipHaltCheck: a record has only so many in each other.

The value with the records in it, and in those, and the keys of collections made already, for when much of it
is looked at again and again: what is `Lazy` is made each time.
-}
withRecordsMade : Value -> Value
withRecordsMade value =
    let
        placed : Value -> Value
        placed made =
            case value of
                At path _ ->
                    At path made

                _ ->
                    made
    in
    case force value of
        RecordValue fields ->
            placed (RecordValue (List.map (Tuple.mapSecond withRecordsMade) fields))

        EntriesValue kind pairs ->
            placed (EntriesValue kind (List.map (Tuple.mapFirst withRecordsMade) pairs))

        made ->
            placed made


{-| What a text editor knows of the code in it isn't looked into, as it is never saved (WireGen.Generate), but
`update` uses it. The interpreter gets it as not built yet, which is what it starts as when the
Model is loaded: so what it is after a msg can't be compared.
-}
codeDeclarations : String
codeDeclarations =
    "CodeEditor.Declarations.Declarations"



-- FOR GENERATED CODE


opaque : String -> a -> Value
opaque name _ =
    OpaqueValue name


int : Int -> Value
int =
    IntValue


float : Float -> Value
float =
    FloatValue


bool : Bool -> Value
bool =
    BoolValue


string : String -> Value
string =
    StringValue


lazily : (a -> Value) -> a -> Value
lazily f a =
    Lazy (\() -> f a)


list : Show a -> List a -> Value
list (Show f) items =
    ListValue (List.map (lazily f) items)


array : Show a -> Array a -> Value
array (Show f) items =
    ItemsValue "Array" (List.map (lazily f) (Array.toList items))


set : Show a -> Set a -> Value
set (Show f) items =
    ItemsValue "Set" (List.map (lazily f) (Set.toList items))


seqSet : Show a -> SeqSet a -> Value
seqSet (Show f) items =
    ItemsValue "SeqSet" (List.map (lazily f) (SeqSet.toList items))


interner : Show a -> Interned.Interner a -> Value
interner _ _ =
    OpaqueValue "Interner"


entries : Entries -> (k -> Value) -> (v -> Value) -> List ( k, v ) -> Value
entries kind key value pairs =
    EntriesValue kind (List.map (\( k, v ) -> ( lazily key k, lazily value v )) pairs)


dict : Show k -> Show v -> Dict k v -> Value
dict (Show key) (Show value) items =
    entries DictEntries key value (Dict.toList items)


seqDict : Show k -> Show v -> SeqDict k v -> Value
seqDict (Show key) (Show value) items =
    entries SeqDictEntries key value (SeqDict.toList items)


{-| Only how many it has: its order differs between computers, and so would what is shown.
-}
kv : Show k -> Show v -> Kv k v -> Value
kv _ _ items =
    OpaqueValue ("Kv of " ++ String.fromInt (Kv.size items))


largeData : Show a -> LargeData a -> Value
largeData (Show f) data =
    LargeDataValue (\() -> f (LargeData.get data))


maybe : Show a -> Maybe a -> Value
maybe (Show f) value =
    case value of
        Just a ->
            VariantValue "Just" [ lazily f a ]

        Nothing ->
            VariantValue "Nothing" []


result : Show e -> Show a -> Result e a -> Value
result (Show error) (Show f) value =
    case value of
        Ok a ->
            VariantValue "Ok" [ lazily f a ]

        Err e ->
            VariantValue "Err" [ lazily error e ]


order : Order -> Value
order value =
    case value of
        LT ->
            VariantValue "LT" []

        EQ ->
            VariantValue "EQ" []

        GT ->
            VariantValue "GT" []


quantity : Show number -> Quantity number units -> Value
quantity (Show f) value =
    VariantValue "Quantity" [ f (Quantity.unwrap value) ]


posix : Time.Posix -> Value
posix time =
    VariantValue "Posix" [ IntValue (Time.posixToMillis time) ]


date : Date -> Value
date value =
    VariantValue "Date" [ StringValue (Date.toIsoString value) ]


json : Json.Encode.Value -> Value
json value =
    OpaqueValue (Json.Encode.encode 0 value)


changed : String -> Value -> Value -> Change
changed name before after =
    { path = [ name ], before = before, after = after }


inField : String -> List Change -> List Change
inField name changes =
    List.map (\change -> { change | path = name :: change.path }) changes


{-| In place of what a LargeData kept, once that is gone.
-}
unavailable : Value
unavailable =
    OpaqueValue unavailableText


unavailableText : String
unavailableText =
    "not kept: LargeData from before the Model was last saved"


isUnavailable : Value -> Bool
isUnavailable value =
    case value of
        OpaqueValue text ->
            text == unavailableText

        _ ->
            False


{-| SkipHaltCheck: a value has only so many inside each other.

The value without what its LargeData keep: after a snapshot of the Model is saved, the files of those
that aren't in it any more are gone.
-}
withoutLargeData : Value -> Value
withoutLargeData value =
    let
        all : List Value -> List Value
        all =
            List.map withoutLargeData
    in
    case value of
        LargeDataValue _ ->
            unavailable

        Lazy make ->
            Lazy (\() -> withoutLargeData (make ()))

        At path found ->
            At path (withoutLargeData found)

        TupleValue items ->
            TupleValue (all items)

        RecordValue fields ->
            RecordValue (List.map (Tuple.mapSecond withoutLargeData) fields)

        VariantValue name args ->
            VariantValue name (all args)

        ListValue items ->
            ListValue (all items)

        EntriesValue kind pairs ->
            EntriesValue kind (List.map (Tuple.mapBoth withoutLargeData withoutLargeData) pairs)

        ItemsValue name items ->
            ItemsValue name (all items)

        IntValue _ ->
            value

        FloatValue _ ->
            value

        BoolValue _ ->
            value

        CharValue _ ->
            value

        StringValue _ ->
            value

        BytesValue _ ->
            value

        UnitValue ->
            value

        OpaqueValue _ ->
            value



-- A VALUE WITH ITS TYPE AGAIN


{-| Makes an `a`, in a box as `Show`.
-}
type Read a
    = Read (Value -> Maybe a)


readWith : Read a -> Value -> Maybe a
readWith (Read read) value =
    read value


fieldsOf : Value -> Dict String Value
fieldsOf value =
    case force value of
        RecordValue fields ->
            Dict.fromList fields

        _ ->
            Dict.empty


readField : String -> Read a -> Dict String Value -> Maybe a
readField name read fields =
    Dict.get name fields |> Maybe.andThen (readWith read)


{-| A field of the record that is at `path` in the Model, where it was `before`: that one if it still is, as it can be
big, or hold what can't be made.
-}
rereadField : String -> List String -> a -> Read a -> Dict String Value -> Maybe a
rereadField name path before read fields =
    case Dict.get name fields of
        Just ((At found _) as value) ->
            if found == name :: path then
                Just before

            else
                readWith read value

        Just value ->
            readWith read value

        Nothing ->
            Nothing


{-| For a type that can't be made.
-}
readNothing : Value -> Maybe a
readNothing _ =
    Nothing


readUnit : Value -> Maybe ()
readUnit _ =
    Just ()


readInt : Value -> Maybe Int
readInt value =
    case force value of
        IntValue number ->
            Just number

        _ ->
            Nothing


readFloat : Value -> Maybe Float
readFloat value =
    case force value of
        FloatValue number ->
            Just number

        -- Written without a point in the code.
        IntValue number ->
            Just (toFloat number)

        _ ->
            Nothing


readBool : Value -> Maybe Bool
readBool value =
    case force value of
        BoolValue found ->
            Just found

        _ ->
            Nothing


readChar : Value -> Maybe Char
readChar value =
    case force value of
        CharValue char ->
            Just char

        _ ->
            Nothing


readString : Value -> Maybe String
readString value =
    case force value of
        StringValue text ->
            Just text

        _ ->
            Nothing


readBytes : Value -> Maybe Bytes
readBytes value =
    case force value of
        BytesValue bytes ->
            Just bytes

        _ ->
            Nothing


readTuple2 : Read a -> Read b -> Value -> Maybe ( a, b )
readTuple2 first second value =
    case force value of
        TupleValue [ a, b ] ->
            Maybe.map2 Tuple.pair (readWith first a) (readWith second b)

        _ ->
            Nothing


readTuple3 : Read a -> Read b -> Read c -> Value -> Maybe ( a, b, c )
readTuple3 first second third value =
    case force value of
        TupleValue [ a, b, c ] ->
            Maybe.map3 (\x y z -> ( x, y, z )) (readWith first a) (readWith second b) (readWith third c)

        _ ->
            Nothing


readItems : Read a -> List Value -> Maybe (List a)
readItems read items =
    readItemsHelp read items []


readItemsHelp : Read a -> List Value -> List a -> Maybe (List a)
readItemsHelp read items made =
    case items of
        item :: others ->
            case readWith read item of
                Just found ->
                    readItemsHelp read others (found :: made)

                Nothing ->
                    Nothing

        [] ->
            Just (List.reverse made)


readList : Read a -> Value -> Maybe (List a)
readList read value =
    case force value of
        ListValue items ->
            readItems read items

        _ ->
            Nothing


readArray : Read a -> Value -> Maybe (Array a)
readArray read value =
    case force value of
        ItemsValue _ items ->
            readItems read items |> Maybe.map Array.fromList

        _ ->
            Nothing


readSet : Read comparable -> Value -> Maybe (Set comparable)
readSet read value =
    readKeys read value |> Maybe.map Set.fromList


readSeqSet : Read a -> Value -> Maybe (SeqSet a)
readSeqSet read value =
    readKeys read value |> Maybe.map SeqSet.fromList


{-| The interpreter's SeqSet is a SeqDict.
-}
readKeys : Read a -> Value -> Maybe (List a)
readKeys read value =
    case force value of
        ItemsValue _ items ->
            readItems read items

        EntriesValue _ pairs ->
            readItems read (List.map Tuple.first pairs)

        _ ->
            Nothing


readDict : Read comparable -> Read v -> Value -> Maybe (Dict comparable v)
readDict key item value =
    readPairs key item value |> Maybe.map Dict.fromList


readSeqDict : Read k -> Read v -> Value -> Maybe (SeqDict k v)
readSeqDict key item value =
    readPairs key item value |> Maybe.map SeqDict.fromList


readPairs : Read k -> Read v -> Value -> Maybe (List ( k, v ))
readPairs key item value =
    case force value of
        EntriesValue _ pairs ->
            readPairsHelp key item pairs []

        _ ->
            Nothing


readPairsHelp : Read k -> Read v -> List ( Value, Value ) -> List ( k, v ) -> Maybe (List ( k, v ))
readPairsHelp key item pairs made =
    case pairs of
        ( k, v ) :: others ->
            case ( readWith key k, readWith item v ) of
                ( Just foundKey, Just found ) ->
                    readPairsHelp key item others (( foundKey, found ) :: made)

                _ ->
                    Nothing

        [] ->
            Just (List.reverse made)


readLargeData : Read a -> Value -> Maybe (LargeData a)
readLargeData read value =
    case force value of
        LargeDataValue contents ->
            readWith read (contents ()) |> Maybe.map LargeData.set

        _ ->
            Nothing


readMaybe : Read a -> Value -> Maybe (Maybe a)
readMaybe read value =
    case force value of
        VariantValue "Just" [ item ] ->
            readWith read item |> Maybe.map Just

        VariantValue "Nothing" [] ->
            Just Nothing

        _ ->
            Nothing


readResult : Read e -> Read a -> Value -> Maybe (Result e a)
readResult error read value =
    case force value of
        VariantValue "Ok" [ item ] ->
            readWith read item |> Maybe.map Ok

        VariantValue "Err" [ item ] ->
            readWith error item |> Maybe.map Err

        _ ->
            Nothing


readOrder : Value -> Maybe Order
readOrder value =
    case force value of
        VariantValue "LT" [] ->
            Just LT

        VariantValue "EQ" [] ->
            Just EQ

        VariantValue "GT" [] ->
            Just GT

        _ ->
            Nothing


readQuantity : Read number -> Value -> Maybe (Quantity number units)
readQuantity read value =
    case force value of
        VariantValue _ [ number ] ->
            readWith read number |> Maybe.map Quantity

        _ ->
            Nothing


readPosix : Value -> Maybe Time.Posix
readPosix value =
    case force value of
        VariantValue _ [ millis ] ->
            readInt millis |> Maybe.map Time.millisToPosix

        _ ->
            Nothing


readDate : Value -> Maybe Date
readDate value =
    case force value of
        VariantValue "Date" [ iso ] ->
            readString iso |> Maybe.andThen (\text -> Date.fromIsoString text |> Result.toMaybe)

        _ ->
            Nothing



-- LOOKING AT A VALUE


{-| What a value holds, each with its label: a field's name, an index, a key.
-}
children : Value -> List ( String, Value )
children value =
    case force value of
        RecordValue fields ->
            fields

        VariantValue _ args ->
            numbered 1 args

        TupleValue items ->
            numbered 1 items

        ListValue items ->
            numbered 0 items

        ItemsValue _ items ->
            numbered 0 items

        EntriesValue _ pairs ->
            List.map (\( key, item ) -> ( preview key, item )) pairs

        IntValue _ ->
            []

        FloatValue _ ->
            []

        BoolValue _ ->
            []

        CharValue _ ->
            []

        StringValue _ ->
            []

        BytesValue _ ->
            []

        UnitValue ->
            []

        OpaqueValue _ ->
            []

        LargeDataValue contents ->
            [ ( "value", Lazy contents ) ]

        Lazy _ ->
            []

        At _ _ ->
            []


numbered : Int -> List Value -> List ( String, Value )
numbered from items =
    List.indexedMap (\i item -> ( String.fromInt (from + i), item )) items


{-| A value on one line, written as in Elm, with `…` for what is too deep or too long.
-}
preview : Value -> String
preview value =
    previewTo 3 value


{-| SkipHaltCheck: a value has only so many tuples inside each other. For the others `depth` ends it.
-}
previewTo : Int -> Value -> String
previewTo depth value =
    case force value of
        IntValue number ->
            String.fromInt number

        FloatValue number ->
            String.fromFloat number

        BoolValue True ->
            "True"

        BoolValue False ->
            "False"

        CharValue char ->
            "'" ++ String.fromChar char ++ "'"

        StringValue text ->
            quoted text

        BytesValue bytes ->
            "<" ++ String.fromInt (Bytes.width bytes) ++ " bytes>"

        UnitValue ->
            "()"

        OpaqueValue name ->
            "<" ++ String.left previewLength name ++ ">"

        LargeDataValue _ ->
            "LargeData"

        TupleValue items ->
            inBrackets "( " " )" (List.map (previewTo (depth - 1)) items)

        RecordValue fields ->
            if depth <= 0 then
                "{…}"

            else
                inBrackets
                    "{ "
                    " }"
                    (List.map
                        (\( name, field ) -> name ++ " = " ++ previewTo (depth - 1) field)
                        (List.take previewItems fields)
                        ++ rest fields
                    )

        VariantValue name args ->
            if List.isEmpty args then
                name

            else if depth <= 0 then
                name ++ " …"

            else
                String.join " " (name :: List.map (\arg -> argument (previewTo (depth - 1) arg)) args)

        ListValue items ->
            if List.isEmpty items then
                "[]"

            else if depth <= 0 then
                "[…]"

            else
                inBrackets "[ " " ]" (List.map (previewTo (depth - 1)) (List.take previewItems items) ++ rest items)

        ItemsValue name items ->
            name ++ " (" ++ String.fromInt (List.length items) ++ ")"

        EntriesValue kind pairs ->
            entriesName kind ++ " (" ++ String.fromInt (List.length pairs) ++ ")"

        Lazy _ ->
            "…"

        At _ _ ->
            "…"


previewItems : Int
previewItems =
    8


previewLength : Int
previewLength =
    200


entriesName : Entries -> String
entriesName kind =
    case kind of
        DictEntries ->
            "Dict"

        SeqDictEntries ->
            "SeqDict"


rest : List a -> List String
rest items =
    if List.isEmpty (List.drop previewItems items) then
        []

    else
        [ "…" ]


inBrackets : String -> String -> List String -> String
inBrackets open close items =
    if List.isEmpty items then
        String.trim open ++ String.trim close

    else
        open ++ String.join ", " items ++ close


argument : String -> String
argument text =
    if
        String.contains " " text
            && not (List.any (\open -> String.startsWith open text) [ "\"", "[", "{", "( ", "<", "'" ])
            || String.startsWith "-" text
    then
        "(" ++ text ++ ")"

    else
        text


quoted : String -> String
quoted text =
    let
        short : String
        short =
            String.left previewLength text
    in
    "\""
        ++ (short |> String.replace "\\" "\\\\" |> String.replace "\"" "\\\"" |> String.replace "\n" "\\n")
        ++ (if String.length text > previewLength then
                "…\""

            else
                "\""
           )



-- WHAT CHANGED


{-| The changes, each followed down to the smallest parts that differ, leaving out what turns
out to be the same. A part that is too big to go through is given whole.
-}
refine : List Change -> List Change
refine =
    refineTo 1000


{-| `refine` that goes through big parts too, for a comparison that is only done once.
-}
refineAll : List Change -> List Change
refineAll =
    refineTo 200000


{-| Goes through the collections with at most this many items.
-}
refineTo : Int -> List Change -> List Change
refineTo most changes =
    List.foldl (\change found -> refineOne most 40 change found) [] changes |> List.reverse


refineOne : Int -> Int -> Change -> List Change -> List Change
refineOne most depth change found =
    let
        before : Value
        before =
            force change.before

        after : Value
        after =
            force change.after

        whole : List Change
        whole =
            { change | before = before, after = after } :: found

        parts : List ( String, Value ) -> List ( String, Value ) -> List Change
        parts old new =
            if depth <= 0 then
                whole

            else
                List.map2 (\( name, a ) ( _, b ) -> { path = change.path ++ [ name ], before = a, after = b }) old new
                    |> List.foldl (refineOne most (depth - 1)) found

        sameShape : Bool
        sameShape =
            case ( before, after ) of
                ( RecordValue _, RecordValue _ ) ->
                    True

                ( TupleValue _, TupleValue _ ) ->
                    True

                ( VariantValue a _, VariantValue b _ ) ->
                    a == b

                ( ListValue a, ListValue b ) ->
                    sameLength most a b

                ( ItemsValue _ a, ItemsValue _ b ) ->
                    sameLength most a b

                ( EntriesValue _ a, EntriesValue _ b ) ->
                    sameLength most a b
                        && List.map (\( key, _ ) -> keyText key) a
                        == List.map (\( key, _ ) -> keyText key) b

                _ ->
                    False
    in
    if sameShape then
        case ( before, after ) of
            ( RecordValue old, RecordValue new ) ->
                -- The interpreter has the fields in another order.
                parts old (inOrderOf old new)

            _ ->
                parts (children before) (children after)

    else if depth > 0 then
        case ( before, after ) of
            ( EntriesValue _ old, EntriesValue _ new ) ->
                case entryChanges most change.path old new of
                    Just changes ->
                        List.foldl (refineOne most (depth - 1)) found changes

                    Nothing ->
                        whole

            _ ->
                if sameLeaf before after then
                    found

                else
                    whole

    else if sameLeaf before after then
        found

    else
        whole


inOrderOf : List ( String, Value ) -> List ( String, Value ) -> List ( String, Value )
inOrderOf old new =
    if List.map Tuple.first old == List.map Tuple.first new then
        new

    else
        let
            byName : Dict String Value
            byName =
                Dict.fromList new
        in
        List.map (\( name, _ ) -> ( name, Dict.get name byName |> Maybe.withDefault (OpaqueValue "not there") )) old


{-| What differs between two collections with keys, key by key, when they are small enough.
-}
entryChanges : Int -> List String -> List ( Value, Value ) -> List ( Value, Value ) -> Maybe (List Change)
entryChanges most path old new =
    if List.isEmpty (List.drop most old) && List.isEmpty (List.drop most new) then
        let
            keyed : List ( Value, Value ) -> Dict String ( String, Value )
            keyed pairs =
                List.map (\( key, item ) -> ( keyText key, ( preview key, item ) )) pairs |> Dict.fromList

            before : Dict String ( String, Value )
            before =
                keyed old

            after : Dict String ( String, Value )
            after =
                keyed new

            missing : Value
            missing =
                OpaqueValue "not there"
        in
        if Dict.size before == List.length old && Dict.size after == List.length new then
            Dict.toList (Dict.union before after)
                |> List.map
                    (\( key, ( name, _ ) ) ->
                        { path = path ++ [ name ]
                        , before = Dict.get key before |> Maybe.map Tuple.second |> Maybe.withDefault missing
                        , after = Dict.get key after |> Maybe.map Tuple.second |> Maybe.withDefault missing
                        }
                    )
                |> Just

        else
            Nothing

    else
        Nothing


{-| SkipHaltCheck: a value has only so many inside each other.

A key as text, the same for the same key: the interpreter has a record's fields in another order.
-}
keyText : Value -> String
keyText key =
    let
        all : List Value -> String
        all items =
            List.map keyText items |> String.join ","
    in
    case force key of
        RecordValue fields ->
            "{"
                ++ (List.map (\( name, field ) -> name ++ "=" ++ keyText field) fields |> List.sort |> String.join ",")
                ++ "}"

        TupleValue items ->
            "(" ++ all items ++ ")"

        ListValue items ->
            "[" ++ all items ++ "]"

        VariantValue name args ->
            name ++ "(" ++ all args ++ ")"

        StringValue text ->
            text

        _ ->
            preview key


{-| Whether two lists have as many items, and few enough to compare one by one.
-}
sameLength : Int -> List a -> List b -> Bool
sameLength most a b =
    List.isEmpty (List.drop most a) && List.length a == List.length b


sameLeaf : Value -> Value -> Bool
sameLeaf before after =
    case ( before, after ) of
        ( IntValue a, IntValue b ) ->
            a == b

        ( FloatValue a, FloatValue b ) ->
            a == b

        -- The interpreter doesn't know types: a whole number can be an Int where the program has a Float.
        ( IntValue a, FloatValue b ) ->
            toFloat a == b

        ( FloatValue a, IntValue b ) ->
            a == toFloat b

        ( BoolValue a, BoolValue b ) ->
            a == b

        ( CharValue a, CharValue b ) ->
            a == b

        ( StringValue a, StringValue b ) ->
            a == b

        ( BytesValue a, BytesValue b ) ->
            a == b

        ( UnitValue, UnitValue ) ->
            True

        ( OpaqueValue a, OpaqueValue b ) ->
            a == b

        ( LargeDataValue _, LargeDataValue _ ) ->
            -- Not compared, as that would read them.
            True

        ( OpaqueValue name, _ ) ->
            name == codeDeclarations || name == unavailableText

        ( _, OpaqueValue name ) ->
            name == unavailableText

        _ ->
            False
