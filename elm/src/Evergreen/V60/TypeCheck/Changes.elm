module Evergreen.V60.TypeCheck.Changes exposing (..)

{-| Which of a module's declarations need checking again after a change, and a text to check them
with.

A value's annotation is all that the rest of the module needs to know about it. So a change to its
code needs a check of that value alone, and a change to its type one of the values that name it.

-}

import Array exposing (Array)
import Dict exposing (Dict)
import Evergreen.V29.Compiler.Core.Annotation
import Evergreen.V29.ElmSyntax
import Evergreen.V60.CodeEditor.Declarations
import Evergreen.V60.Compiler.IR.Source
import Evergreen.V60.Compiler.Parse.Declaration
import Set exposing (Set)


{-| A module's text, as the code editor keeps it: the lines before its first declaration (the
`module` line and the imports), and its declarations.
-}
type alias Source =
    { header : List String, declarations : List Evergreen.V60.CodeEditor.Declarations.Declaration }



-- PIECES
