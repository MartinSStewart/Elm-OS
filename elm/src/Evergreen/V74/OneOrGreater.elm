module Evergreen.V74.OneOrGreater exposing (..)

{-| OpaqueVariants
-}

import Evergreen.V59.OneOrGreater exposing (OneOrGreater(..))


one : OneOrGreater
one =
    OneOrGreater 1


{-| The number, or 1 if it is less.
-}
atLeastOne : Int -> OneOrGreater
atLeastOne a =
    OneOrGreater (max 1 a)
