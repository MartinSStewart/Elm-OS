module Evergreen.V66.Rules.Config exposing (..)

{-| The code rules Elm OS's own code is held to, where each runs, and the modules each one leaves
out.
-}

import Evergreen.V60.Rules.OnlyOwnUiIds
import Evergreen.V60.Rules.QualifiedImports
import Evergreen.V62.Rules.Halts
import Evergreen.V66.Rules.AllConstructors
import Evergreen.V66.Rules.Local
import Evergreen.V66.Rules.ModuleHeaders
import Evergreen.V66.Rules.UnusedCode
import Evergreen.V66.Rules.UnusedExports


{-| What the rules collect from a module's header: a variant for each kind there is.
-}
type FromHeader
    = NoHeader
    | QualifiedImportsHeader (List Evergreen.V60.Rules.QualifiedImports.FromImport)
    | UnusedCodeHeader Evergreen.V66.Rules.UnusedCode.Header
    | UnusedExportsHeader Evergreen.V66.Rules.UnusedExports.Header
    | ModuleHeadersHeader Evergreen.V66.Rules.ModuleHeaders.Header


{-| What they collect from a declaration. `Local` is for all the rules that need one declaration at a
time (Rules.Local).
-}
type FromDeclaration
    = Halts Evergreen.V62.Rules.Halts.Collected
    | OnlyOwnUiIds Evergreen.V60.Rules.OnlyOwnUiIds.Collected
    | QualifiedImports Evergreen.V60.Rules.QualifiedImports.FromDeclaration
    | Local (List Evergreen.V66.Rules.Local.Problem)
    | UnusedCode Evergreen.V66.Rules.UnusedCode.FromDeclaration
    | UnusedExports Evergreen.V66.Rules.UnusedExports.FromDeclaration
    | ModuleHeaders Evergreen.V66.Rules.ModuleHeaders.FromDeclaration
    | AllConstructors Evergreen.V66.Rules.AllConstructors.FromDeclaration



-- TAKING OUT WHAT A RULE COLLECTED
