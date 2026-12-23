module WireCodecs exposing (decodeAnswer, decodeAtChatToFrontend, decodeJob, decodeToFrontend, encodeAnswer, encodeAtChatToBackend, encodeJob, encodeToBackend)

{-| Wire3 codecs for types that aren't in the Model: what Elm OS sends to Lamdera apps,
and gets back, and the jobs for worker processes and their answers (Async.elm). The
bodies here are placeholders: tools/wire writes the real codecs in their place, from
the types in the signatures (see `codecsModule` in elm/src/WireGen/Generate.elm), so
call these only in a build that went through it.
-}

import AsciiCollab.Types
import AtChat.Protocol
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
