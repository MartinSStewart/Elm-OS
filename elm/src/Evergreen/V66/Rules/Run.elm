module Evergreen.V66.Rules.Run exposing (..)

{-| The code rules, as the Code app's worker processes run them (TypeCheck.Run, Workers.elm).

What the rules collected from each module is kept by the type check (TypeCheck.elm), beside the module's interface. A job is given those of every module the rules need to know
about, so finding the errors takes no module's text but that of one to fix.

-}

import Dict
import Evergreen.V60.Rules.Ast
import Evergreen.V66.Rules.Config
import Evergreen.V66.Rules.Project
import Set


{-| What the rules collected from a module. It is saved in the Model, so it can't hold functions,
and a change to its type needs a migration.
-}
type alias Collected =
    Evergreen.V66.Rules.Project.Collected Evergreen.V66.Rules.Config.FromHeader Evergreen.V66.Rules.Config.FromDeclaration
