module CalendarTest exposing (suite)

import Calendar
import Calendar.ICal
import Calendar.Zone
import Date
import Dict
import Expect
import Test exposing (Test)
import Time


suite : Test
suite =
    Test.describe "Calendar"
        [ Test.describe "time zones"
            [ Test.test "Stockholm is UTC+1 in winter and UTC+2 in summer"
                (\_ ->
                    ( offsetOn "Europe/Stockholm" 2026 1 15, offsetOn "Europe/Stockholm" 2026 7 15 )
                        |> Expect.equal ( Just 60, Just 120 )
                )
            , Test.test "Sydney's daylight time runs over new year"
                (\_ ->
                    ( offsetOn "Australia/Sydney" 2026 1 15, offsetOn "Australia/Sydney" 2026 7 15 )
                        |> Expect.equal ( Just 660, Just 600 )
                )
            , Test.test "changes on the right day"
                (\_ ->
                    -- 29 March 2026 is the last Sunday of March.
                    ( offsetOn "Europe/Stockholm" 2026 3 28, offsetOn "Europe/Stockholm" 2026 3 30 )
                        |> Expect.equal ( Just 60, Just 120 )
                )
            , Test.test "an unknown zone"
                (\_ -> Calendar.Zone.fromName "Mars/Olympus" |> Expect.equal Nothing)
            , Test.test "every rule in the table parses"
                (\_ ->
                    [ "UTC", "Asia/Kolkata", "America/Santiago", "Europe/Dublin", "America/Nuuk", "Asia/Jerusalem" ]
                        |> List.filter (\name -> Calendar.Zone.fromName name == Nothing)
                        |> Expect.equalLists []
                )
            ]
        , Test.describe "iCal"
            [ Test.test "a file that isn't a calendar"
                (\_ -> Calendar.ICal.parse "<html></html>" |> Expect.err)
            , Test.test "a UTC time shows in local time, winter and summer"
                (\_ ->
                    days "Europe/Stockholm"
                        ( day 2026 1 1, day 2026 7 31 )
                        [ event [ "DTSTART:20260115T120000Z", "SUMMARY:Winter" ]
                        , event [ "DTSTART:20260715T120000Z", "SUMMARY:Summer" ]
                        ]
                        |> Expect.equal [ ( "2026-01-15", "13:00 Winter" ), ( "2026-07-15", "14:00 Summer" ) ]
                )
            , Test.test "a time in another zone, across daylight saving"
                (\_ ->
                    days "Europe/Stockholm"
                        ( day 2026 3 1, day 2026 3 31 )
                        [ event
                            [ "DTSTART;TZID=America/New_York:20260302T090000"
                            , "RRULE:FREQ=WEEKLY;COUNT=5"
                            , "SUMMARY:Call"
                            ]
                        ]
                        |> Expect.equal
                            [ ( "2026-03-02", "15:00 Call" )
                            , ( "2026-03-09", "14:00 Call" )
                            , ( "2026-03-16", "14:00 Call" )
                            , ( "2026-03-23", "14:00 Call" )
                            , ( "2026-03-30", "15:00 Call" )
                            ]
                )
            , Test.test "a zone only the file knows"
                (\_ ->
                    days "Europe/Stockholm"
                        ( day 2026 1 1, day 2026 7 31 )
                        [ [ "BEGIN:VTIMEZONE"
                          , "TZID:Eastern Standard Time"
                          , "BEGIN:STANDARD"
                          , "DTSTART:16010101T020000"
                          , "TZOFFSETFROM:-0400"
                          , "TZOFFSETTO:-0500"
                          , "RRULE:FREQ=YEARLY;BYDAY=1SU;BYMONTH=11"
                          , "END:STANDARD"
                          , "BEGIN:DAYLIGHT"
                          , "DTSTART:16010101T020000"
                          , "TZOFFSETFROM:-0500"
                          , "TZOFFSETTO:-0400"
                          , "RRULE:FREQ=YEARLY;BYDAY=2SU;BYMONTH=3"
                          , "END:DAYLIGHT"
                          , "END:VTIMEZONE"
                          ]
                        , event [ "DTSTART;TZID=\"Eastern Standard Time\":20260115T090000", "SUMMARY:A" ]
                        , event [ "DTSTART;TZID=\"Eastern Standard Time\":20260715T090000", "SUMMARY:B" ]
                        ]
                        |> Expect.equal [ ( "2026-01-15", "15:00 A" ), ( "2026-07-15", "15:00 B" ) ]
                )
            , Test.test "all-day events don't move, and the end day is left out"
                (\_ ->
                    days "Pacific/Auckland"
                        ( day 2026 12 1, day 2026 12 31 )
                        [ event [ "DTSTART;VALUE=DATE:20261224", "DTEND;VALUE=DATE:20261227", "SUMMARY:Holiday" ] ]
                        |> Expect.equal
                            [ ( "2026-12-24", "Holiday" ), ( "2026-12-25", "Holiday" ), ( "2026-12-26", "Holiday" ) ]
                )
            , Test.test "a yearly all-day event from long ago"
                (\_ ->
                    days "Europe/Stockholm"
                        ( day 2026 12 1, day 2026 12 31 )
                        [ event [ "DTSTART;VALUE=DATE:19901212", "RRULE:FREQ=YEARLY", "SUMMARY:Birthday" ] ]
                        |> Expect.equal [ ( "2026-12-12", "Birthday" ) ]
                )
            , Test.test "weekly on two days, one deleted, one moved, one cancelled, until a day"
                (\_ ->
                    days "UTC"
                        ( day 2026 6 1, day 2026 6 30 )
                        [ event
                            [ "UID:1"
                            , "DTSTART:20260601T100000Z"
                            , "DTEND:20260601T110000Z"
                            , "RRULE:FREQ=WEEKLY;BYDAY=MO,WE;UNTIL=20260617T100000Z"
                            , "EXDATE:20260603T100000Z"
                            , "SUMMARY:Gym"
                            ]
                        , event
                            [ "UID:1"
                            , "RECURRENCE-ID:20260608T100000Z"
                            , "DTSTART:20260609T170000Z"
                            , "SUMMARY:Gym late"
                            ]
                        , event
                            [ "UID:1"
                            , "RECURRENCE-ID:20260610T100000Z"
                            , "DTSTART:20260610T100000Z"
                            , "STATUS:CANCELLED"
                            ]
                        ]
                        |> Expect.equal
                            [ ( "2026-06-01", "10:00 Gym" )
                            , ( "2026-06-09", "17:00 Gym late" )
                            , ( "2026-06-15", "10:00 Gym" )
                            , ( "2026-06-17", "10:00 Gym" )
                            ]
                )
            , Test.test "every other week"
                (\_ ->
                    repeated "RRULE:FREQ=WEEKLY;INTERVAL=2" ( day 2026 6 1, day 2026 6 30 )
                        |> Expect.equal [ "2026-06-01", "2026-06-15", "2026-06-29" ]
                )
            , Test.test "the last Friday of each month"
                (\_ ->
                    repeated "RRULE:FREQ=MONTHLY;BYDAY=-1FR" ( day 2026 7 1, day 2026 9 30 )
                        |> Expect.equal [ "2026-07-31", "2026-08-28", "2026-09-25" ]
                )
            , Test.test "the last weekday of each month"
                (\_ ->
                    repeated "RRULE:FREQ=MONTHLY;BYDAY=MO,TU,WE,TH,FR;BYSETPOS=-1" ( day 2026 7 1, day 2026 8 31 )
                        |> Expect.equal [ "2026-07-31", "2026-08-31" ]
                )
            , Test.test "a count of daily ones ends"
                (\_ ->
                    repeated "RRULE:FREQ=DAILY;COUNT=3" ( day 2026 6 1, day 2026 6 30 )
                        |> Expect.equal [ "2026-06-01", "2026-06-02", "2026-06-03" ]
                )
            , Test.test "the 31st skips shorter months"
                (\_ ->
                    days "UTC"
                        ( day 2026 1 1, day 2026 5 30 )
                        [ event [ "DTSTART;VALUE=DATE:20260131", "RRULE:FREQ=MONTHLY", "SUMMARY:Rent" ] ]
                        |> List.map Tuple.first
                        |> Expect.equal [ "2026-01-31", "2026-03-31" ]
                )
            , Test.test "folded lines and escaped text"
                (\_ ->
                    days "UTC"
                        ( day 2026 6 1, day 2026 6 1 )
                        [ [ "BEGIN:VEVENT"
                          , "DTSTART:20260601T100000Z"
                          , "SUMMARY:Lunch\\, then"
                          , "  a walk"
                          , "END:VEVENT"
                          ]
                        ]
                        |> Expect.equal [ ( "2026-06-01", "10:00 Lunch, then a walk" ) ]
                )
            ]
        , Test.describe "reminders"
            [ Test.test "once, ten minutes before"
                (\_ ->
                    let
                        model : Calendar.Model
                        model =
                            { init | events = Dict.singleton (day 2026 6 1) [ "15:00 Dentist", "Buy milk" ] }

                        ( first, early, _ ) =
                            at 12 49 model

                        ( second, due, _ ) =
                            at 12 50 first

                        ( _, again, _ ) =
                            at 12 51 second
                    in
                    ( early, due, again )
                        |> Expect.equal ( [], [ "Dentist at 15:00" ], [] )
                )
            , Test.test "one that started while the computer slept is still told"
                (\_ ->
                    let
                        ( first, _, _ ) =
                            at 8 0 { init | events = Dict.singleton (day 2026 6 1) [ "15:00 Dentist" ] }

                        ( _, afterSleep, _ ) =
                            at 16 0 first
                    in
                    afterSleep |> Expect.equal [ "Dentist was at 15:00" ]
                )
            , Test.test "when the next one is due"
                (\_ ->
                    let
                        model : Calendar.Model
                        model =
                            { init | events = Dict.singleton (day 2026 6 1) [ "15:00 Dentist" ] }

                        next : Time.Posix -> Maybe Time.Posix
                        next after =
                            Calendar.nextReminder
                                after
                                { utcOffsetMinutes = Just 120, timeZone = Just "Europe/Stockholm" }
                                model
                    in
                    ( next (utc 8 0), next (utc 12 50) )
                        |> Expect.equal ( Just (utc 12 50), Nothing )
                )
            , Test.test "not before the time zone is known"
                (\_ ->
                    let
                        ( _, reminders, _ ) =
                            Calendar.tick
                                { time = utc 14 55, utcOffsetMinutes = Nothing, timeZone = Nothing, online = False }
                                { init | events = Dict.singleton (day 2026 6 1) [ "15:00 Dentist" ] }
                    in
                    reminders |> Expect.equal []
                )
            ]
        ]


