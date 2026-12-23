module NonemptyString exposing
    ( NonemptyString(..)
    , any
    , fromString
    , head
    , length
    , tail
    , toString
    )

{-| A string with at least one character.
-}


type NonemptyString
    = NonemptyString Char String


{-| Get the length of a nonempty string.
-}
length : NonemptyString -> Int
length nonempty =
    String.length (toString nonempty)


{-| Determine whether _any_ characters pass the test.
-}
any : (Char -> Bool) -> NonemptyString -> Bool
any anyFunc nonempty =
    String.any anyFunc (toString nonempty)


{-| Create a nonempty string from an ordinary string, failing on the empty string.
-}
fromString : String -> Maybe NonemptyString
fromString text =
    case String.uncons text of
        Just ( head_, tail_ ) ->
            NonemptyString head_ tail_ |> Just

        Nothing ->
            Nothing


{-| Convert to an ordinary string.
-}
toString : NonemptyString -> String
toString (NonemptyString head_ tail_) =
    String.cons head_ tail_


{-| Get the first character in the nonempty string.
-}
head : NonemptyString -> Char
head (NonemptyString head_ _) =
    head_


{-| Return all the characters after the first one.
-}
tail : NonemptyString -> String
tail (NonemptyString _ tail_) =
    tail_
