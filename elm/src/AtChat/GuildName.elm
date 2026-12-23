module AtChat.GuildName exposing
    ( GuildName(..)
    , toString
    )

import AtChat.String.Nonempty exposing (NonemptyString(..))


{-| OpaqueVariants
-}
type GuildName
    = GuildName NonemptyString


toString : GuildName -> String
toString (GuildName a) =
    AtChat.String.Nonempty.toString a
