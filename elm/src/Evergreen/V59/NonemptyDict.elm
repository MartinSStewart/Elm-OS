module Evergreen.V59.NonemptyDict exposing (..)

import Evergreen.V59.Nonempty exposing (Nonempty(..))
import SeqDict exposing (SeqDict)


{-| A SeqDict with at least one entry (from at-chat, MIT, by Martin Stewart).
-}
type
    NonemptyDict id a
    -- id and a represent the last inserted key-value pair
    = NonemptyDict id a (SeqDict id a)
