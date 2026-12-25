module WireCodecs exposing (decodeAnswer, decodeAtChatToFrontend, decodeCheckedModules, decodeInt, decodeJob, decodeToFrontend, encodeAnswer, encodeAtChatToBackend, encodeCheckedModules, encodeInt, encodeJob, encodeToBackend)

{-| Wire3 codecs for types that aren't in the Model: what Elm OS sends to Lamdera apps,
and gets back, the jobs for worker processes and their answers (Async.elm), and what
the type check found that `make` puts in the build (CheckedCode.elm). The bodies here are placeholders: tools/wire writes the real codecs in their place, from
the types in the signatures (see `codecsModule` in elm/src/WireGen/Generate.elm), so
call these only in a build that went through it.
-}

import AsciiCollab.Types
import AtChat.Protocol
import TypeCheck.Saved
import Wire
import Workers


encodeToBackend : AsciiCollab.Types.ToBackend -> Wire.Value
encodeToBackend _ =
    Wire.encodeUnit ()


decodeToFrontend : Wire.Decoder AsciiCollab.Types.ToFrontend
decodeToFrontend =
    Wire.fail


encodeAtChatToBackend : AtChat.Protocol.ToBackend -> Wire.Value
encodeAtChatToBackend _ =
    Wire.encodeUnit ()


decodeAtChatToFrontend : Wire.Decoder AtChat.Protocol.ToFrontend
decodeAtChatToFrontend =
    Wire.fail


{-| An Int as Lamdera writes it, such as the version of an app.
-}
encodeInt : Int -> Wire.Value
encodeInt _ =
    Wire.encodeUnit ()


decodeInt : Wire.Decoder Int
decodeInt =
    Wire.fail


encodeJob : Workers.Job -> Wire.Value
encodeJob _ =
    Wire.encodeUnit ()


decodeJob : Wire.Decoder Workers.Job
decodeJob =
    Wire.fail


encodeAnswer : Workers.Answer -> Wire.Value
encodeAnswer _ =
    Wire.encodeUnit ()


decodeAnswer : Wire.Decoder Workers.Answer
decodeAnswer =
    Wire.fail


encodeCheckedModules : TypeCheck.Saved.Modules -> Wire.Value
encodeCheckedModules _ =
    Wire.encodeUnit ()


decodeCheckedModules : Wire.Decoder TypeCheck.Saved.Modules
decodeCheckedModules =
    Wire.fail
