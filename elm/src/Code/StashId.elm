module Code.StashId exposing (StashId, fromInt, toInt)

{-| Which of the Code app's stashes.
-}


type StashId
    = StashId Int


fromInt : Int -> StashId
fromInt =
    StashId


toInt : StashId -> Int
toInt (StashId id) =
    id
