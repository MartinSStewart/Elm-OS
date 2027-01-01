module Evergreen.V62.Rules.Halts.SizeChange exposing (..)

{-| Finds the functions that may call themselves for ever, from what each call does to their
arguments: Lee, Jones and Ben-Amram's size-change termination.

A call makes some things smaller and leaves some as they are. Every way from a function back to
itself has to make something smaller that it only ever makes smaller or leaves alone. As
all of those are counted from 0 up, it can't go on. It may be a different thing for each way round:
in the function that merges two lists, either the first is shorter or the second.

-}

import Dict exposing (Dict)
import Evergreen.V60.Rules.Ast
import Set exposing (Set)


{-| A function by its `id`, which is its name for a top level one. `inside` has those it is
defined in, whose arguments it can use too.
-}
type alias Function =
    { id : String
    , name : String
    , region : Evergreen.V60.Rules.Ast.Region
    , inside : List { id : String, arguments : Int }
    }


type alias Call =
    { from : String, to : String, region : Evergreen.V60.Rules.Ast.Region, changes : List Change }


{-| How something of the function that calls was, and what it is for the one called. Each is a
path: `go$0` is the first argument of `go`, and `go$0.rest.1` the second part of the tuple in its
field `rest`.
-}
type Change
    = -- The same value, but for these fields.
      Same String String (List String)
      -- At most what it was, or smaller, if these top level numbers are 1 or more.
    | Smaller Kind { from : String, to : String, strictly : Bool, ifPositive : List String }


{-| How something is measured.
-}
type Kind
    = -- How deep its constructors and lists are inside each other.
      Levels
      -- How many items or characters it has.
    | Length
    | Number
      -- How far it is from what is checked before a call: `last - index`. The path is a name for it.
    | Limit
