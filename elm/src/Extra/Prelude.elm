module Extra.Prelude exposing (head, init, last)

{-| Taking apart a list that the code knows is not empty. eco's copy (named after
Haskell's `Prelude`) crashes on an empty list; Elm OS's copy can't, as a crash would
take down Elm OS's main program, so `head` and `last` take a value to give instead,
and `init` gives the empty list.

@docs head, init, last

-}

import Extra.List as List


{-| The first element of `items`, or `default` if there is none.
-}
head : a -> List a -> a
head default items =
    Maybe.withDefault default (List.head items)


{-| Every element of `items` but the last, in order (none for an empty list).
-}
init : List a -> List a
init items =
    Maybe.withDefault [] (List.init items)


{-| The last element of `items`, or `default` if there is none.
-}
last : a -> List a -> a
last default items =
    Maybe.withDefault default (List.last items)
