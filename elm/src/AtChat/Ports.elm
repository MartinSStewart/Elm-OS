module AtChat.Ports exposing
    ( RegisterPushSubscription(..)
    , SubscribeData
    , SubscribeKeys
    )

import AtChat.Effect.Time as Time
import AtChat.Url as Url exposing (Url)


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
