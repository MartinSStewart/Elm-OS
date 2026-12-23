module AtChat.IdArray exposing
    ( IdArray(..)
    , empty
    , get
    , length
    , toArray
    )

import Array exposing (Array)
import AtChat.Id as Id exposing (Id)


{-| OpaqueVariants
-}
type IdArray k v
    = IdArray (Array v)


get : Id k -> IdArray k v -> Maybe v
get key (IdArray array) =
    Array.get (Id.toInt key) array


empty : IdArray k a
empty =
    IdArray Array.empty


length : IdArray k v -> Int
length (IdArray array) =
    Array.length array


toArray : IdArray k v -> Array v
toArray (IdArray array) =
    array
