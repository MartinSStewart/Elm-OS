module AtChat.ChannelDescription exposing
    ( ChannelDescription(..)
    , empty
    , fromStringLossy
    , maxLength
    )

{-| OpaqueVariants
-}


type ChannelDescription
    = ChannelDescription String


maxLength : number
maxLength =
    500


fromStringLossy : String -> ChannelDescription
fromStringLossy text =
    ChannelDescription (String.left maxLength text)


empty : ChannelDescription
empty =
    ChannelDescription ""
