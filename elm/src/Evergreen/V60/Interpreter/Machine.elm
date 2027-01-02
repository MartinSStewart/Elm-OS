module Evergreen.V60.Interpreter.Machine exposing (..)

{-| Runs Elm code a little at a time. What it is doing is a value, as everything in Elm, so it can
do some steps for each frame, and the rest of Elm OS keeps running meanwhile.
-}

import Dict exposing (Dict)
import Evergreen.V60.Interpreter.Program
import Evergreen.V60.Interpreter.Types


type alias Machine =
    { program : Evergreen.V60.Interpreter.Program.Program
    , status : Status
    , steps : Int
    , opened : Opened

    -- The code whose expressions are looked at: the function's of `open`.
    , home : Maybe Evergreen.V60.Interpreter.Types.Code

    -- The function whose calls are kept, for `find`, and those calls in the order they were made.
    , wanted : Maybe String
    , found : Dict Int Found
    }


type Status
    = Running State
    | Finished Evergreen.V60.Interpreter.Types.Value
      -- Why it can't go on
    | Stuck String


{-| A function and what it is called with.
-}
type alias Call =
    { function : Evergreen.V60.Interpreter.Types.Value, arguments : List Evergreen.V60.Interpreter.Types.Value }


{-| A call, and what it gave if it is done.
-}
type alias Found =
    { call : Call, result : Maybe Evergreen.V60.Interpreter.Types.Value }


{-| An expression by where it is in its module's text.
-}
type alias Key =
    ( ( Int, Int ), ( Int, Int ) )


{-| What was seen of the call that is looked at. A function written inside it has the values of its first call.
-}
type alias Opened =
    { values : Dict Key Evergreen.V60.Interpreter.Types.Value

    -- The calls it makes, by where the function called is.
    , calls : Dict Key Call

    -- The calls of each function written inside it, such as the one it gives `List.map`: the last first.
    , inner : Dict Key (List Call)
    }


type State
    = Evaluate Evergreen.V60.Interpreter.Types.Expression Evergreen.V60.Interpreter.Types.Scope Next
    | Give Evergreen.V60.Interpreter.Types.Value Next
    | Apply Evergreen.V60.Interpreter.Types.Value (List Evergreen.V60.Interpreter.Types.Value) Next
    | Paused Pause


{-| What to do with a value once there is one.
-}
type Next
    = Done
    | Note Key Next
    | ArgumentsOf (List Evergreen.V60.Interpreter.Types.Expression) Evergreen.V60.Interpreter.Types.Scope Key Next
    | ArgumentsLeft Evergreen.V60.Interpreter.Types.Value (List Evergreen.V60.Interpreter.Types.Expression) Evergreen.V60.Interpreter.Types.Scope (List Evergreen.V60.Interpreter.Types.Value) Key Next
    | ApplyRest (List Evergreen.V60.Interpreter.Types.Value) Next
      -- The same after a body that is looked at, which gave a function: what its last call is called with.
    | ApplyRestSeen Evergreen.V60.Interpreter.Types.Expression (List Evergreen.V60.Interpreter.Types.Value) Next
    | OperatorRight Evergreen.V60.Interpreter.Types.Native Evergreen.V60.Interpreter.Types.Expression Evergreen.V60.Interpreter.Types.Scope Next
    | OperatorBoth Evergreen.V60.Interpreter.Types.Native Evergreen.V60.Interpreter.Types.Value Next
    | AndRight Evergreen.V60.Interpreter.Types.Expression Evergreen.V60.Interpreter.Types.Scope Next
    | OrRight Evergreen.V60.Interpreter.Types.Expression Evergreen.V60.Interpreter.Types.Scope Next
    | Branch Evergreen.V60.Interpreter.Types.Expression Evergreen.V60.Interpreter.Types.Expression Evergreen.V60.Interpreter.Types.Scope Next
    | Bind Evergreen.V60.Interpreter.Types.Pattern (List Evergreen.V60.Interpreter.Types.LetPart) Evergreen.V60.Interpreter.Types.Expression Evergreen.V60.Interpreter.Types.Scope Next
    | Match
        (List
            ( Evergreen.V60.Interpreter.Types.Pattern
            , Evergreen.V60.Interpreter.Types.Expression
            )
        )
        Evergreen.V60.Interpreter.Types.Scope
        Next
    | FieldOf String Next
    | UpdateFields
        (List
            ( String
            , Evergreen.V60.Interpreter.Types.Expression
            )
        )
        Evergreen.V60.Interpreter.Types.Scope
        Next
    | FieldsLeft
        (Dict String Evergreen.V60.Interpreter.Types.Value)
        String
        (List
            ( String
            , Evergreen.V60.Interpreter.Types.Expression
            )
        )
        Evergreen.V60.Interpreter.Types.Scope
        Next
    | ItemsLeft IsList (List Evergreen.V60.Interpreter.Types.Expression) Evergreen.V60.Interpreter.Types.Scope (List Evergreen.V60.Interpreter.Types.Value) Next
    | KeepGlobal String Next
      -- The call that `find` found, by its number, gives this.
    | GaveResult Int Next


type IsList
    = IsList
    | IsTuple


{-| Why `run` stopped: something that is kept outside of it.
-}
type Pause
    = OutOfSteps State
    | NeedsGlobal String String Next
    | StoreGlobal String Evergreen.V60.Interpreter.Types.Value Next
    | SawValue Key Evergreen.V60.Interpreter.Types.Value Next
    | SawCall Key Evergreen.V60.Interpreter.Types.Value (List Evergreen.V60.Interpreter.Types.Value) Next
    | SawRest Evergreen.V60.Interpreter.Types.Expression Evergreen.V60.Interpreter.Types.Value (List Evergreen.V60.Interpreter.Types.Value) Next
    | SawInner Evergreen.V60.Interpreter.Types.Code Evergreen.V60.Interpreter.Types.Value (List Evergreen.V60.Interpreter.Types.Value) Next
    | FoundCall Evergreen.V60.Interpreter.Types.Value (List Evergreen.V60.Interpreter.Types.Value) Next
    | FoundResult Int Evergreen.V60.Interpreter.Types.Value Next
    | Ended Evergreen.V60.Interpreter.Types.Value
    | Failed String
