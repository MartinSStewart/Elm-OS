module Evergreen.V65.AtChat.VisibleMessages exposing (..)

import Evergreen.V65.AtChat.Id as Id exposing (Id)
import Evergreen.V65.AtChat.Message as Message
import Evergreen.V65.AtChat.MessageArray as MessageArray exposing (MessageArray)


type alias VisibleMessages messageId =
    { oldest : Id messageId, count : Int, loadingMessages : Bool }


{-| A page of messages to load. `PageBefore` is the page that ends just before the given message,
`PageFrom` the page that starts at it.
-}
type PageRequest messageId
    = PageBefore (Id messageId)
    | PageFrom (Id messageId)


empty : VisibleMessages messageId
empty =
    { oldest = Id.fromInt 0, count = 0, loadingMessages = False }
