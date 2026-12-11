module LargeData exposing (LargeData, set, get, decodeBytes, width)

{-| A value that may be large: an HTTP response, a picture, a screenshot. The plan is for
the runtime to keep it on disk and load it when it's needed, so a Model can hold more
than fits in RAM, and a snapshot only has to name it. For now this is the simple
version, which keeps the value in RAM like any other: code written against it won't
need to change when the real one arrives.

@docs LargeData, set, get, decodeBytes, width

-}

import Bytes exposing (Bytes)
import Bytes.Decode


{-| A value of type `a`, kept wherever the runtime chooses.
-}
type LargeData a
    = LargeData a


{-| Wraps a value.
-}
set : a -> LargeData a
set =
    LargeData


{-| The value.
-}
get : LargeData a -> a
get (LargeData value) =
    value


{-| Runs a decoder over stored bytes. Once the data lives on disk this reads it without
loading it all into memory first, so use it rather than `get` for bytes that can be big.
Nothing if the decoder fails, as with `Bytes.Decode.decode`.
-}
decodeBytes : Bytes.Decode.Decoder a -> LargeData Bytes -> Maybe a
decodeBytes decoder (LargeData bytes) =
    Bytes.Decode.decode decoder bytes


{-| How many bytes there are, without reading them.
-}
width : LargeData Bytes -> Int
width (LargeData bytes) =
    Bytes.width bytes
