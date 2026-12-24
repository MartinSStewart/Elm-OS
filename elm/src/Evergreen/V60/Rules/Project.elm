module Evergreen.V60.Rules.Project exposing (..)

{-| Runs the code rules (Rules.Rule) over a project's modules, and applies their fixes.

`add` each module after the ones it imports. What the rules collected from it is kept, but
not its tree, so a project takes little memory, and a module that didn't change isn't looked
at again. `reports` gives every error. `fix` then applies fixes in a round: every fix it takes
is made from the same tree, at most one for each declaration, and the module is printed,
parsed and checked once at the end. `add` the texts it gives, and call it again until there is
nothing left to fix.

-}

import Dict exposing (Dict)
import Evergreen.V60.Rules.Ast
import Set exposing (Set)


{-| What each rule collected from a module's imports and from each declaration, in the rules'
order: `Nothing` for a rule that needs types in a module that has errors. `moved` is how many lines
further down a declaration is now than when it was looked at.
-}
type alias Collected imports declaration =
    { imports : List (Maybe imports)
    , declarations : List { name : String, moved : Int, found : List (Maybe declaration) }
    }