init : Calendar.Model
init =
    Calendar.init


{-| 1 June 2026, this time of day in UTC.
-}
utc : Int -> Int -> Time.Posix
utc hour minute =
    Time.millisToPosix ((day 2026 6 1 - day 1970 1 1) * 86400000 + (hour * 60 + minute) * 60000)


at : Int -> Int -> Calendar.Model -> ( Calendar.Model, List String, Calendar.OutMsg )
at hour minute model =
    Calendar.tick
        { time = utc hour minute, utcOffsetMinutes = Just 120, timeZone = Just "Europe/Stockholm", online = False }
        model


day : Int -> Int -> Int -> Int
day year month date =
    Date.toRataDie (Date.fromCalendarDate year (Date.numberToMonth month) date)


offsetOn : String -> Int -> Int -> Int -> Maybe Int
offsetOn name year month date =
    Maybe.map
        (\zone -> Calendar.Zone.offsetAtUtc zone (day year month date * Calendar.Zone.minutesOfDay + 720))
        (Calendar.Zone.fromName name)


event : List String -> List String
event lines =
    "BEGIN:VEVENT" :: lines ++ [ "END:VEVENT" ]


{-| Each day's events in a calendar with these lines, as seen in the zone.
-}
days : String -> ( Int, Int ) -> List (List String) -> List ( String, String )
days zoneName ( first, last ) components =
    case
        ( Calendar.Zone.fromName zoneName
        , Calendar.ICal.parse
            (String.join "\u{000D}\n" ("BEGIN:VCALENDAR" :: List.concat components ++ [ "END:VCALENDAR" ]))
        )
    of
        ( Just zone, Ok calendar ) ->
            Calendar.ICal.occurrences zone { first = first, last = last } calendar.events
                |> Dict.toList
                |> List.concatMap
                    (\( date, list ) ->
                        List.map
                            (\occurrence ->
                                ( Date.toIsoString (Date.fromRataDie date)
                                , if occurrence.allDay then
                                    occurrence.summary

                                  else
                                    String.padLeft 2 '0' (String.fromInt (occurrence.startMinutes // 60))
                                        ++ ":"
                                        ++ String.padLeft 2 '0' (String.fromInt (modBy 60 occurrence.startMinutes))
                                        ++ " "
                                        ++ occurrence.summary
                                )
                            )
                            list
                    )

        _ ->
            [ ( "error", "didn't parse" ) ]


{-| The days of an all-day event that starts on 1 June 2026 (or the rule's first day after).
-}
repeated : String -> ( Int, Int ) -> List String
repeated rule range =
    let
        start : String
        start =
            if String.contains "BYDAY" rule then
                if String.contains "BYSETPOS" rule then
                    "20260630"

                else
                    "20260626"

            else
                "20260601"
    in
    days "UTC" range [ event [ "DTSTART;VALUE=DATE:" ++ start, rule, "SUMMARY:X" ] ]
        |> List.map Tuple.first
