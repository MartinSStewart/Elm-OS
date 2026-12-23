module Evergreen.V59.AtChat.Ports exposing (..)

import Evergreen.V59.AtChat.Effect.Time as Time
import Evergreen.V59.AtChat.Url as Url exposing (Url)


type RegisterPushSubscription
    = GotSubscribeData SubscribeData
    | SubscribeJsException String


type alias SubscribeData =
    { endpoint : Url
    , expirationTime : Maybe Time.Posix
    , keys : SubscribeKeys
    }


type alias SubscribeKeys =
    { auth : String, p256dh : String }
