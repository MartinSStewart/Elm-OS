module Rules.Codecs exposing (decodeCollected, encodeCollected)

{-| The Wire3 codec of what the code rules collected from a module, which the Code app keeps
as Bytes (TypeCheck.elm). As in WireCodecs, which this isn't part of as Workers would then
import itself through it, the bodies are placeholders: tools/wire writes the real codecs in
their place, so call these only in a build that went through it.
-}

import Rules.Config
import Rules.Project
import Wire


encodeCollected : Rules.Project.Collected Rules.Config.FromImports Rules.Config.FromDeclaration -> Wire.Value
encodeCollected _ =
    Wire.encodeUnit ()


decodeCollected : Wire.Decoder (Rules.Project.Collected Rules.Config.FromImports Rules.Config.FromDeclaration)
decodeCollected =
    Wire.fail
