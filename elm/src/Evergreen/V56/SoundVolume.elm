module Evergreen.V56.SoundVolume exposing (..)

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

import Duration exposing (Duration)
import Evergreen.V29.Coord exposing (Coord)
import Evergreen.V41.SoundVolume exposing (Model)
import Evergreen.V54.Units
import Evergreen.V56.Audio
import Evergreen.V56.Coord
import Evergreen.V56.Ui
import Time


init : Model
init =
    { level = 0.6, muted = False, lastAdjusted = Nothing, gainBefore = gain { level = 0.6, muted = False } }



-- HELPERS


{-| What samples are scaled by.
-}
gain : { a | level : Float, muted : Bool } -> Float
gain { level, muted } =
    if muted then
        0

    else
        level * level * level
