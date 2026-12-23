module Evergreen.V59.NonemptySet exposing (..)

import Evergreen.V59.Nonempty exposing (Nonempty(..))
import SeqSet exposing (SeqSet)


{-| A SeqSet with at least one item (from at-chat, MIT, by Martin Stewart).
-}
type
    NonemptySet a
    -- id and a represent the last inserted key-value pair
    = NonemptySet a (SeqSet a)
