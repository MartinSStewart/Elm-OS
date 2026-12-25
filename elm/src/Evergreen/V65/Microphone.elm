module Evergreen.V65.Microphone exposing (..)

{-| What the microphone hears (Effect.Microphone, HostMessage.MicrophoneSound), made ready to send to others: at 48 kHz,
and about as loud whether someone speaks from near or far.

@docs Microphone, at48kHz, decodeSamples, init, louder

-}

import Bytes exposing (Bytes)
import Bytes.Decode


type alias Microphone =
    { -- How many times as loud the last piece ended up
      gain : Float
    , -- Its last sample, as it came
      last : Float
    , -- How loud the quietest pieces lately are: the noise of the room and the microphone.
      noise : Float
    , -- How loud it is now, made louder: up to 1, and going down slowly enough to see
      loudness : Float
    }


init : Microphone
init =
    { gain = 4, last = 0, noise = 0.01, loudness = 0 }
