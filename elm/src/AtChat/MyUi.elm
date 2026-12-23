module AtChat.MyUi exposing
    ( allMonths
    , datestamp
    , monthToString
    , timestamp
    )

import AtChat.Effect.Time as Time
import Time as ElmTime exposing (Month(..))


datestamp : Time.Zone -> Time.Posix -> String
datestamp timezone time =
    monthToString (Time.toMonth timezone time)
        ++ " "
        ++ String.fromInt (Time.toDay timezone time)
        ++ ", "
        ++ String.fromInt (Time.toYear timezone time)


allMonths : List Month
allMonths =
    [ Jan, Feb, Mar, Apr, May, Jun, Jul, Aug, Sep, Oct, Nov, Dec ]


monthToString : Month -> String
monthToString month =
    case month of
        Jan ->
            "January"

        Feb ->
            "February"

        Mar ->
            "March"

        Apr ->
            "April"

        May ->
            "May"

        Jun ->
            "June"

        Jul ->
            "July"

        Aug ->
            "August"

        Sep ->
            "September"

        Oct ->
            "October"

        Nov ->
            "November"

        Dec ->
            "December"


timestamp : Time.Posix -> Time.Zone -> String
timestamp time zone =
    String.padLeft 2 '0' (String.fromInt (Time.toHour zone time))
        ++ ":"
        ++ String.padLeft 2 '0' (String.fromInt (Time.toMinute zone time))
