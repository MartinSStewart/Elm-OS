module Calendar.LinkId exposing (LinkId, fromInt, toInt)

{-| Which online calendar.
-}


type LinkId
    = LinkId Int


fromInt : Int -> LinkId
fromInt =
    LinkId


toInt : LinkId -> Int
toInt (LinkId id) =
    id
