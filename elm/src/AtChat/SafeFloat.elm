module AtChat.SafeFloat exposing
    ( SafeFloat(..)
    , fromFloat
    , serializeCodec
    , toFloat
    )

import AtChat.Serialize as Serialize


{-| OpaqueVariants
-}
type SafeFloat
    = SafeFloat Float


fromFloat : Float -> Result String SafeFloat
fromFloat float =
    if isNaN float || isInfinite float then
        Err ("Invalid SafeFloat: " ++ String.fromFloat float)

    else
        Ok (SafeFloat float)


toFloat : SafeFloat -> Float
toFloat (SafeFloat a) =
    a


serializeCodec : Serialize.Codec String SafeFloat
serializeCodec =
    Serialize.mapValid fromFloat toFloat Serialize.float
