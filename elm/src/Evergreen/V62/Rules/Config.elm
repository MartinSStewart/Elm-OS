module Evergreen.V62.Rules.Config exposing (..)

{-| The code rules Elm OS's own code is held to, and the modules each one leaves out (these are
the same as elm/review/src/ReviewConfig.elm's).
-}

import Evergreen.V60.Rules.OnlyOwnUiIds
import Evergreen.V60.Rules.QualifiedImports
import Evergreen.V62.Rules.Halts


{-| What the rules collect from a module's imports: a variant for each rule.
-}
type FromImports
    = HaltsImports
    | OnlyOwnUiIdsImports
    | QualifiedImportsImports (List Evergreen.V60.Rules.QualifiedImports.FromImport)


{-| What they collect from a declaration.
-}
type FromDeclaration
    = Halts Evergreen.V62.Rules.Halts.Collected
    | OnlyOwnUiIds Evergreen.V60.Rules.OnlyOwnUiIds.Collected
    | QualifiedImports Evergreen.V60.Rules.QualifiedImports.FromDeclaration
