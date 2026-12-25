module Email.Uid exposing (Uid, fromInt, toInt)

{-| The number the server gives a message in its mailbox (IMAP's UID).
-}


type Uid
    = Uid Int


fromInt : Int -> Uid
fromInt =
    Uid


toInt : Uid -> Int
toInt (Uid id) =
    id
