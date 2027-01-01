module Evergreen.V73.Code.Suggest exposing (..)

{-| Autocomplete for the Code app: what could be typed where the cursor is. Module names
(modules are written in full: `Json.Encode.string`), what a module defines (after
`Module.`), a name of the open module or a local name in scope there (typed without a
qualifier, given as `localNames`), or a record's field.

The search is a loose one: letters can be in the wrong case (`youtube` finds `YouTube`),
parts of a module's name can be left out (`Youtube.SearchInput` finds
`YouTube.Types.SearchInput`), a name can be typed by the starts of its words (`sI` finds
`searchInput`) or some of its letters, and one letter can be wrong, missing or swapped.
What matches closest comes first (`matchCost`).

A name typed without a module doesn't look inside other modules: that would mean reading
all of them after every key. With a module (or part of one) only the modules that match
it are read.

Another module's names are found by looking at its lines for what starts at the left edge
(`name :`, `type Name`, `type alias Name`, `port name :`, and the `= Constructor` and
`| Constructor` lines of a custom type), so a long module costs next to nothing. Of those,
the ones its `module` line exposes are offered.

-}

import Evergreen.V66.ElmSyntax
import Set exposing (Set)


{-| A suggestion: the text that replaces the `replace` characters before the cursor.
-}
type alias Item =
    { text : String
    , replace : Int
    }
