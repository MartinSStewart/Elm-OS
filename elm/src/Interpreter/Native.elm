module Interpreter.Native exposing (access, describe, equal, hasUnavailable, isCoreModule, isUnavailable, look, native, operator, toInspect)

{-| What the interpreter doesn't run as Elm code: the functions elm/core has in JavaScript or C++,
and a few that would be slow to interpret. Also looking into the running program's values.
-}

import Array exposing (Array)
import Bitwise
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Date exposing (Date)
import Dict exposing (Dict)
import FlatArray exposing (FlatArray)
import Fonts
import Inspect
import Interpreter.Types
import Json.Decode
import Json.Encode
import LargeData
import SourceCode
import TrueType
import Wire


{-| Modules that may use kernel code.
-}
isCoreModule : String -> Bool
isCoreModule name =
    String.startsWith "Elm.Kernel." name
        || List.member
            name
            [ "Array"
            , "Basics"
            , "Bitwise"
            , "Bytes"
            , "Bytes.Decode"
            , "Bytes.Encode"
            , "Char"
            , "Debug"
            , "Dict"
            , "FlatArray"
            , "Hash"
            , "Interned"
            , "Json.Decode"
            , "Json.Encode"
            , "Kv"
            , "LargeData"
            , "List"
            , "Maybe"
            , "Parser"
            , "Parser.Advanced"
            , "Result"
            , "SeqDict"
            , "SeqSet"
            , "Set"
            , "String"
            , "Time"
            , "Tuple"
            ]



-- THE RUNNING PROGRAM'S VALUES


{-| The value, with what it is made of still `Shared`.
-}
look : Interpreter.Types.Value -> Interpreter.Types.Value
look value =
    case value of
        Interpreter.Types.Shared shared ->
            case Inspect.force shared of
                Inspect.IntValue number ->
                    Interpreter.Types.Int number

                Inspect.FloatValue number ->
                    Interpreter.Types.Float number

                Inspect.BoolValue bool ->
                    Interpreter.Types.Bool bool

                Inspect.CharValue char ->
                    Interpreter.Types.Char char

                Inspect.StringValue string ->
                    Interpreter.Types.String string

                Inspect.BytesValue bytes ->
                    Interpreter.Types.Bytes bytes

                Inspect.UnitValue ->
                    Interpreter.Types.Unit

                Inspect.TupleValue items ->
                    Interpreter.Types.Tuple (List.map Interpreter.Types.Shared items)

                Inspect.RecordValue fields ->
                    Interpreter.Types.Record
                        (List.map (\( name, field ) -> ( name, fieldOf name shared field )) fields |> Dict.fromList)

                Inspect.VariantValue "Date" [ Inspect.StringValue iso ] ->
                    Date.fromIsoString iso |> Result.map dateValue |> Result.withDefault value

                Inspect.VariantValue name arguments ->
                    Interpreter.Types.Variant name (List.map Interpreter.Types.Shared arguments)

                Inspect.ListValue items ->
                    Interpreter.Types.List (List.map Interpreter.Types.Shared items)

                Inspect.EntriesValue Inspect.DictEntries pairs ->
                    dictFromSorted (List.map (Tuple.mapBoth Interpreter.Types.Shared Interpreter.Types.Shared) pairs)

                Inspect.EntriesValue Inspect.SeqDictEntries pairs ->
                    Interpreter.Types.Variant seqDictName
                        [ Interpreter.Types.List
                            (List.map
                                (\( key, item ) ->
                                    Interpreter.Types.Tuple
                                        [ Interpreter.Types.Shared key, Interpreter.Types.Shared item ]
                                )
                                pairs
                            )
                        ]

                Inspect.ItemsValue "Set" items ->
                    Interpreter.Types.Variant setName
                        [ dictFromSorted
                            (List.map (\item -> ( Interpreter.Types.Shared item, Interpreter.Types.Unit )) items)
                        ]

                Inspect.ItemsValue "SeqSet" items ->
                    Interpreter.Types.Variant seqDictName
                        [ Interpreter.Types.List
                            (List.map
                                (\item ->
                                    Interpreter.Types.Tuple [ Interpreter.Types.Shared item, Interpreter.Types.Unit ]
                                )
                                items
                            )
                        ]

                Inspect.ItemsValue _ items ->
                    Interpreter.Types.Array (List.map Interpreter.Types.Shared items |> Array.fromList)

                (Inspect.OpaqueValue name) as opaque ->
                    if name == Inspect.codeDeclarations then
                        Interpreter.Types.Variant "NotBuilt" []

                    else
                        Interpreter.Types.Shared opaque

                Inspect.LargeDataValue contents ->
                    Interpreter.Types.Variant "LargeData" [ Interpreter.Types.Shared (Inspect.Lazy contents) ]

                (Inspect.Lazy _) as lazy ->
                    -- `force` gave something else.
                    Interpreter.Types.Shared lazy

                (Inspect.At _ _) as placed ->
                    -- So here.
                    Interpreter.Types.Shared placed

        _ ->
            value


fieldOf : String -> Inspect.Value -> Inspect.Value -> Interpreter.Types.Value
fieldOf name record value =
    case record of
        Inspect.At path _ ->
            Interpreter.Types.Shared (Inspect.At (name :: path) value)

        _ ->
            Interpreter.Types.Shared value


dateValue : Date -> Interpreter.Types.Value
dateValue date =
    Interpreter.Types.Variant "RD" [ Interpreter.Types.Int (Date.toRataDie date) ]


{-| A record's field, without making a Dict of a record of the running program.
-}
access : String -> Interpreter.Types.Value -> Maybe Interpreter.Types.Value
access name value =
    case value of
        Interpreter.Types.Record fields ->
            Dict.get name fields

        Interpreter.Types.Shared shared ->
            case Inspect.force shared of
                Inspect.RecordValue fields ->
                    findField name fields |> Maybe.map (fieldOf name shared)

                _ ->
                    Nothing

        _ ->
            Nothing


findField : String -> List ( String, Inspect.Value ) -> Maybe Inspect.Value
findField name fields =
    case fields of
        ( field, value ) :: rest ->
            if field == name then
                Just value

            else
                findField name rest

        [] ->
            Nothing


seqDictName : String
seqDictName =
    "SeqDict_elm_builtin"


setName : String
setName =
    "Set_elm_builtin"


nodeName : String
nodeName =
    "RBNode_elm_builtin"


emptyName : String
emptyName =
    "RBEmpty_elm_builtin"


emptyDict : Interpreter.Types.Value
emptyDict =
    Interpreter.Types.Variant emptyName []


