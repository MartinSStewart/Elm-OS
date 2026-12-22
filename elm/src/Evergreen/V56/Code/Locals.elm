module Evergreen.V56.Code.Locals exposing (..)

{-| The names in the Code app's module, from its syntax tree (CodeEditor.Declarations), which
is there even while code is half typed: what the module defines at its top level, its local
names (the functions and values defined in a `let`, and the arguments and pattern variables
of functions, lambdas and `case` branches) with where each is defined and used, the uses of
names that no local defines (`find`), the local names in scope at a place (`scopeAt`), and
the other places a name written at a place is (`occurrences`).

It keeps track of which names are in scope where, so a local is never mixed up with a top
level definition or another local spelled the same in another function. Regions are as
eco's regions count them (rows and columns from 1), in the whole text: a declaration's own
rows are moved down by its first line.

-}

import Dict exposing (Dict)
import Evergreen.V29.Compiler.Core.Annotation
import Evergreen.V54.Compiler.IR.Source
import Evergreen.V54.Compiler.Parse.Declaration
import Set exposing (Set)


{-| A name and where it is written.
-}
type alias Name =
    { name : String
    , region : Evergreen.V29.Compiler.Core.Annotation.Region
    }


{-| What a definition `usage` gives belongs to, which says whether other modules could use
it: a local can't; a top level value can if the module exposes it, a constructor if it
exposes its type with `(..)`, and a field if it exposes its type alias.
-}
type Owner
    = OwnLocal
    | TopLevel
    | ConstructorOf String
    | FieldOf String


{-| What a declaration's syntax tree (as `Declaration`'s, its rows from 1) defines and uses,
for finding what isn't used: its locals that are never used, its definitions (values,
constructors and the fields of a type alias's record) with what each belongs to, and the
names and fields it uses (not counting a field in a record type).
-}
type alias Usage =
    { unusedLocals : List Name
    , defined : List ( Name, Owner )
    , used : Set String
    , usedFields : Set String
    }
