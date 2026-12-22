module Evergreen.V58.SourceCode exposing (..)

import SeqDict exposing (SeqDict)


{-| Key is module names and value is module contents
-}
sourceCode : SeqDict String String
sourceCode =
    SeqDict.empty
