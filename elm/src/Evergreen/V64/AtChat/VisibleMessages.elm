module Evergreen.V64.AtChat.VisibleMessages exposing (..)

import Evergreen.V59.AtChat.Id as Id exposing (Id)
import Evergreen.V59.AtChat.VisibleMessages exposing (PageRequest(..), VisibleMessages)
import Evergreen.V64.AtChat.Id as Id
import Evergreen.V64.AtChat.Message as Message
import Evergreen.V64.AtChat.MessageArray as MessageArray exposing (MessageArray)


empty : VisibleMessages messageId
empty =
    { oldest = Id.fromInt 0, count = 0, loadingMessages = False }
