module Evergreen.V68.Interpreter.Machine exposing (..)

{-| Runs Elm code a little at a time. What it is doing is a value, as everything in Elm, so it can
do some steps for each frame, and the rest of Elm OS keeps running meanwhile.
-}

import Dict exposing (Dict)
import Evergreen.V68.Inspect
import Evergreen.V68.Interpreter.Program
import Evergreen.V68.Interpreter.Types
import Set exposing (Set)


type alias Machine =
    { program : Evergreen.V68.Interpreter.Program.Program
    , status : Status
    , steps : Int
    , opened : Opened

    -- The code whose expressions are looked at: the function's of `open`.
    , home : Maybe Evergreen.V68.Interpreter.Types.Code

    -- The function whose calls are kept, for `find`, and those calls in the order they were made.
    , wanted : Maybe String
    , found : Dict Int Found
    }


type Status
    = Running State
    | Finished Evergreen.V68.Interpreter.Types.Value
      -- Why it can't go on
    | Stuck String


{-| A function and what it is called with.
-}
type alias Call =
    { function : Evergreen.V68.Interpreter.Types.Value, arguments : List Evergreen.V68.Interpreter.Types.Value }


{-| A call, and what it gave if it is done.
-}
type alias Found =
    { call : Call, result : Maybe Evergreen.V68.Interpreter.Types.Value }


{-| An expression by where it is in its module's text.
-}
type alias Key =
    ( ( Int, Int ), ( Int, Int ) )


{-| What was seen of the call that is looked at. A function written inside it has the values of its first call.
-}
type alias Opened =
    { values : Dict Key Evergreen.V68.Interpreter.Types.Value

    -- The calls it makes, by where the function called is.
    , calls : Dict Key Call

    -- The calls of each function written inside it, such as the one it gives `List.map`: the last first,
    -- and only the first `mostInner` of them.
    , inner : Dict Key (List Call)

    -- The branches of `if` and `case` that were taken.
    , branches : Set Key
    }


type State
    = Evaluate Evergreen.V68.Interpreter.Types.Expression Evergreen.V68.Interpreter.Types.Scope Next
    | Give Evergreen.V68.Interpreter.Types.Value Next
    | Apply Evergreen.V68.Interpreter.Types.Value (List Evergreen.V68.Interpreter.Types.Value) Next
    | Paused Pause


{-| What to do with a value once there is one.
-}
type Next
    = Done
    | Note Key Next
    | ArgumentsOf (List Evergreen.V68.Interpreter.Types.Expression) Evergreen.V68.Interpreter.Types.Scope Key Next
    | ArgumentsLeft Evergreen.V68.Interpreter.Types.Value (List Evergreen.V68.Interpreter.Types.Expression) Evergreen.V68.Interpreter.Types.Scope (List Evergreen.V68.Interpreter.Types.Value) Key Next
    | ApplyRest (List Evergreen.V68.Interpreter.Types.Value) Next
      -- The same after a body that is looked at, which gave a function: what its last call is called with.
    | ApplyRestSeen Evergreen.V68.Interpreter.Types.Expression (List Evergreen.V68.Interpreter.Types.Value) Next
    | OperatorRight Evergreen.V68.Interpreter.Types.Native Evergreen.V68.Interpreter.Types.Expression Evergreen.V68.Interpreter.Types.Scope Next
    | OperatorBoth Evergreen.V68.Interpreter.Types.Native Evergreen.V68.Interpreter.Types.Value Next
    | AndRight Evergreen.V68.Interpreter.Types.Expression Evergreen.V68.Interpreter.Types.Scope Next
    | OrRight Evergreen.V68.Interpreter.Types.Expression Evergreen.V68.Interpreter.Types.Scope Next
    | Branch Evergreen.V68.Interpreter.Types.Expression Evergreen.V68.Interpreter.Types.Expression Evergreen.V68.Interpreter.Types.Scope Next
    | Bind Evergreen.V68.Interpreter.Types.Pattern (List Evergreen.V68.Interpreter.Types.LetPart) Evergreen.V68.Interpreter.Types.Expression Evergreen.V68.Interpreter.Types.Scope Next
    | Match
        (List
            ( Evergreen.V68.Interpreter.Types.Pattern
            , Evergreen.V68.Interpreter.Types.Expression
            )
        )
        Evergreen.V68.Interpreter.Types.Scope
        Next
    | FieldOf String Next
    | UpdateFields
        (List
            ( String
            , Evergreen.V68.Interpreter.Types.Expression
            )
        )
        Evergreen.V68.Interpreter.Types.Scope
        Next
    | FieldsLeft
        (Dict String Evergreen.V68.Interpreter.Types.Value)
        String
        (List
            ( String
            , Evergreen.V68.Interpreter.Types.Expression
            )
        )
        Evergreen.V68.Interpreter.Types.Scope
        Next
    | ItemsLeft IsList (List Evergreen.V68.Interpreter.Types.Expression) Evergreen.V68.Interpreter.Types.Scope (List Evergreen.V68.Interpreter.Types.Value) Next
    | KeepGlobal String Next
    | Looping Loop Next
      -- The call that `find` found, by its number, gives this.
    | GaveResult Int Next


{-| A function of List that is run here (Interpreter.Types.Loop), while its function works on the first of
`left`: what is left to call it with, and what it gave so far, the last first.
-}
type alias Loop =
    { kind : Evergreen.V68.Interpreter.Types.Loop
    , function : Evergreen.V68.Interpreter.Types.Value
    , left : List (List Evergreen.V68.Interpreter.Types.Value)
    , done : List Evergreen.V68.Interpreter.Types.Value
    }


type IsList
    = IsList
    | IsTuple


{-| Why `run` stopped: something that is kept outside of it.
-}
type Pause
    = OutOfSteps State
    | NeedsGlobal String String Next
    | StoreGlobal String Evergreen.V68.Interpreter.Types.Value Next
    | SawValue Key Evergreen.V68.Interpreter.Types.Value Next
    | SawCall Key Evergreen.V68.Interpreter.Types.Value (List Evergreen.V68.Interpreter.Types.Value) Next
    | SawRest Evergreen.V68.Interpreter.Types.Expression Evergreen.V68.Interpreter.Types.Value (List Evergreen.V68.Interpreter.Types.Value) Next
    | TookBranch Key State
    | SawInner Evergreen.V68.Interpreter.Types.Code Evergreen.V68.Interpreter.Types.Value (List Evergreen.V68.Interpreter.Types.Value) Next
    | FoundCall Evergreen.V68.Interpreter.Types.Value (List Evergreen.V68.Interpreter.Types.Value) Next
    | FoundResult Int Evergreen.V68.Interpreter.Types.Value Next
    | CallsProgram
        (List Evergreen.V68.Inspect.Value
         -> Maybe Evergreen.V68.Inspect.Value
        )
        Evergreen.V68.Interpreter.Types.Value
        (List Evergreen.V68.Interpreter.Types.Value)
        Next
    | Ended Evergreen.V68.Interpreter.Types.Value
    | Failed String


nothingSeen : Opened
nothingSeen =
    { values = Dict.empty, calls = Dict.empty, inner = Dict.empty, branches = Set.empty }
