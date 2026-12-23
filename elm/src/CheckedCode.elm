module CheckedCode exposing (modules)

{-| What the type check and the code rules found in the modules of this build
(TypeCheck.Saved), so the Code app only checks what changes. Read from disk the first time the
Code app is opened.

This file is a stub: `make` writes the real one into the build (tools/rules/ship.js). A build made
on the computer itself has this one, and starts from what the Model has (TypeCheck.toSave).

-}

import Bytes exposing (Bytes)
import LargeData exposing (LargeData)


modules : Maybe (LargeData Bytes)
modules =
    Nothing
