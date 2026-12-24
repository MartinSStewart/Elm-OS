module Evergreen.V60.Code.Module exposing (..)

{-| A module of the Code app, kept as its syntax tree: the text the editor, the builds and
everything else read is made from it.

What a tree doesn't print back exactly is kept as text: such a declaration as text inside
the tree (`Rules.Ast.UnparsedDeclaration`), and a module where that isn't enough as its whole
text. So `text (fromText x) == x` for every text, code or not.

A module starts as its text, and the Code app reads it into a tree soon after (`read`), as
reading every module of a commit at once would take seconds. The text made from a tree is
kept too, but never saved with the Model: `restored` makes it again when a program starts.

-}

import Evergreen.V60.Rules.Ast
import LargeData exposing (LargeData)
import SeqDict exposing (SeqDict)


type Module
    = Module Stored Text


type Stored
    = -- Not read into a tree yet.
      NotRead String
      -- `hash` is that of the text the tree prints (`hashOf`).
    | Tree { hash : Int, tree : LargeData Evergreen.V60.Rules.Ast.NewModule }
      -- Text that a tree wouldn't give back.
    | OnlyText String


{-| The text a tree prints. It is never saved with the Model (WireGen.Generate.unsavedCache).
-}
type Text
    = Made String
    | NotMade
