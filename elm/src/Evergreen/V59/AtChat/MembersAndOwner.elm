module Evergreen.V59.AtChat.MembersAndOwner exposing (..)

import SeqDict exposing (SeqDict)


{-| OpaqueVariants
-}
type MembersAndOwner userId a
    = MembersAndOwner (SeqDict userId a) userId
