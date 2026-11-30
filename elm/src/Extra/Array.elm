module Extra.Array exposing (update)

import Array exposing (Array)


{-| Changes the element at `index` with `f`; outside the array, nothing changes.
-}
update : Int -> (a -> a) -> Array a -> Array a
update index f array =
    case Array.get index array of
        Just value ->
            Array.set index (f value) array

        Nothing ->
            array
