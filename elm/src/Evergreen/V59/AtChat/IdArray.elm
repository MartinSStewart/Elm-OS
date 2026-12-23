module Evergreen.V59.AtChat.IdArray exposing (..)

import Array exposing (Array)
import Evergreen.V59.AtChat.Id as Id exposing (Id)


{-| OpaqueVariants
-}
type IdArray k v
    = IdArray (Array v)
