module Evergreen.V64.Microphone exposing (..)

{-| What the microphone hears (Effect.Microphone, HostMessage.MicrophoneSound), made ready to send to others: at 48 kHz,
and about as loud whether someone speaks from near or far.

@docs Microphone, init, louder

-}

import Bytes exposing (Bytes)
import Bytes.Decode


type alias Microphone =
    { -- How many times as loud the last piece ended up
      gain : Float
    , -- Its last sample, as it came
      last : Float
    }


init : Microphone
init =
    { gain = 2, last = 0 }
