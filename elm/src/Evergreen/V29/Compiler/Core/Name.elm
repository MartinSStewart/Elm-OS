module Evergreen.V29.Compiler.Core.Name exposing (..)

{-| Every identifier the compiler handles is a `Name`, and this module holds the
rules that are carried in how a name is spelled.

A `Name` is the text of an identifier: a value, type, constructor, record
field, type variable or module, spelled as in source or as the compiler makes
it up. A module name keeps its dots, as in `Elm.Kernel.List`.

Three spelling rules matter outside this module.

A _kernel module_ is one whose name starts with `Elm.Kernel.` or `Eco.Kernel.`
and whose implementation is not written in Elm. The part before `.Kernel.`,
`Elm` or `Eco`, is its _kernel prefix_. `isKernel` recognises these names and
`toKernel` splits one into its prefix and the rest.

A type variable's constraint is written in its name. A variable whose name
starts with `number`, `comparable`, `appendable` or `compappend` is
_super-constrained_: it can stand only for a type of that class. The test is a
prefix match, so `number2` and `comparableKey` are constrained too.

A name the compiler makes up must not clash with one from source. The parser
never starts an identifier or an operator with `_`, so `fromVarIndex` and
`fromManyNames` start their names with it. `fromTypeVariable` and
`fromTypeVariableScheme` make ordinary-looking names, and nothing here checks
them against names already in use.

Besides a few conversion and splitting helpers, the rest of the module is
constants for names the compiler has to recognise or produce. Each is only
text, so one constant can name several things: `maybe` is both the module
`Maybe` and its type.


# Core Type

@docs Name


# Conversion

@docs toChars, toElmString


# Construction

@docs fromPtr, fromVarIndex, fromTypeVariable, fromTypeVariableScheme, fromManyNames, fromWords


# Name Analysis

@docs hasDot, splitDots, sepBy


# Kernel Module Utilities

@docs isKernel, toKernel


# Type Constraint Prefixes

@docs isNumberType, isComparableType, isAppendableType, isCompappendType


# Names of Common Types and Modules

@docs int, float, bool, char, string, maybe, result, list, array, dict, bytes, tuple, jsArray, json, task, router, cmd, sub


# Names of Other Modules, Kernel Modules and Types

@docs platform, virtualDom, shader, debug, debugger, bitwise, basics, utils


# Special Names

@docs negate, true, false, value, node, program, main_, mainModule, dollar, identity_

-}

-- ====== NAME ======


{-| The text of an identifier, spelled as in source or as the compiler makes it
up.

This is a name for `String`, not a new type. Any `String` is accepted where a
`Name` is expected, so the compiler cannot tell a value name from a module
name, or a qualified name from a bare one.

-}
type alias Name =
    String



-- ====== FROM ======
