module Audio.SourceId exposing (SourceId, fromInt, toInt)

{-| What a sound that can be played is known by (`Voice.source`): worked out from its contents.
-}


type SourceId
    = SourceId Int


fromInt : Int -> SourceId
fromInt =
    SourceId


toInt : SourceId -> Int
toInt (SourceId id) =
    id
