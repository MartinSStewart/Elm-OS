module Evergreen.V59.AtChat.EmailAddress exposing (..)

{-| MartinSStewart/elm-email's `EmailAddress`, with the same structure, so the Wire3 bytes
match. `fromString` is written without elm/parser: it accepts what a person types as an
address and leaves the real check to at-chat's server.
-}


type EmailAddress
    = EmailAddress
        { localPart : String
        , tags : List String
        , domain : String
        , tld : List String
        }
