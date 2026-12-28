module Interpreter.Types exposing
    ( Code
    , Expression
    , Function(..)
    , LetPart(..)
    , Loop(..)
    , Native
    , Node(..)
    , Pattern(..)
    , Region
    , Scope
    , Value(..)
    )

{-| What the interpreter (Interpreter.Machine) works on: the code, made from the parsed source by
Interpreter.Syntax, and the values it gives.
-}

import Array exposing (Array)
import Bytes exposing (Bytes)
import Dict exposing (Dict)
import Inspect


type Value
    = Int Int
    | Float Float
    | Bool Bool
    | Char Char
    | String String
    | Bytes Bytes
    | Unit
    | Tuple (List Value)
    | Record (Dict String Value)
      -- A custom type's variant. Those of a Dict too: elm/core's own code works on them.
    | Variant String (List Value)
    | List (List Value)
    | Array (Array Value)
      -- With the arguments it has so far, the last one first.
    | Function Function (List Value)
      -- One the running program made, such as a part of its Model: only looked into as far as the
      -- code does.
    | Shared Inspect.Value


type Function
    = Closure
        { -- "Paint.onClick", or "" for one without a name.
          name : String
        , code : Code
        , scope : Scope
        , -- The functions of the `let` it is from, which can call each other.
          siblings : List ( String, Code )

        -- For the functions of List that are called the most: running their code takes many times the steps.
        , loop : Maybe Loop
        }
    | Builtin Native
    | Constructor String Int
    | RecordConstructor (List String)


type Loop
    = -- Gives what the function gives for each: `List.map` and `List.map2`
      MapLoop
    | -- `List.foldl`, and `List.foldr` from the end
      FoldLoop
    | FoldFromEndLoop
    | FilterLoop
    | AnyLoop


type alias Native =
    { name : String, arity : Int, run : List Value -> Result String Value }


{-| A function, and where it is in the text: the line it starts on.
-}
type alias Code =
    { module_ : String, row : Int, parameters : List Pattern, body : Expression }


type alias Scope =
    { locals : Dict String Value

    -- Whether this is the call being looked at, whose expressions' values are kept.
    , isOpened : Bool
    }


type alias Region =
    { row : Int, column : Int, endRow : Int, endColumn : Int }


type alias Expression =
    { region : Region, node : Node }


type Node
    = Literal Value
    | Local String
      -- Its module, its name in that, and both, such as "Paint.onClick"
    | Global { module_ : String, name : String, fullName : String }
    | Lambda Code
    | Call Expression (List Expression)
    | Operator Native Expression Expression
    | And Expression Expression
    | Or Expression Expression
    | If Expression Expression Expression
    | Let (List LetPart) Expression
    | Case Expression (List ( Pattern, Expression ))
    | Access Expression String
    | Update Expression (List ( String, Expression ))
    | RecordOf (List ( String, Expression ))
    | TupleOf (List Expression)
    | ListOf (List Expression)
    | Broken String


type LetPart
    = LetValue Pattern Expression
      -- Functions that call each other, or one
    | LetFunctions (List ( String, Code ))


type Pattern
    = Anything
    | Named String
    | Fields (List String)
    | Alias Pattern String
    | TuplePattern (List Pattern)
    | ListPattern (List Pattern)
    | ConsPattern Pattern Pattern
    | VariantPattern String (List Pattern)
    | LiteralPattern Value
