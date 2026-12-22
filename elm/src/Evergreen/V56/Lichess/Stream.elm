module Evergreen.V56.Lichess.Stream exposing (..)

{-| An HTTP response that goes on and on, read from the bytes of a TLS connection
(Effect.TlsOpen), for the answers Lichess streams: a line of JSON for each thing that
happens, and an empty line every few seconds. Effect.Http only gives a response once it
has ended, so these are read here instead.

The bytes are kept as a string of one `Char` per byte (Email.Imap.bytesToString), so a
chunk's length, which counts bytes, is the string's length. The JSON Lichess streams to
this app is ASCII.

-}


type alias Stream =
    { -- Received and not read yet: the head, or a part of a chunk.
      buffer : String
    , -- The response's status, once its head has been read.
      status : Maybe Int
    , chunked : Bool
    , -- The body received since its last line break.
      line : String
    }


init : Stream
init =
    { buffer = "", status = Nothing, chunked = False, line = "" }
