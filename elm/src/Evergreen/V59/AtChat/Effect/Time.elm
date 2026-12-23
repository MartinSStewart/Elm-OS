module Evergreen.V59.AtChat.Effect.Time exposing (..)

{-| The parts of lamdera/program-test's Effect.Time that at-chat's code uses. `Zone` is a
copy of elm/time's, whose constructor elm/time doesn't expose: at-chat sends one with each
message, and Lamdera writes it as this structure. The functions work as elm/time's do.
-}

import Time


type alias Posix =
    Time.Posix


type Zone
    = Zone Int (List Era)


type alias Era =
    { start : Int
    , offset : Int
    }
