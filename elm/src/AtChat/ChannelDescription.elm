module AtChat.ChannelDescription exposing
    ( ChannelDescription(..)
    , empty
    )

{-| OpaqueVariants
-}


type ChannelDescription
    = ChannelDescription String


empty : ChannelDescription
empty =
    ChannelDescription ""
