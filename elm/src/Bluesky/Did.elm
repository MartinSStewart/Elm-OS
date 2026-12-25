module Bluesky.Did exposing (Did, fromString, toString)

{-| An account's permanent id, such as "did:plc:..." (its handle can change).
-}


type Did
    = Did String


fromString : String -> Did
fromString =
    Did


toString : Did -> String
toString (Did id) =
    id
