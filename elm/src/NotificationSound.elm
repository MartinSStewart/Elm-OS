module NotificationSound exposing (headStart, source)

{-| The sound of a notification that comes while a laptop's lid is closed, when nobody can
see it: three short, soft notes going up, twice.
-}

import Audio
import Duration exposing (Duration)
import StartupSound


{-| How long after the notification the sound starts. The computer has often just woken up
for it, and the sound card takes a moment longer.
-}
headStart : Duration
headStart =
    Duration.seconds 1


source : Audio.Source
source =
    Audio.fromSamples sampleRate
        (List.map
            (\i ->
                let
                    seconds : Float
                    seconds =
                        toFloat i / toFloat sampleRate
                in
                chime seconds + chime (seconds - 0.9)
            )
            (List.range 0 (sampleRate * 8 // 5 - 1))
        )


{-| E flat, the G above it and the B flat above that, which belongs with the startup sound.
-}
chime : Float -> Float
chime seconds =
    0.3
        * (StartupSound.note 622.25 seconds
            + StartupSound.note 783.99 (seconds - 0.13)
            + StartupSound.note 932.33 (seconds - 0.26)
          )


sampleRate : Int
sampleRate =
    22050
