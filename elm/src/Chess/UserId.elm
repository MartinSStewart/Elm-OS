module Chess.UserId exposing (UserId, fromString, toString)

{-| Lichess's id of a user: their name, in lower case.
-}


type UserId
    = UserId String


fromString : String -> UserId
fromString =
    UserId


toString : UserId -> String
toString (UserId id) =
    id
