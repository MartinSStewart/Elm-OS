module Evergreen.V64.AtChat.MessageArray exposing (..)

import Array exposing (Array)
import Evergreen.V59.AtChat.Id as Id exposing (Id)
import Evergreen.V64.AtChat.Id as Id
import Evergreen.V64.AtChat.Message as Message exposing (Message)


{-| OpaqueVariants

`start` and `end` are the range of indices this array spans (`start` is
inclusive, `end` is exclusive). `start` is only ever non-zero for the result of
`slice`, which keeps the indices of the values it contains rather than rebasing
them to zero.

-}
type MessageArray messageId userId channelId
    = MessageArray
        { start : Int
        , end : Int
        , runs : Array (Run messageId userId channelId)
        }


{-| Opaque. A group of values at consecutive indices. `values` is never empty.
-}
type alias Run messageId userId channelId =
    { start : Int, values : Array (Message messageId userId channelId) }


empty : MessageArray k v c
empty =
    MessageArray { start = 0, end = 0, runs = Array.empty }
