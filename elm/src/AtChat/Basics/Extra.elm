module AtChat.Basics.Extra exposing (maxSafeInteger)

{-| The maximum _safe_ value for an integer, defined as `2^53 - 1`. Anything
larger than that and behaviour becomes mathematically unsound.

    maxSafeInteger + 1 --> maxSafeInteger + 2

-}


maxSafeInteger : number
maxSafeInteger =
    2 ^ 53 - 1
