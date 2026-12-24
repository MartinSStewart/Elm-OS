module Unsafe exposing
    ( ipv4
    , wpa2Password
    )

import Network.Ipv4
import Network.Wpa2Password


wpa2Password : String -> Network.Wpa2Password.Wpa2Password
wpa2Password text =
    case Network.Wpa2Password.fromString text of
        Ok ok ->
            ok

        Err _ ->
            unreachable 0


ipv4 : String -> Network.Ipv4.Ipv4
ipv4 text =
    case Network.Ipv4.fromString text of
        Ok ok ->
            ok

        Err _ ->
            unreachable 0


{-| SkipHaltCheck: never ending is what it is for.

Be very careful when using this!
-}
unreachable : Int -> a
unreachable v =
    unreachable (causeStackOverflow v)


{-| SkipHaltCheck: never ending is what it is for.
-}
causeStackOverflow : Int -> Int
causeStackOverflow value =
    causeStackOverflow value + 1
