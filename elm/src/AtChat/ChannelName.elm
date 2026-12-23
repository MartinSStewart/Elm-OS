module AtChat.ChannelName exposing
    ( ChannelName(..)
    , fromString
    , maxLength
    , toString
    )

import AtChat.String.Nonempty exposing (NonemptyString(..))


{-| OpaqueVariants
-}
type ChannelName
    = ChannelName NonemptyString


maxLength : number
maxLength =
    50


fromString : String -> Result String ChannelName
fromString text =
    case String.trim text |> AtChat.String.Nonempty.fromString of
        Just nonempty ->
            if AtChat.String.Nonempty.length nonempty > maxLength then
                Err "Too long"

            else if AtChat.String.Nonempty.any (\char -> char == '\n' || char == '\u{000D}') nonempty then
                Err "Name can't contain line breaks"

            else
                ChannelName nonempty |> Ok

        Nothing ->
            Err "Can't be empty"


toString : ChannelName -> String
toString (ChannelName a) =
    AtChat.String.Nonempty.toString a
