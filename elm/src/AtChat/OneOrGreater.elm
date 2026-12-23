module AtChat.OneOrGreater exposing
    ( OneOrGreater(..)
    , increment
    , one
    )

{-| OpaqueVariants
-}


type OneOrGreater
    = OneOrGreater Int


one : OneOrGreater
one =
    OneOrGreater 1


increment : OneOrGreater -> OneOrGreater
increment (OneOrGreater a) =
    OneOrGreater (a + 1)
