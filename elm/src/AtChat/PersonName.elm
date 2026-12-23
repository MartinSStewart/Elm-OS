module AtChat.PersonName exposing
    ( PersonName(..)
    , fromString
    , maxLength
    , toString
    )

import AtChat.String.Nonempty exposing (NonemptyString(..))


{-| OpaqueVariants
-}
type PersonName
    = PersonName NonemptyString


maxLength : number
maxLength =
    32


fromString : String -> Result String PersonName
fromString text =
    case String.trim text |> AtChat.String.Nonempty.fromString of
        Just nonempty ->
            if AtChat.String.Nonempty.length nonempty > maxLength then
                Err "Too long"

            else if AtChat.String.Nonempty.any (\char -> char == '\n' || char == '\u{000D}' || char == '@') nonempty then
                Err "Name can't contain line breaks or @ symbol"

            else if
                AtChat.String.Nonempty.any
                    (\char ->
                        (Char.toCode char < 32)
                            || (char == '\u{00A0}')
                            || (char == '\u{200B}')
                            || (char == '\u{200C}')
                            || (char == '\u{200D}')
                            || (char == '\u{2060}')
                    )
                    nonempty
            then
                Err "Name can't contain special characters"

            else
                PersonName nonempty |> Ok

        Nothing ->
            Err "Can't be empty"


toString : PersonName -> String
toString (PersonName a) =
    AtChat.String.Nonempty.toString a
