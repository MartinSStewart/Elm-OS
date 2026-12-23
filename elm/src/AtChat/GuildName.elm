module AtChat.GuildName exposing
    ( GuildName(..)
    , toString
    )

import NonemptyString exposing (NonemptyString(..))


{-| OpaqueVariants
-}
type GuildName
    = GuildName NonemptyString


toString : GuildName -> String
toString (GuildName a) =
    NonemptyString.toString a
