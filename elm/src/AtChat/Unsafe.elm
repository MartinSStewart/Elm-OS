module AtChat.Unsafe exposing
    ( causeStackOverflow
    , channelName
    , unreachable
    )

import AtChat.ChannelName as ChannelName exposing (ChannelName)


channelName : String -> ChannelName
channelName a =
    case ChannelName.fromString a of
        Ok b ->
            b

        Err _ ->
            unreachable 0


{-| Be very careful when using this!
-}
unreachable : Int -> a
unreachable v =
    unreachable (causeStackOverflow v)


causeStackOverflow : Int -> Int
causeStackOverflow value =
    causeStackOverflow value + 1
