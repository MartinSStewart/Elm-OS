module AtChat.Effect.Time exposing
    ( Era
    , Month
    , Posix
    , Zone(..)
    , millisToPosix
    , posixToMillis
    , toDay
    , toHour
    , toMinute
    , toMonth
    , toYear
    , utc
    )

{-| The parts of lamdera/program-test's Effect.Time that at-chat's code uses. `Zone` is a
copy of elm/time's, whose constructor elm/time doesn't expose: at-chat sends one with each
message, and Lamdera writes it as this structure. The functions work as elm/time's do.
-}

import Time


type alias Posix =
    Time.Posix


type alias Month =
    Time.Month


type Zone
    = Zone Int (List Era)


type alias Era =
    { start : Int
    , offset : Int
    }


utc : Zone
utc =
    Zone 0 []


millisToPosix : Int -> Posix
millisToPosix =
    Time.millisToPosix


{-| The time as it is in UTC at the zone's offset then, so elm/time's UTC functions read
the zone's local time from it.
-}
shifted : Zone -> Posix -> Posix
shifted (Zone defaultOffset eras) time =
    let
        minutes : Int
        minutes =
            Time.posixToMillis time // 60000

        offset : Int
        offset =
            eras
                |> List.filter (\era -> era.start < minutes)
                |> List.head
                |> Maybe.map .offset
                |> Maybe.withDefault defaultOffset
    in
    Time.millisToPosix (Time.posixToMillis time + offset * 60000)


toYear : Zone -> Posix -> Int
toYear zone time =
    Time.toYear Time.utc (shifted zone time)


toMonth : Zone -> Posix -> Month
toMonth zone time =
    Time.toMonth Time.utc (shifted zone time)


toDay : Zone -> Posix -> Int
toDay zone time =
    Time.toDay Time.utc (shifted zone time)


toHour : Zone -> Posix -> Int
toHour zone time =
    Time.toHour Time.utc (shifted zone time)


toMinute : Zone -> Posix -> Int
toMinute zone time =
    Time.toMinute Time.utc (shifted zone time)


posixToMillis : Posix -> Int
posixToMillis =
    Time.posixToMillis
