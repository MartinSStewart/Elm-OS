module Evergreen.V60.Rules.QualifiedImports exposing (..)

{-| Reports imports with an alias or an exposing list. Everything another module gives is
written with that module's full name (`Json.Encode.string`, `Maybe.Extra.withDefault`), but
for a type named like its module, which is written unqualified and exposed, and so is its
constructor: `import Dict exposing (Dict)`, `import Quantity exposing (Quantity(..))`. Only a
module whose whole name is the type's counts (`Dict`, not `CodeEditor.Document`).

The Code app hides a module's imports and adds them from the names the code uses, so a name
has to say which module it comes from.

The fix rewrites the module's imports and every name in it. What Elm imports by default
(`Maybe`, `Just`, `String`, `Cmd`...) stays as it is. An exposed operator can't be
qualified, so a module that exposes one has no fix.

-}

import Evergreen.V60.Rules.Ast
import Set exposing (Set)


{-| An import as it is written: whether it has an alias, and what it exposes, if that is nothing or
only the type named like its module.
-}
type alias FromImport =
    { region : Evergreen.V60.Rules.Ast.Region
    , moduleName : String
    , hasAlias : Bool
    , exposes : Maybe ExposesOwnType
    , exposesOperator : Bool
    }


{-| The modules a declaration uses a name of, written another way than it should be, and those it
uses the type of the same name of, or its constructor.
-}
type alias FromDeclaration =
    { wrong : List String, types : List String, constructors : List String }


{-| Whether an import exposes the type named like its module, and its constructor.
-}
type ExposesOwnType
    = ExposesNothing
    | ExposesType
    | ExposesTypeAndConstructor



-- REPORTING
