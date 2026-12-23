module AtChat.FileName exposing
    ( FileName(..)
    , toString
    )

import AtChat.String.Nonempty exposing (NonemptyString(..))


type FileName
    = FileName NonemptyString


toString : FileName -> String
toString (FileName a) =
    AtChat.String.Nonempty.toString a
