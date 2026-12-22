module Nest exposing (Model)

{-| test-wire freezes this Model (`--freeze yes`) and compiles the frozen modules: a
parent module (Nest) whose types use its child modules' (Nest.Inner, Nest.Leaf).
The frozen Nest.Inner once imported the frozen Nest as well, only because it names
Nest.Leaf's type, and the two imported each other.

`duration` is a package's alias (Duration = Quantity Float Duration.Seconds), which
tools/wire writes out in full, so the frozen Nest must import Quantity and Duration.

`inners` is an Interner of a type version 2 changes: its migration interns each
converted value again, in id order.

-}

import Duration exposing (Duration)
import Interned exposing (Interner)
import Nest.Inner
import Nest.Leaf


type alias Model =
    { inner : Nest.Inner.Inner
    , leaf : Nest.Leaf.Leaf
    , duration : Duration
    , inners : Interner Nest.Inner.Inner
    }
