module AtChat.ChannelName exposing
    ( ChannelName(..)
    , fromString
    , fromStringLossy
    , maxLength
    , toString
    )

import NonemptyString exposing (NonemptyString(..))


{-| OpaqueVariants
-}
type ChannelName
    = ChannelName NonemptyString


maxLength : number
maxLength =
    50


fromString : String -> Result String ChannelName
fromString text =
    case String.trim text |> NonemptyString.fromString of
        Just nonempty ->
            if NonemptyString.length nonempty > maxLength then
                Err "Too long"

            else if NonemptyString.any (\char -> char == '\n' || char == '\u{000D}') nonempty then
                Err "Name can't contain line breaks"

            else
                ChannelName nonempty |> Ok

        Nothing ->
            Err "Can't be empty"


fromStringLossy : String -> ChannelName
fromStringLossy text =
    case
        String.trim text
            |> String.left maxLength
            |> String.filter (\char -> not (char == '\n' || char == '\u{000D}'))
            |> NonemptyString.fromString
    of
        Just nonempty ->
            ChannelName nonempty

        Nothing ->
            ChannelName (NonemptyString 'e' "mpty")


toString : ChannelName -> String
toString (ChannelName a) =
    NonemptyString.toString a
