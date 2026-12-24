module Clock exposing (age, date, longClock, timeOnly, timeWithSeconds, toString, utcOffsetLabel)

{-| The date and time to show, from the host's wall clock (HostMessage.Tick).

Elm OS has no time zone database: the offset from UTC comes from the weather forecast
(open-meteo works it out from where this computer is, daylight saving included), and
until there is one the time is shown in UTC.

-}

import Date exposing (Date)
import Time


{-| Like "Sunday 15 November, 14:05", or "Sunday 15 November, 13:05 UTC" without an
offset (in minutes from UTC).
-}
toString : Maybe Int -> Time.Posix -> String
toString utcOffsetMinutes time =
    let
        zone =
            Time.customZone (Maybe.withDefault 0 utcOffsetMinutes) []

        two n =
            String.padLeft 2 '0' (String.fromInt n)
    in
    weekday (Time.toWeekday zone time)
        ++ " "
        ++ String.fromInt (Time.toDay zone time)
        ++ " "
        ++ month (Time.toMonth zone time)
        ++ ", "
        ++ two (Time.toHour zone time)
        ++ ":"
        ++ two (Time.toMinute zone time)
        ++ (case utcOffsetMinutes of
                Just _ ->
                    ""

                Nothing ->
                    " UTC"
           )


{-| Like "14:05:09", with the offset in minutes from UTC.
-}
timeWithSeconds : Int -> Time.Posix -> String
timeWithSeconds utcOffsetMinutes time =
    let
        zone =
            Time.customZone utcOffsetMinutes []

        two n =
            String.padLeft 2 '0' (String.fromInt n)
    in
    two (Time.toHour zone time)
        ++ ":"
        ++ two (Time.toMinute zone time)
        ++ ":"
        ++ two (Time.toSecond zone time)


{-| Like "Thursday 24 December 2026".
-}
date : Date -> String
date day =
    weekday (Date.weekday day)
        ++ " "
        ++ String.fromInt (Date.day day)
        ++ " "
        ++ month (Date.month day)
        ++ " "
        ++ String.fromInt (Date.year day)


{-| Like "UTC", "UTC+1" or "UTC-3:30".
-}
utcOffsetLabel : Int -> String
utcOffsetLabel minutes =
    if minutes == 0 then
        "UTC"

    else
        (if minutes < 0 then
            "UTC-"

         else
            "UTC+"
        )
            ++ String.fromInt (abs minutes // 60)
            ++ (if modBy 60 (abs minutes) == 0 then
                    ""

                else
                    ":" ++ String.padLeft 2 '0' (String.fromInt (modBy 60 (abs minutes)))
               )


{-| Like "14:05", or "13:05 UTC" without an offset: for when there's no room for the date.
-}
timeOnly : Maybe Int -> Time.Posix -> String
timeOnly utcOffsetMinutes time =
    let
        zone =
            Time.customZone (Maybe.withDefault 0 utcOffsetMinutes) []

        two n =
            String.padLeft 2 '0' (String.fromInt n)
    in
    two (Time.toHour zone time)
        ++ ":"
        ++ two (Time.toMinute zone time)
        ++ (case utcOffsetMinutes of
                Just _ ->
                    ""

                Nothing ->
                    " UTC"
           )


{-| How long ago `created` (seconds since 1970) was, such as "3h"; nothing until the time
is known.
-}
age : Maybe Time.Posix -> Int -> String
age time created =
    case time of
        Just now ->
            let
                seconds : Int
                seconds =
                    max 0 (Time.posixToMillis now // 1000 - created)
            in
            if seconds < 3600 then
                String.fromInt (seconds // 60) ++ "m"

            else if seconds < 86400 then
                String.fromInt (seconds // 3600) ++ "h"

            else if seconds < 86400 * 365 then
                String.fromInt (seconds // 86400) ++ "d"

            else
                String.fromInt (seconds // (86400 * 365)) ++ "y"

        Nothing ->
            ""


{-| Milliseconds as minutes and seconds, or hours, minutes and seconds: 1:05, 1:01:05
-}
longClock : Int -> String
longClock ms =
    let
        two : Int -> String
        two number =
            String.padLeft 2 '0' (String.fromInt (modBy 60 number))

        seconds : Int
        seconds =
            ms // 1000
    in
    if seconds >= 3600 then
        String.fromInt (seconds // 3600) ++ ":" ++ two (seconds // 60) ++ ":" ++ two seconds

    else
        String.fromInt (seconds // 60) ++ ":" ++ two seconds


weekday : Time.Weekday -> String
weekday day =
    case day of
        Time.Mon ->
            "Monday"

        Time.Tue ->
            "Tuesday"

        Time.Wed ->
            "Wednesday"

        Time.Thu ->
            "Thursday"

        Time.Fri ->
            "Friday"

        Time.Sat ->
            "Saturday"

        Time.Sun ->
            "Sunday"


month : Time.Month -> String
month m =
    case m of
        Time.Jan ->
            "January"

        Time.Feb ->
            "February"

        Time.Mar ->
            "March"

        Time.Apr ->
            "April"

        Time.May ->
            "May"

        Time.Jun ->
            "June"

        Time.Jul ->
            "July"

        Time.Aug ->
            "August"

        Time.Sep ->
            "September"

        Time.Oct ->
            "October"

        Time.Nov ->
            "November"

        Time.Dec ->
            "December"
