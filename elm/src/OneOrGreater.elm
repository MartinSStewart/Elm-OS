module OneOrGreater exposing
    ( OneOrGreater(..)
    , atLeastOne
    , chunksOf
    , increment
    , one
    , toInt
    )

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


toInt : OneOrGreater -> Int
toInt (OneOrGreater a) =
    a


increment : OneOrGreater -> OneOrGreater
increment (OneOrGreater a) =
    OneOrGreater (a + 1)


{-| The list cut into lists of this many, the last one with what is left. With a size of 0 it would
never end, so the size can't be an Int.
-}
chunksOf : OneOrGreater -> List a -> List (List a)
chunksOf ((OneOrGreater size) as sizeOfChunk) list =
    if List.isEmpty list then
        []

    else
        List.take size list :: chunksOf sizeOfChunk (List.drop size list)
