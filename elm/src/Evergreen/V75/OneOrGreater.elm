module Evergreen.V75.OneOrGreater exposing (..)

{-| OpaqueVariants
-}


type OneOrGreater
    = OneOrGreater Int


one : OneOrGreater
one =
    OneOrGreater 1


{-| The number, or 1 if it is less.
-}
atLeastOne : Int -> OneOrGreater
atLeastOne a =
    OneOrGreater (max 1 a)
