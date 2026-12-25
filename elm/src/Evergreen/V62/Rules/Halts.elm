module Evergreen.V62.Rules.Halts exposing (..)

{-| Reports functions that may call themselves for ever, which would lock up all of Elm OS.

Nobody can tell that for every function, so this one also reports some that do stop. Each call has
to get closer to an end in a way that can be seen:

    -- a part of a value, or a shorter list, string, Dict...
    sum list =
        case list of
            first :: rest ->
                first + sum rest

            [] ->
                0

    -- a number that gets closer to one it is compared with
    indexOf wanted index array =
        if index >= Array.length array then
            Nothing

        else if Array.get index array == Just wanted then
            Just index

        else
            indexOf wanted (index + 1) array

    -- or a number of steps left
    path stepsLeft from to =
        if stepsLeft <= 0 then
            Nothing

        else
            ... path (stepsLeft - 1) next to

A function whose comment starts with `SkipHaltCheck` isn't checked, nor are those in it.
A comment before a function in a `let` works too.

It doesn't see whether a function is slow, or whether other modules' functions stop, such as
`Bytes.Decode.loop`. Modules can't import each other in a circle, so only functions of
one module can call each other.

Rules.Halts.Walk finds the calls and what they are given, Rules.Halts.Term knows
what is smaller than what, and Rules.Halts.SizeChange puts the calls together.

-}

import Dict exposing (Dict)
import Evergreen.V60.Rules.Ast
import Evergreen.V62.Rules.Halts.SizeChange
import Set exposing (Set)


{-| What a declaration has of functions that call others of the module, or themselves. `unfinished`
is where it is, if it has too much code to look at, and `positive` whether it is a number that is 1 or
more.
-}
type alias Collected =
    { functions : List Evergreen.V62.Rules.Halts.SizeChange.Function
    , calls : List Evergreen.V62.Rules.Halts.SizeChange.Call
    , unfinished : Maybe Evergreen.V60.Rules.Ast.Region
    , positive : Bool
    }


nothing : Collected
nothing =
    { functions = [], calls = [], unfinished = Nothing, positive = False }



-- CHECK
-- COLLECT
