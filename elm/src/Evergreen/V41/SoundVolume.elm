module Evergreen.V41.SoundVolume exposing (..)

{-| The sound's volume: the keyboard's volume keys (or the debug app's buttons) set it,
and it scales everything the program plays (Main.audio) before the audio process mixes
it (AudioMix.elm). The sound card's own mixer stays where host/init/src/alsa.rs puts
it, at its loudest, so this is the only volume there is.

  - Steps of 5%. The loudness follows the level's cube, as PulseAudio's volume does:
    a straight line in level is closer to a straight line in how loud it sounds than
    scaling the samples by the level itself would be (50% is about -18 dB).
  - The mute key mutes and unmutes, keeping the level. Turning the volume up or down
    unmutes it.
  - It's saved with the Model, so it comes back after a restart or a power cut.
  - Changes fade over a few milliseconds, so a sound that is playing doesn't click.

-}

import Duration
import Evergreen.V29.Coord exposing (Coord)
import Evergreen.V29.Units exposing (UiPixels)
import Evergreen.V32.Ui
import Time


type alias Model =
    { -- 0 to 1
      level : Float
    , muted : Bool

    -- When a key or button last changed it, for the on-screen slider and the fade.
    , lastAdjusted : Maybe Time.Posix

    -- What samples were scaled by before that change, to fade from.
    , gainBefore : Float
    }



-- HELPERS