{-| A tree as elm/core's Dict has, of entries in order: each half of those left goes under the
middle one. All black but the lowest level, which is as full as it gets.
-}
dictFromSorted : List ( Interpreter.Types.Value, Interpreter.Types.Value ) -> Interpreter.Types.Value
dictFromSorted pairs =
    let
        entries : Array ( Interpreter.Types.Value, Interpreter.Types.Value )
        entries =
            Array.fromList pairs

        levels : Int -> Int
        levels count =
            if count <= 0 then
                0

            else
                1 + levels (count // 2)

        depth : Int
        depth =
            levels (Array.length entries)

        isFull : Bool
        isFull =
            2 ^ depth - 1 == Array.length entries

        tree : Int -> Int -> Int -> Interpreter.Types.Value
        tree level from to =
            if from >= to then
                emptyDict

            else
                let
                    middle : Int
                    middle =
                        from + (to - from) // 2
                in
                case Array.get middle entries of
                    Just ( key, value ) ->
                        Interpreter.Types.Variant nodeName
                            [ Interpreter.Types.Variant
                                (if level == depth && not isFull then
                                    "Red"

                                 else
                                    "Black"
                                )
                                []
                            , key
                            , value
                            , tree (level + 1) from middle
                            , tree (level + 1) (middle + 1) to
                            ]

                    Nothing ->
                        emptyDict
    in
    tree 1 0 (Array.length entries)


{-| SkipHaltCheck: a value has only so many inside each other, and `look` doesn't add any.
-}
dictPairs :
    Interpreter.Types.Value
    -> List ( Interpreter.Types.Value, Interpreter.Types.Value )
    -> List ( Interpreter.Types.Value, Interpreter.Types.Value )
dictPairs tree after =
    case look tree of
        Interpreter.Types.Variant _ [ _, key, value, left, right ] ->
            dictPairs left (( key, value ) :: dictPairs right after)

        _ ->
            after


{-| SkipHaltCheck: a value has only so many inside each other.

The value as the Msgs tab (Replay.elm) shows it.
-}
toInspect : Interpreter.Types.Value -> Inspect.Value
toInspect value =
    let
        lazily : Interpreter.Types.Value -> Inspect.Value
        lazily item =
            case item of
                Interpreter.Types.Shared shared ->
                    shared

                _ ->
                    Inspect.Lazy (\() -> toInspect item)
    in
    case value of
        Interpreter.Types.Shared shared ->
            shared

        Interpreter.Types.Int number ->
            Inspect.IntValue number

        Interpreter.Types.Float number ->
            Inspect.FloatValue number

        Interpreter.Types.Bool bool ->
            Inspect.BoolValue bool

        Interpreter.Types.Char char ->
            Inspect.CharValue char

        Interpreter.Types.String string ->
            Inspect.StringValue string

        Interpreter.Types.Bytes bytes ->
            Inspect.BytesValue bytes

        Interpreter.Types.Unit ->
            Inspect.UnitValue

        Interpreter.Types.Tuple items ->
            Inspect.TupleValue (List.map lazily items)

        Interpreter.Types.Record fields ->
            Inspect.RecordValue (Dict.toList fields |> List.map (Tuple.mapSecond lazily))

        Interpreter.Types.List items ->
            Inspect.ListValue (List.map lazily items)

        Interpreter.Types.Array items ->
            Inspect.ItemsValue "Array" (Array.toList items |> List.map lazily)

        Interpreter.Types.Function function _ ->
            Inspect.OpaqueValue (describe function)

        Interpreter.Types.Variant name arguments ->
            if name == nodeName || name == emptyName then
                Inspect.EntriesValue Inspect.DictEntries (dictPairs value [] |> List.map (Tuple.mapBoth lazily lazily))

            else if name == setName then
                case arguments of
                    [ dict ] ->
                        Inspect.ItemsValue "Set" (dictPairs dict [] |> List.map (\( key, _ ) -> lazily key))

                    _ ->
                        Inspect.VariantValue name (List.map lazily arguments)

            else if name == seqDictName then
                Inspect.EntriesValue Inspect.SeqDictEntries (List.map (Tuple.mapBoth lazily lazily) (seqPairs value))

            else if name == "RD" then
                Inspect.VariantValue "Date"
                    (List.map
                        (\days ->
                            Inspect.StringValue
                                (toInt days |> Result.withDefault 0 |> Date.fromRataDie |> Date.toIsoString)
                        )
                        arguments
                    )

            else if name == "LargeData" then
                case arguments of
                    [ contents ] ->
                        Inspect.LargeDataValue (\() -> toInspect contents)

                    _ ->
                        Inspect.VariantValue name (List.map lazily arguments)

            else if String.startsWith "Json" name && isJson name then
                Inspect.OpaqueValue (toJson value |> Json.Encode.encode 0)

            else
                Inspect.VariantValue name (List.map lazily arguments)


describe : Interpreter.Types.Function -> String
describe function =
    case function of
        Interpreter.Types.Closure { name } ->
            if name == "" then
                "function"

            else
                name

        Interpreter.Types.Builtin builtin ->
            builtin.name

        Interpreter.Types.Constructor name _ ->
            name

        Interpreter.Types.RecordConstructor _ ->
            "record constructor"


seqPairs : Interpreter.Types.Value -> List ( Interpreter.Types.Value, Interpreter.Types.Value )
seqPairs value =
    case look value of
        Interpreter.Types.Variant _ [ pairs ] ->
            case look pairs of
                Interpreter.Types.List items ->
                    List.filterMap pairOf items

                _ ->
                    []

        _ ->
            []


pairOf : Interpreter.Types.Value -> Maybe ( Interpreter.Types.Value, Interpreter.Types.Value )
pairOf value =
    case look value of
        Interpreter.Types.Tuple [ first, second ] ->
            Just ( first, second )

        _ ->
            Nothing


{-| Whether it is what a LargeData kept that is gone, or something worked out from that.
-}
isUnavailable : Interpreter.Types.Value -> Bool
isUnavailable value =
    case look value of
        Interpreter.Types.Shared shared ->
            Inspect.isUnavailable shared

        _ ->
            False


{-| `isUnavailable`, or something in it is: not looked for in what is still Shared.
-}
hasUnavailable : Interpreter.Types.Value -> Bool
hasUnavailable value =
    case value of
        Interpreter.Types.Tuple items ->
            List.any hasUnavailable items

        Interpreter.Types.List items ->
            List.any hasUnavailable items

        Interpreter.Types.Variant _ items ->
            List.any hasUnavailable items

        Interpreter.Types.Record fields ->
            List.any hasUnavailable (Dict.values fields)

        _ ->
            isUnavailable value



-- COMPARING


{-| SkipHaltCheck: a value has only so many inside each other, and `look` doesn't add any.
-}
equal : Interpreter.Types.Value -> Interpreter.Types.Value -> Bool
equal left right =
    case ( look left, look right ) of
        ( Interpreter.Types.Int a, Interpreter.Types.Int b ) ->
            a == b

        ( Interpreter.Types.Int a, Interpreter.Types.Float b ) ->
            toFloat a == b

        ( Interpreter.Types.Float a, Interpreter.Types.Int b ) ->
            a == toFloat b

        ( Interpreter.Types.Float a, Interpreter.Types.Float b ) ->
            a == b

        ( Interpreter.Types.Bool a, Interpreter.Types.Bool b ) ->
            a == b

        ( Interpreter.Types.Char a, Interpreter.Types.Char b ) ->
            a == b

        ( Interpreter.Types.String a, Interpreter.Types.String b ) ->
            a == b

        ( Interpreter.Types.Bytes a, Interpreter.Types.Bytes b ) ->
            a == b

        ( Interpreter.Types.Unit, Interpreter.Types.Unit ) ->
            True

        ( Interpreter.Types.Tuple a, Interpreter.Types.Tuple b ) ->
            allEqual a b

        ( Interpreter.Types.List a, Interpreter.Types.List b ) ->
            allEqual a b

        ( Interpreter.Types.Array a, Interpreter.Types.Array b ) ->
            Array.length a == Array.length b && allEqual (Array.toList a) (Array.toList b)

        ( Interpreter.Types.Record a, Interpreter.Types.Record b ) ->
            allEqual (Dict.values a) (Dict.values b)

        ( (Interpreter.Types.Variant a aArguments) as aTree, (Interpreter.Types.Variant b bArguments) as bTree ) ->
            if a == nodeName || b == nodeName then
                let
                    items : Interpreter.Types.Value -> List Interpreter.Types.Value
                    items tree =
                        dictPairs tree [] |> List.concatMap (\( key, value ) -> [ key, value ])
                in
                allEqual (items aTree) (items bTree)

            else
                a == b && allEqual aArguments bArguments

        ( Interpreter.Types.Shared a, Interpreter.Types.Shared b ) ->
            -- Not looked into: at least the same text.
            Inspect.preview a == Inspect.preview b

        _ ->
            False


allEqual : List Interpreter.Types.Value -> List Interpreter.Types.Value -> Bool
allEqual left right =
    case left of
        a :: restLeft ->
            case right of
                b :: restRight ->
                    equal a b && allEqual restLeft restRight

                [] ->
                    False

        [] ->
            List.isEmpty right


{-| SkipHaltCheck: a value has only so many inside each other, and `look` doesn't add any.
-}
order : Interpreter.Types.Value -> Interpreter.Types.Value -> Result String Order
order left right =
    case ( look left, look right ) of
        ( Interpreter.Types.Int a, Interpreter.Types.Int b ) ->
            Ok (compare a b)

        ( Interpreter.Types.Int a, Interpreter.Types.Float b ) ->
            Ok (compare (toFloat a) b)

        ( Interpreter.Types.Float a, Interpreter.Types.Int b ) ->
            Ok (compare a (toFloat b))

        ( Interpreter.Types.Float a, Interpreter.Types.Float b ) ->
            Ok (compare a b)

        ( Interpreter.Types.Char a, Interpreter.Types.Char b ) ->
            Ok (compare a b)

        ( Interpreter.Types.String a, Interpreter.Types.String b ) ->
            Ok (compare a b)

        ( Interpreter.Types.Tuple a, Interpreter.Types.Tuple b ) ->
            orderAll a b

        ( Interpreter.Types.List a, Interpreter.Types.List b ) ->
            orderAll a b

        _ ->
            Err "These two can't be compared"


orderAll : List Interpreter.Types.Value -> List Interpreter.Types.Value -> Result String Order
orderAll left right =
    case ( left, right ) of
        ( a :: restLeft, b :: restRight ) ->
            case order a b of
                Ok EQ ->
                    orderAll restLeft restRight

                other ->
                    other

        ( [], [] ) ->
            Ok EQ

        ( [], _ :: _ ) ->
            Ok LT

        ( _ :: _, [] ) ->
            Ok GT



-- THE FUNCTIONS


operator : String -> Maybe Interpreter.Types.Native
operator symbol =
    Dict.get symbol operators


operators : Dict String Interpreter.Types.Native
operators =
    List.filterMap
        (\( symbol, name ) ->
            Dict.get name natives |> Maybe.map (\found -> ( symbol, { found | name = "(" ++ symbol ++ ")" } ))
        )
        [ ( "+", "Elm.Kernel.Basics.add" )
        , ( "-", "Elm.Kernel.Basics.sub" )
        , ( "*", "Elm.Kernel.Basics.mul" )
        , ( "/", "Elm.Kernel.Basics.fdiv" )
        , ( "//", "Elm.Kernel.Basics.idiv" )
        , ( "^", "Elm.Kernel.Basics.pow" )
        , ( "==", "Elm.Kernel.Utils.equal" )
        , ( "/=", "Elm.Kernel.Utils.notEqual" )
        , ( "<", "Elm.Kernel.Utils.lt" )
        , ( ">", "Elm.Kernel.Utils.gt" )
        , ( "<=", "Elm.Kernel.Utils.le" )
        , ( ">=", "Elm.Kernel.Utils.ge" )
        , ( "++", "Elm.Kernel.Utils.append" )
        , ( "::", "Elm.Kernel.List.cons" )
        ]
        |> Dict.fromList


{-| The function by its module and name, if it is one of these.
-}
native : String -> Maybe Interpreter.Types.Native
native name =
    Dict.get name natives


natives : Dict String Interpreter.Types.Native
natives =
    (basics
        ++ utils
        ++ bitwise
        ++ strings
        ++ chars
        ++ lists
        ++ arrays
        ++ pairsOfKeys
        ++ bytesFunctions
        ++ jsonFunctions
        ++ others
    )
        |> List.map (\item -> ( item.name, item ))
        |> Dict.fromList


wrong : String -> Result String a
wrong what =
    Err ("Expected " ++ what)


one : String -> (Interpreter.Types.Value -> Result String Interpreter.Types.Value) -> Interpreter.Types.Native
one name run =
    { name = name
    , arity = 1
    , run =
        \arguments ->
            case arguments of
                [ a ] ->
                    run (look a)

                _ ->
                    wrong "1 argument"
    }


two :
    String
    -> (Interpreter.Types.Value -> Interpreter.Types.Value -> Result String Interpreter.Types.Value)
    -> Interpreter.Types.Native
two name run =
    { name = name
    , arity = 2
    , run =
        \arguments ->
            case arguments of
                [ a, b ] ->
                    run a b

                _ ->
                    wrong "2 arguments"
    }


three :
    String
    ->
        (Interpreter.Types.Value
         -> Interpreter.Types.Value
         -> Interpreter.Types.Value
         -> Result String Interpreter.Types.Value
        )
    -> Interpreter.Types.Native
three name run =
    { name = name
    , arity = 3
    , run =
        \arguments ->
            case arguments of
                [ a, b, c ] ->
                    run a b c

                _ ->
                    wrong "3 arguments"
    }


toInt : Interpreter.Types.Value -> Result String Int
toInt value =
    case look value of
        Interpreter.Types.Int number ->
            Ok number

        Interpreter.Types.Float number ->
            -- A whole number the interpreter took for a Float
            Ok (round number)

        _ ->
            wrong "an Int"


number_ : Interpreter.Types.Value -> Result String Float
number_ value =
    case look value of
        Interpreter.Types.Int number ->
            Ok (toFloat number)

        Interpreter.Types.Float number ->
            Ok number

        _ ->
            wrong "a number"


toText : Interpreter.Types.Value -> Result String String
toText value =
    case look value of
        Interpreter.Types.String string ->
            Ok string

        _ ->
            wrong "a String"


toChar : Interpreter.Types.Value -> Result String Char
toChar value =
    case look value of
        Interpreter.Types.Char char ->
            Ok char

        _ ->
            wrong "a Char"


toBool : Interpreter.Types.Value -> Result String Bool
toBool value =
    case look value of
        Interpreter.Types.Bool bool ->
            Ok bool

        _ ->
            wrong "a Bool"


toItems : Interpreter.Types.Value -> Result String (List Interpreter.Types.Value)
toItems value =
    case look value of
        Interpreter.Types.List items ->
            Ok items

        _ ->
            wrong "a List"


toArray : Interpreter.Types.Value -> Result String (Array Interpreter.Types.Value)
toArray value =
    case look value of
        Interpreter.Types.Array items ->
            Ok items

        _ ->
            wrong "an Array"


toBytes : Interpreter.Types.Value -> Result String Bytes
toBytes value =
    case look value of
        Interpreter.Types.Bytes bytes ->
            Ok bytes

        _ ->
            wrong "Bytes"


all : (Interpreter.Types.Value -> Result String a) -> List Interpreter.Types.Value -> Result String (List a)
all convert values =
    allHelp convert values []


allHelp :
    (Interpreter.Types.Value -> Result String a)
    -> List Interpreter.Types.Value
    -> List a
    -> Result String (List a)
allHelp convert values found =
    case values of
        value :: rest ->
            case convert value of
                Ok converted ->
                    allHelp convert rest (converted :: found)

                Err problem ->
                    Err problem

        [] ->
            Ok (List.reverse found)


maybe : Maybe Interpreter.Types.Value -> Interpreter.Types.Value
maybe value =
    case value of
        Just a ->
            Interpreter.Types.Variant "Just" [ a ]

        Nothing ->
            Interpreter.Types.Variant "Nothing" []


arithmetic : String -> (Int -> Int -> Int) -> (Float -> Float -> Float) -> Interpreter.Types.Native
arithmetic name ints floats =
    two ("Elm.Kernel.Basics." ++ name)
        (\left right ->
            case look left of
                Interpreter.Types.Int a ->
                    case look right of
                        Interpreter.Types.Int b ->
                            Ok (Interpreter.Types.Int (ints a b))

                        Interpreter.Types.Float b ->
                            Ok (Interpreter.Types.Float (floats (toFloat a) b))

                        _ ->
                            wrong "a number"

                Interpreter.Types.Float a ->
                    Result.map (\b -> Interpreter.Types.Float (floats a b)) (number_ right)

                _ ->
                    wrong "a number"
        )


ofFloat : String -> (Float -> Interpreter.Types.Value) -> Interpreter.Types.Native
ofFloat name run =
    one ("Elm.Kernel.Basics." ++ name) (\value -> Result.map run (number_ value))


float : (Float -> Float) -> Float -> Interpreter.Types.Value
float run value =
    Interpreter.Types.Float (run value)


{-| Of an Int, which the interpreter can have where the program has a Float: itself.
-}
toWhole : String -> (Float -> Int) -> Interpreter.Types.Native
toWhole name run =
    one ("Elm.Kernel.Basics." ++ name)
        (\value ->
            case value of
                Interpreter.Types.Int _ ->
                    Ok value

                _ ->
                    Result.map (\number -> Interpreter.Types.Int (run number)) (number_ value)
        )


basics : List Interpreter.Types.Native
basics =
    [ arithmetic "add" (+) (+)
    , arithmetic "sub" (-) (-)
    , arithmetic "mul" (*) (*)
    , arithmetic "pow" (^) (^)
    , two
        "Elm.Kernel.Basics.fdiv"
        (\a b -> Result.map2 (\x y -> Interpreter.Types.Float (x / y)) (number_ a) (number_ b))
    , two "Elm.Kernel.Basics.idiv" (\a b -> Result.map2 (\x y -> Interpreter.Types.Int (x // y)) (toInt a) (toInt b))
    , two "Elm.Kernel.Basics.modBy"
        (\a b ->
            case ( toInt a, toInt b ) of
                ( Ok 0, _ ) ->
                    Err "modBy 0 stops the program"

                ( Ok by, Ok number ) ->
                    Ok (Interpreter.Types.Int (modBy by number))

                _ ->
                    wrong "an Int"
        )
    , two
        "Elm.Kernel.Basics.remainderBy"
        (\a b -> Result.map2 (\x y -> Interpreter.Types.Int (remainderBy x y)) (toInt a) (toInt b))
    , one "Basics.negate"
        (\value ->
            case value of
                Interpreter.Types.Int number ->
                    Ok (Interpreter.Types.Int -number)

                _ ->
                    Result.map (\number -> Interpreter.Types.Float -number) (number_ value)
        )
    , one "Elm.Kernel.Basics.toFloat" (\value -> Result.map Interpreter.Types.Float (number_ value))
    , toWhole "round" round
    , toWhole "floor" floor
    , toWhole "ceiling" ceiling
    , toWhole "truncate" truncate
    , one "Elm.Kernel.Basics.not" (\value -> Result.map (\bool -> Interpreter.Types.Bool (not bool)) (toBool value))
    , two "Elm.Kernel.Basics.and" (\a b -> Result.map2 (\x y -> Interpreter.Types.Bool (x && y)) (toBool a) (toBool b))
    , two "Elm.Kernel.Basics.or" (\a b -> Result.map2 (\x y -> Interpreter.Types.Bool (x || y)) (toBool a) (toBool b))
    , two "Elm.Kernel.Basics.xor" (\a b -> Result.map2 (\x y -> Interpreter.Types.Bool (xor x y)) (toBool a) (toBool b))
    , ofFloat "sqrt" (float sqrt)
    , ofFloat "log" (float (logBase e))
    , ofFloat "cos" (float cos)
    , ofFloat "sin" (float sin)
    , ofFloat "tan" (float tan)
    , ofFloat "acos" (float acos)
    , ofFloat "asin" (float asin)
    , ofFloat "atan" (float atan)
    , two
        "Elm.Kernel.Basics.atan2"
        (\a b -> Result.map2 (\x y -> Interpreter.Types.Float (atan2 x y)) (number_ a) (number_ b))
    , ofFloat "isNaN" (\number -> Interpreter.Types.Bool (isNaN number))
    , ofFloat "isInfinite" (\number -> Interpreter.Types.Bool (isInfinite number))
    , { name = "Elm.Kernel.Basics.e", arity = 0, run = \_ -> Ok (Interpreter.Types.Float e) }
    , { name = "Elm.Kernel.Basics.pi", arity = 0, run = \_ -> Ok (Interpreter.Types.Float pi) }
    ]


comparison : String -> (Order -> Bool) -> Interpreter.Types.Native
comparison name holds =
    two ("Elm.Kernel.Utils." ++ name) (\a b -> Result.map (\found -> Interpreter.Types.Bool (holds found)) (order a b))


utils : List Interpreter.Types.Native
utils =
    [ two "Elm.Kernel.Utils.equal" (\a b -> Ok (Interpreter.Types.Bool (equal a b)))
    , two "Elm.Kernel.Utils.notEqual" (\a b -> Ok (Interpreter.Types.Bool (not (equal a b))))
    , comparison "lt" (\found -> found == LT)
    , comparison "gt" (\found -> found == GT)
    , comparison "le" (\found -> found /= GT)
    , comparison "ge" (\found -> found /= LT)
    , two "Elm.Kernel.Utils.compare"
        (\a b ->
            Result.map
                (\found ->
                    case found of
                        LT ->
                            Interpreter.Types.Variant "LT" []

                        EQ ->
                            Interpreter.Types.Variant "EQ" []

                        GT ->
                            Interpreter.Types.Variant "GT" []
                )
                (order a b)
        )
    , two "Elm.Kernel.Utils.append"
        (\a b ->
            case look a of
                Interpreter.Types.String left ->
                    Result.map (\right -> Interpreter.Types.String (left ++ right)) (toText b)

                Interpreter.Types.List left ->
                    Result.map (\right -> Interpreter.Types.List (left ++ right)) (toItems b)

                _ ->
                    wrong "a String or a List"
        )
    ]


bits : String -> (Int -> Int -> Int) -> Interpreter.Types.Native
bits name run =
    two
        ("Elm.Kernel.Bitwise." ++ name)
        (\a b -> Result.map2 (\x y -> Interpreter.Types.Int (run x y)) (toInt a) (toInt b))


bitwise : List Interpreter.Types.Native
bitwise =
    [ bits "and" Bitwise.and
    , bits "or" Bitwise.or
    , bits "xor" Bitwise.xor
    , bits "shiftLeftBy" Bitwise.shiftLeftBy
    , bits "shiftRightBy" Bitwise.shiftRightBy
    , bits "shiftRightZfBy" Bitwise.shiftRightZfBy
    , one
        "Elm.Kernel.Bitwise.complement"
        (\value -> Result.map (\number -> Interpreter.Types.Int (Bitwise.complement number)) (toInt value))
    ]


ofText : String -> (String -> Interpreter.Types.Value) -> Interpreter.Types.Native
ofText name run =
    one name (\value -> Result.map run (toText value))


ofTexts : String -> (String -> String -> Interpreter.Types.Value) -> Interpreter.Types.Native
ofTexts name run =
    two name (\a b -> Result.map2 run (toText a) (toText b))


textList : List String -> Interpreter.Types.Value
textList texts =
    Interpreter.Types.List (List.map Interpreter.Types.String texts)


strings : List Interpreter.Types.Native
strings =
    [ ofText "Elm.Kernel.String.length" (\text -> Interpreter.Types.Int (String.length text))
    , ofText "Elm.Kernel.String.reverse" (\text -> Interpreter.Types.String (String.reverse text))
    , ofTexts "Elm.Kernel.String.append" (\a b -> Interpreter.Types.String (a ++ b))
    , ofTexts "String.split" (\separator text -> textList (String.split separator text))
    , two
        "String.join"
        (\separator texts ->
            Result.map2
                (\a b -> Interpreter.Types.String (String.join a b))
                (toText separator)
                (Result.andThen (all toText) (toItems texts))
        )
    , one
        "String.concat"
        (\texts ->
            Result.map
                (\parts -> Interpreter.Types.String (String.concat parts))
                (Result.andThen (all toText) (toItems texts))
        )
    , ofText "Elm.Kernel.String.words" (\text -> textList (String.words text))
    , ofText "Elm.Kernel.String.lines" (\text -> textList (String.lines text))
    , three
        "Elm.Kernel.String.slice"
        (\from to text ->
            Result.map3 (\a b c -> Interpreter.Types.String (String.slice a b c)) (toInt from) (toInt to) (toText text)
        )
    , ofTexts "Elm.Kernel.String.contains" (\a b -> Interpreter.Types.Bool (String.contains a b))
    , ofTexts "Elm.Kernel.String.startsWith" (\a b -> Interpreter.Types.Bool (String.startsWith a b))
    , ofTexts "Elm.Kernel.String.endsWith" (\a b -> Interpreter.Types.Bool (String.endsWith a b))
    , ofTexts
        "Elm.Kernel.String.indexes"
        (\a b -> Interpreter.Types.List (List.map Interpreter.Types.Int (String.indexes a b)))
    , ofText "Elm.Kernel.String.toUpper" (\text -> Interpreter.Types.String (String.toUpper text))
    , ofText "Elm.Kernel.String.toLower" (\text -> Interpreter.Types.String (String.toLower text))
    , ofText "Elm.Kernel.String.trim" (\text -> Interpreter.Types.String (String.trim text))
    , ofText "Elm.Kernel.String.trimLeft" (\text -> Interpreter.Types.String (String.trimLeft text))
    , ofText "Elm.Kernel.String.trimRight" (\text -> Interpreter.Types.String (String.trimRight text))
    , ofText "Elm.Kernel.String.toInt" (\text -> maybe (Maybe.map Interpreter.Types.Int (String.toInt text)))
    , ofText "Elm.Kernel.String.toFloat" (\text -> maybe (Maybe.map Interpreter.Types.Float (String.toFloat text)))
    , one "Elm.Kernel.String.fromNumber"
        (\value ->
            case value of
                Interpreter.Types.Int number ->
                    Ok (Interpreter.Types.String (String.fromInt number))

                _ ->
                    Result.map (\number -> Interpreter.Types.String (String.fromFloat number)) (number_ value)
        )
    , one
        "Elm.Kernel.String.fromList"
        (\items ->
            Result.map
                (\characters -> Interpreter.Types.String (String.fromList characters))
                (Result.andThen (all toChar) (toItems items))
        )
    , ofText "String.toList" (\text -> Interpreter.Types.List (List.map Interpreter.Types.Char (String.toList text)))
    , two
        "Elm.Kernel.String.cons"
        (\first rest -> Result.map2 (\a b -> Interpreter.Types.String (String.cons a b)) (toChar first) (toText rest))
    , ofText "Elm.Kernel.String.uncons"
        (\text ->
            String.uncons text
                |> Maybe.map
                    (\( first, rest ) ->
                        Interpreter.Types.Tuple [ Interpreter.Types.Char first, Interpreter.Types.String rest ]
                    )
                |> maybe
        )
    , two
        "String.repeat"
        (\count text -> Result.map2 (\a b -> Interpreter.Types.String (String.repeat a b)) (toInt count) (toText text))
    ]


chars : List Interpreter.Types.Native
chars =
    [ one
        "Elm.Kernel.Char.toCode"
        (\value -> Result.map (\char -> Interpreter.Types.Int (Char.toCode char)) (toChar value))
    , one
        "Elm.Kernel.Char.fromCode"
        (\value -> Result.map (\code -> Interpreter.Types.Char (Char.fromCode code)) (toInt value))
    , one
        "Elm.Kernel.Char.toUpper"
        (\value -> Result.map (\char -> Interpreter.Types.Char (Char.toUpper char)) (toChar value))
    , one
        "Elm.Kernel.Char.toLower"
        (\value -> Result.map (\char -> Interpreter.Types.Char (Char.toLower char)) (toChar value))
    , one
        "Elm.Kernel.Char.toLocaleUpper"
        (\value -> Result.map (\char -> Interpreter.Types.Char (Char.toUpper char)) (toChar value))
    , one
        "Elm.Kernel.Char.toLocaleLower"
        (\value -> Result.map (\char -> Interpreter.Types.Char (Char.toLower char)) (toChar value))
    ]


lists : List Interpreter.Types.Native
lists =
    [ two
        "Elm.Kernel.List.cons"
        (\first rest -> Result.map (\items -> Interpreter.Types.List (first :: items)) (toItems rest))
    , one "List.length" (\value -> Result.map (\items -> Interpreter.Types.Int (List.length items)) (toItems value))
    , one "List.reverse" (\value -> Result.map (\items -> Interpreter.Types.List (List.reverse items)) (toItems value))
    , two
        "List.take"
        (\count value ->
            Result.map2 (\n items -> Interpreter.Types.List (List.take n items)) (toInt count) (toItems value)
        )
    , two
        "List.drop"
        (\count value ->
            Result.map2 (\n items -> Interpreter.Types.List (List.drop n items)) (toInt count) (toItems value)
        )
    , two
        "List.range"
        (\from to ->
            Result.map2
                (\a b -> Interpreter.Types.List (List.map Interpreter.Types.Int (List.range a b)))
                (toInt from)
                (toInt to)
        )
    , two "List.repeat" (\count value -> Result.map (\n -> Interpreter.Types.List (List.repeat n value)) (toInt count))
    , two
        "List.member"
        (\item value -> Result.map (\items -> Interpreter.Types.Bool (List.any (equal item) items)) (toItems value))
    , one
        "List.concat"
        (\value ->
            Result.map
                (\parts -> Interpreter.Types.List (List.concat parts))
                (Result.andThen (all toItems) (toItems value))
        )

    -- Pairs of a key and an item, by their keys: what List.sortBy needs.
    , one "Elm.Kernel.Shim.sortPairs"
        (\value ->
            Result.andThen (all (\pair -> Result.fromMaybe "Expected a pair" (pairOf pair))) (toItems value)
                |> Result.map
                    (\pairs ->
                        List.sortWith (\( a, _ ) ( b, _ ) -> Result.withDefault EQ (order a b)) pairs
                            |> List.map Tuple.second
                            |> Interpreter.Types.List
                    )
        )
    ]


{-| An Array or a FlatArray: both are `Array` here.
-}
arrays : List Interpreter.Types.Native
arrays =
    [ one
        "Elm.Kernel.Shim.arrayFromList"
        (\value -> Result.map (\items -> Interpreter.Types.Array (Array.fromList items)) (toItems value))
    , one
        "Elm.Kernel.Shim.arrayToList"
        (\value -> Result.map (\items -> Interpreter.Types.List (Array.toList items)) (toArray value))
    , one
        "Elm.Kernel.Shim.arrayLength"
        (\value -> Result.map (\items -> Interpreter.Types.Int (Array.length items)) (toArray value))
    , two
        "Elm.Kernel.Shim.arrayGet"
        (\index value -> Result.map2 (\i items -> maybe (Array.get i items)) (toInt index) (toArray value))
    , three
        "Elm.Kernel.Shim.arraySet"
        (\index item value ->
            Result.map2 (\i items -> Interpreter.Types.Array (Array.set i item items)) (toInt index) (toArray value)
        )
    , two
        "Elm.Kernel.Shim.arrayPush"
        (\item value -> Result.map (\items -> Interpreter.Types.Array (Array.push item items)) (toArray value))
    , two
        "Elm.Kernel.Shim.arrayAppend"
        (\a b -> Result.map2 (\x y -> Interpreter.Types.Array (Array.append x y)) (toArray a) (toArray b))
    , three
        "Elm.Kernel.Shim.arraySlice"
        (\from to value ->
            Result.map3
                (\a b items -> Interpreter.Types.Array (Array.slice a b items))
                (toInt from)
                (toInt to)
                (toArray value)
        )
    ]


{-| A SeqDict's entries: a List of pairs, in the order they were put in.
-}
pairsOfKeys : List Interpreter.Types.Native
pairsOfKeys =
    let
        find : Interpreter.Types.Value -> List Interpreter.Types.Value -> Maybe Interpreter.Types.Value
        find key pairs =
            case pairs of
                pair :: rest ->
                    case pairOf pair of
                        Just ( candidate, item ) ->
                            if equal key candidate then
                                Just item

                            else
                                find key rest

                        Nothing ->
                            find key rest

                [] ->
                    Nothing

        hasKey : Interpreter.Types.Value -> Interpreter.Types.Value -> Bool
        hasKey key pair =
            case pairOf pair of
                Just ( candidate, _ ) ->
                    equal key candidate

                Nothing ->
                    False

        -- SkipHaltCheck: a tree has only so many inside each other, and `look` doesn't add any.
        findInDict : Interpreter.Types.Value -> Interpreter.Types.Value -> Result String Interpreter.Types.Value
        findInDict key tree =
            case look tree of
                Interpreter.Types.Variant _ [ _, nodeKey, item, left, right ] ->
                    case order key nodeKey of
                        Ok LT ->
                            findInDict key left

                        Ok EQ ->
                            Ok (maybe (Just item))

                        Ok GT ->
                            findInDict key right

                        Err problem ->
                            Err problem

                Interpreter.Types.Variant _ [] ->
                    Ok (maybe Nothing)

                _ ->
                    wrong "a Dict"
    in
    [ two "Elm.Kernel.Shim.pairsGet" (\key value -> Result.map (\pairs -> maybe (find key pairs)) (toItems value))
    , three "Elm.Kernel.Shim.pairsInsert"
        (\key item value ->
            Result.map
                (\pairs ->
                    let
                        new : Interpreter.Types.Value
                        new =
                            Interpreter.Types.Tuple [ key, item ]
                    in
                    if List.any (hasKey key) pairs then
                        Interpreter.Types.List
                            (List.map
                                (\pair ->
                                    case pairOf pair of
                                        Just ( candidate, _ ) ->
                                            if equal key candidate then
                                                Interpreter.Types.Tuple [ candidate, item ]

                                            else
                                                pair

                                        Nothing ->
                                            pair
                                )
                                pairs
                            )

                    else
                        Interpreter.Types.List (pairs ++ [ new ])
                )
                (toItems value)
        )
    , two
        "Elm.Kernel.Shim.pairsRemove"
        (\key value ->
            Result.map
                (\pairs -> Interpreter.Types.List (List.filter (\pair -> not (hasKey key pair)) pairs))
                (toItems value)
        )
    , two "Dict.get" findInDict
    , one
        "Dict.toList"
        (\value ->
            Ok
                (Interpreter.Types.List
                    (dictPairs value [] |> List.map (\( key, item ) -> Interpreter.Types.Tuple [ key, item ]))
                )
        )
    ]



-- BYTES AND JSON


bytesFunctions : List Interpreter.Types.Native
bytesFunctions =
    let
        endian : Interpreter.Types.Value -> Bytes.Endianness
        endian value =
            case look value of
                Interpreter.Types.Variant "BE" _ ->
                    Bytes.BE

                _ ->
                    Bytes.LE

        at : Int -> Bytes.Decode.Decoder a -> Bytes -> Maybe a
        at offset decoder bytes =
            if offset > Bytes.width bytes then
                Nothing

            else
                Bytes.Decode.decode (Bytes.Decode.bytes offset |> Bytes.Decode.andThen (\_ -> decoder)) bytes

        write : String -> (Interpreter.Types.Value -> Result String Bytes.Encode.Encoder) -> Interpreter.Types.Native
        write name encoder =
            one
                ("Elm.Kernel.Shim.write" ++ name)
                (\value -> Result.map (\made -> Interpreter.Types.Bytes (Bytes.Encode.encode made)) (encoder value))

        writeEndian :
            String
            -> (Bytes.Endianness -> Interpreter.Types.Value -> Result String Bytes.Encode.Encoder)
            -> Interpreter.Types.Native
        writeEndian name encoder =
            two
                ("Elm.Kernel.Shim.write" ++ name)
                (\order_ value ->
                    Result.map
                        (\made -> Interpreter.Types.Bytes (Bytes.Encode.encode made))
                        (encoder (endian order_) value)
                )

        read : String -> (Bytes.Endianness -> Bytes.Decode.Decoder Interpreter.Types.Value) -> Interpreter.Types.Native
        read name decoder =
            { name = "Elm.Kernel.Shim.read" ++ name
            , arity = 3
            , run =
                \arguments ->
                    case arguments of
                        [ order_, bytes, offset ] ->
                            Result.map2
                                (\data from -> maybe (at from (decoder (endian order_)) data))
                                (toBytes bytes)
                                (toInt offset)

                        _ ->
                            wrong "3 arguments"
            }

        int : Bytes.Decode.Decoder Int -> Bytes.Decode.Decoder Interpreter.Types.Value
        int =
            Bytes.Decode.map Interpreter.Types.Int
    in
    [ one
        "Elm.Kernel.Bytes.width"
        (\value -> Result.map (\bytes -> Interpreter.Types.Int (Bytes.width bytes)) (toBytes value))
    , one
        "Bytes.Encode.getStringWidth"
        (\value -> Result.map (\text -> Interpreter.Types.Int (Bytes.Encode.getStringWidth text)) (toText value))
    , write "I8" (\value -> Result.map Bytes.Encode.signedInt8 (toInt value))
    , write "U8" (\value -> Result.map Bytes.Encode.unsignedInt8 (toInt value))
    , writeEndian "I16" (\order_ value -> Result.map (Bytes.Encode.signedInt16 order_) (toInt value))
    , writeEndian "U16" (\order_ value -> Result.map (Bytes.Encode.unsignedInt16 order_) (toInt value))
    , writeEndian "I32" (\order_ value -> Result.map (Bytes.Encode.signedInt32 order_) (toInt value))
    , writeEndian "U32" (\order_ value -> Result.map (Bytes.Encode.unsignedInt32 order_) (toInt value))
    , writeEndian "F32" (\order_ value -> Result.map (Bytes.Encode.float32 order_) (number_ value))
    , writeEndian "F64" (\order_ value -> Result.map (Bytes.Encode.float64 order_) (number_ value))
    , write "String" (\value -> Result.map Bytes.Encode.string (toText value))
    , write
        "All"
        (\value ->
            Result.map
                (\parts -> Bytes.Encode.sequence (List.map Bytes.Encode.bytes parts))
                (Result.andThen (all toBytes) (toItems value))
        )
    , read "I8" (\_ -> int Bytes.Decode.signedInt8)
    , read "U8" (\_ -> int Bytes.Decode.unsignedInt8)
    , read "I16" (\order_ -> int (Bytes.Decode.signedInt16 order_))
    , read "U16" (\order_ -> int (Bytes.Decode.unsignedInt16 order_))
    , read "I32" (\order_ -> int (Bytes.Decode.signedInt32 order_))
    , read "U32" (\order_ -> int (Bytes.Decode.unsignedInt32 order_))
    , read "F32" (\order_ -> Bytes.Decode.map Interpreter.Types.Float (Bytes.Decode.float32 order_))
    , read "F64" (\order_ -> Bytes.Decode.map Interpreter.Types.Float (Bytes.Decode.float64 order_))
    , three "Elm.Kernel.Shim.readBytes"
        (\count bytes offset ->
            Result.map3
                (\length data from ->
                    maybe (Maybe.map Interpreter.Types.Bytes (at from (Bytes.Decode.bytes length) data))
                )
                (toInt count)
                (toBytes bytes)
                (toInt offset)
        )
    , three "Elm.Kernel.Shim.readString"
        (\count bytes offset ->
            Result.map3
                (\length data from ->
                    maybe (Maybe.map Interpreter.Types.String (at from (Bytes.Decode.string length) data))
                )
                (toInt count)
                (toBytes bytes)
                (toInt offset)
        )
    ]


isJson : String -> Bool
isJson name =
    List.member name [ "JsonNull", "JsonBool", "JsonNumber", "JsonString", "JsonArray", "JsonObject" ]


{-| SkipHaltCheck: the JSON it reads has only so many values inside each other.
-}
fromJson : Json.Decode.Decoder Interpreter.Types.Value
fromJson =
    Json.Decode.oneOf
        [ Json.Decode.map
            (\text -> Interpreter.Types.Variant "JsonString" [ Interpreter.Types.String text ])
            Json.Decode.string
        , Json.Decode.map
            (\number -> Interpreter.Types.Variant "JsonNumber" [ Interpreter.Types.Int number ])
            Json.Decode.int
        , Json.Decode.map
            (\number -> Interpreter.Types.Variant "JsonNumber" [ Interpreter.Types.Float number ])
            Json.Decode.float
        , Json.Decode.map
            (\bool -> Interpreter.Types.Variant "JsonBool" [ Interpreter.Types.Bool bool ])
            Json.Decode.bool
        , Json.Decode.null (Interpreter.Types.Variant "JsonNull" [])
        , Json.Decode.map
            (\items -> Interpreter.Types.Variant "JsonArray" [ Interpreter.Types.List items ])
            (Json.Decode.list (Json.Decode.lazy (\() -> fromJson)))
        , Json.Decode.map
            (\pairs ->
                Interpreter.Types.Variant "JsonObject"
                    [ Interpreter.Types.List
                        (List.map
                            (\( key, item ) -> Interpreter.Types.Tuple [ Interpreter.Types.String key, item ])
                            pairs
                        )
                    ]
            )
            (Json.Decode.keyValuePairs (Json.Decode.lazy (\() -> fromJson)))
        ]


{-| SkipHaltCheck: a value has only so many inside each other, and `look` doesn't add any.
-}
toJson : Interpreter.Types.Value -> Json.Encode.Value
toJson value =
    case look value of
        Interpreter.Types.Variant "JsonString" [ text ] ->
            Json.Encode.string (Result.withDefault "" (toText text))

        Interpreter.Types.Variant "JsonNumber" [ number ] ->
            case look number of
                Interpreter.Types.Int int ->
                    Json.Encode.int int

                other ->
                    Json.Encode.float (Result.withDefault 0 (number_ other))

        Interpreter.Types.Variant "JsonBool" [ bool ] ->
            Json.Encode.bool (Result.withDefault False (toBool bool))

        Interpreter.Types.Variant "JsonArray" [ items ] ->
            Json.Encode.list toJson (Result.withDefault [] (toItems items))

        Interpreter.Types.Variant "JsonObject" [ pairs ] ->
            Json.Encode.object
                (Result.withDefault [] (toItems pairs)
                    |> List.filterMap pairOf
                    |> List.map (\( key, item ) -> ( Result.withDefault "" (toText key), toJson item ))
                )

        Interpreter.Types.Shared (Inspect.OpaqueValue text) ->
            -- One of the program's own (Inspect.json).
            Json.Decode.decodeString Json.Decode.value text |> Result.withDefault Json.Encode.null

        _ ->
            Json.Encode.null


jsonFunctions : List Interpreter.Types.Native
jsonFunctions =
    let
        parse : String -> Interpreter.Types.Value
        parse text =
            case Json.Decode.decodeString fromJson text of
                Ok tree ->
                    Interpreter.Types.Variant "Ok" [ tree ]

                Err error ->
                    Interpreter.Types.Variant "Err" [ Interpreter.Types.String (Json.Decode.errorToString error) ]
    in
    [ ofText "Elm.Kernel.Shim.parseJson" parse
    , one "Elm.Kernel.Shim.jsonTree"
        (\value ->
            case value of
                Interpreter.Types.Shared (Inspect.OpaqueValue text) ->
                    case Json.Decode.decodeString fromJson text of
                        Ok tree ->
                            Ok tree

                        Err _ ->
                            wrong "JSON"

                _ ->
                    Ok value
        )
    , two
        "Elm.Kernel.Shim.encodeJson"
        (\indent value ->
            Result.map (\spaces -> Interpreter.Types.String (Json.Encode.encode spaces (toJson value))) (toInt indent)
        )
    ]


others : List Interpreter.Types.Native
others =
    [ one "Elm.Kernel.Shim.largeDataGet"
        (\value ->
            case look value of
                Interpreter.Types.Variant "LargeData" [ contents ] ->
                    Ok contents

                found ->
                    if isUnavailable found then
                        Ok found

                    else
                        Err "This isn't a LargeData"
        )
    , one "Elm.Kernel.Shim.largeDataSet" (\value -> Ok (Interpreter.Types.Variant "LargeData" [ value ]))
    , ofText "Elm.Kernel.Shim.assetBytes"
        (\key ->
            Interpreter.Types.Shared (Inspect.Lazy (\() -> Inspect.BytesValue (LargeData.get (Wire.assetAsSaved key))))
        )
    , { name = "SourceCode.sourceCode"
      , arity = 0
      , run =
            \_ ->
                Ok
                    (Interpreter.Types.Shared
                        (Inspect.seqDict
                            (Inspect.Show Inspect.string)
                            (Inspect.Show Inspect.string)
                            SourceCode.sourceCode
                        )
                    )
      }
    , two
        "Fonts.sized"
        (\file size ->
            Result.map2 (\file_ size_ -> sizedValue (Fonts.sized file_ size_)) (toFontFile file) (toInt size)
        )
    , two
        "Fonts.glyph"
        (\font code -> Result.map2 (\font_ code_ -> glyphValue (Fonts.glyph font_ code_)) (toSized font) (toInt code))
    , one "Fonts.advances" (\file -> Result.map (\file_ -> flatArrayValue (Fonts.advances file_)) (toFontFile file))
    , one
        "Fonts.asciiKerning"
        (\file -> Result.map (\file_ -> flatArrayValue (Fonts.asciiKerning file_)) (toFontFile file))
    , one "Fonts.has"
        (\value ->
            case value of
                Interpreter.Types.Char char ->
                    Ok (Interpreter.Types.Bool (Fonts.has char))

                _ ->
                    wrong "a Char"
        )
    , one "Fonts.ascent" (\size -> Result.map (\size_ -> Interpreter.Types.Int (Fonts.ascent size_)) (toInt size))
    , one "Fonts.descent" (\size -> Result.map (\size_ -> Interpreter.Types.Int (Fonts.descent size_)) (toInt size))
    , { name = "Fonts.underline", arity = 0, run = \_ -> Ok (lineValue Fonts.underline) }
    , { name = "Fonts.strikethrough", arity = 0, run = \_ -> Ok (lineValue Fonts.strikethrough) }
    , ofText "Date.fromIsoString"
        (\text ->
            case Date.fromIsoString text of
                Ok date ->
                    Interpreter.Types.Variant "Ok" [ dateValue date ]

                Err problem ->
                    Interpreter.Types.Variant "Err" [ Interpreter.Types.String problem ]
        )
    , one "Debug.toString" (\value -> Ok (Interpreter.Types.String (Inspect.preview (toInspect value))))
    , two "Debug.log" (\_ value -> Ok value)
    , one "Debug.todo" (\_ -> Err "Debug.todo stops the program")
    , one
        "Eco.Crash.crash"
        (\value -> Result.andThen (\text -> Err ("The program stops itself: " ++ text)) (toText value))
    ]



-- FONTS


{-| Reading a font's file one step at a time would take minutes.
-}
toFontFile : Interpreter.Types.Value -> Result String Fonts.File
toFontFile value =
    case look value of
        Interpreter.Types.Variant "Regular" [] ->
            Ok Fonts.Regular

        Interpreter.Types.Variant "Bold" [] ->
            Ok Fonts.Bold

        Interpreter.Types.Variant "Italic" [] ->
            Ok Fonts.Italic

        Interpreter.Types.Variant "BoldItalic" [] ->
            Ok Fonts.BoldItalic

        Interpreter.Types.Variant "Chinese" [] ->
            Ok Fonts.Chinese

        Interpreter.Types.Variant "Korean" [] ->
            Ok Fonts.Korean

        _ ->
            wrong "a Fonts.File"


fontFileValue : Fonts.File -> Interpreter.Types.Value
fontFileValue file =
    let
        name : String
        name =
            case file of
                Fonts.Regular ->
                    "Regular"

                Fonts.Bold ->
                    "Bold"

                Fonts.Italic ->
                    "Italic"

                Fonts.BoldItalic ->
                    "BoldItalic"

                Fonts.Chinese ->
                    "Chinese"

                Fonts.Korean ->
                    "Korean"
    in
    Interpreter.Types.Variant name []


{-| Without the glyphs it keeps, which only `Fonts.glyph` looks at.
-}
sizedValue : Fonts.Sized -> Interpreter.Types.Value
sizedValue font =
    Interpreter.Types.Record
        (Dict.fromList [ ( "file", fontFileValue font.file ), ( "size", Interpreter.Types.Int font.size ) ])


toSized : Interpreter.Types.Value -> Result String Fonts.Sized
toSized value =
    case ( access "file" value, access "size" value ) of
        ( Just file, Just size ) ->
            Result.map2 Fonts.sized (toFontFile file) (toInt size)

        _ ->
            wrong "a Fonts.Sized"


glyphValue : Fonts.Glyph -> Interpreter.Types.Value
glyphValue glyph =
    numbersValue
        [ ( "key", glyph.key )
        , ( "left", glyph.left )
        , ( "top", glyph.top )
        , ( "width", glyph.width )
        , ( "height", glyph.height )
        , ( "advance", glyph.advance )
        , ( "copies", glyph.copies )
        ]


lineValue : TrueType.Line -> Interpreter.Types.Value
lineValue line =
    numbersValue [ ( "middle", line.middle ), ( "thickness", line.thickness ) ]


flatArrayValue : FlatArray Int -> Interpreter.Types.Value
flatArrayValue numbers =
    FlatArray.toList numbers |> List.map Interpreter.Types.Int |> Array.fromList |> Interpreter.Types.Array


numbersValue : List ( String, Int ) -> Interpreter.Types.Value
numbersValue fields =
    List.map (\( name, number ) -> ( name, Interpreter.Types.Int number )) fields
        |> Dict.fromList
        |> Interpreter.Types.Record
