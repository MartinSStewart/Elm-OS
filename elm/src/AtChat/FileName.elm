module AtChat.FileName exposing
    ( FileName(..)
    , codec
    , fromString
    , toString
    )

import AtChat.Serialize as Serialize
import AtChat.String.Nonempty exposing (NonemptyString(..))


type FileName
    = FileName NonemptyString


fromString : String -> FileName
fromString text =
    case
        String.trim text
            |> String.left 1024
            |> String.filter (\char -> char /= '\n' && char /= '\u{000D}' && char /= '/' && char /= '\\')
            |> AtChat.String.Nonempty.fromString
    of
        Just nonempty ->
            FileName nonempty

        Nothing ->
            FileName (NonemptyString 'f' "ile")


toString : FileName -> String
toString (FileName a) =
    AtChat.String.Nonempty.toString a


codec : Serialize.Codec e FileName
codec =
    Serialize.map fromString toString Serialize.string
