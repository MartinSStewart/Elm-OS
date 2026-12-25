module Chess.GameId exposing (GameId, fromString, toString)

{-| Lichess's id of a game, which is also its id while it is a challenge.
-}


type GameId
    = GameId String


fromString : String -> GameId
fromString =
    GameId


toString : GameId -> String
toString (GameId id) =
    id
