module Evergreen.V56.Syncthing.Protobuf exposing (..)

{-| Protocol Buffers' binary format, as much of it as Syncthing's messages use
(Syncthing/Protocol.elm): a message is a list of numbered fields, each a number or bytes (text and
messages within are bytes too). A field left out is 0, or empty.
-}

import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode


{-| A 64-bit number, as its upper 36 bits and lower 28: JavaScript can't hold all of one.
-}
type alias Long =
    ( Int, Int )



-- READING
-- WRITING
