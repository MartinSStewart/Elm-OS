module Evergreen.V63.Syncthing.DeviceId exposing (..)

{-| What Syncthing's devices are called: the SHA-256 of a device's certificate. It is kept as
64 hex digits, and shown the way Syncthing shows it: base32, with a check digit after every
13 and a dash after every 7.
-}

import Bitwise
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Evergreen.V59.OneOrGreater
import Hex


type DeviceId
    = DeviceId String
