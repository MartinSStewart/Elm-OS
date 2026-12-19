module SourceCode exposing (sourceCode)

import SeqDict


{-| Key is module names and value is module contents
-}
sourceCode : SeqDict.SeqDict String String
sourceCode =
    SeqDict.empty
