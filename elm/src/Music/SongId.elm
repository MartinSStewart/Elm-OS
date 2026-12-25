module Music.SongId exposing (SongId, fromInt, toInt)

{-| Which song of the Music library: numbered in the order they were added.
-}


type SongId
    = SongId Int


fromInt : Int -> SongId
fromInt =
    SongId


toInt : SongId -> Int
toInt (SongId id) =
    id
