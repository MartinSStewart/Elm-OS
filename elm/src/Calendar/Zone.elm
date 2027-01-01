module Calendar.Zone exposing
    ( Change
    , Zone(..)
    , fromName
    , minutesOfDay
    , offsetAtLocal
    , offsetAtUtc
    )

{-| Time zones, for calendar events at any time of year: Clock only knows the offset from
UTC right now (from the weather forecast), which is an hour out on the other side of a
daylight saving change.

A time here is a number of minutes: `Date.toRataDie day * minutesOfDay + minutes into the day`,
either in UTC or on a zone's own clocks ("local"). Offsets are minutes to add to UTC.

-}

import Calendar.ZoneData
import Date exposing (Date)
import Time


type Zone
    = Fixed Int
      -- `start` is on standard time's clocks, `end` on daylight time's.
    | Daylight { standard : Int, daylight : Int, start : Change, end : Change }


{-| Like "the second Sunday of March at 02:00": `week` 1 to 4, or 5 for the last one, and
`weekday` 0 for Sunday. `minutes` after midnight can be below 0 or above a day.
-}
type alias Change =
    { month : Int, week : Int, weekday : Int, minutes : Int }


minutesOfDay : Int
minutesOfDay =
    1440


{-| The zone called this, such as "Europe/Stockholm".
-}
fromName : String -> Maybe Zone
fromName name =
    String.lines Calendar.ZoneData.table
        |> List.filterMap
            (\line ->
                case String.words line of
                    rule :: names ->
                        if List.member name names then
                            parsePosix rule

                        else
                            Nothing

                    [] ->
                        Nothing
            )
        |> List.head


{-| The offset at a UTC time.
-}
offsetAtUtc : Zone -> Int -> Int
offsetAtUtc zone utc =
    case zone of
        Fixed offset ->
            offset

        Daylight { standard, daylight, start, end } ->
            let
                year : Int
                year =
                    yearOf (utc + standard)
            in
            if between (changeAt year start - standard) (changeAt year end - daylight) utc then
                daylight

            else
                standard


{-| The offset at a time on the zone's own clocks. In the hour that happens twice, or not at
all, it picks one of the two.
-}
offsetAtLocal : Zone -> Int -> Int
offsetAtLocal zone local =
    case zone of
        Fixed offset ->
            offset

        Daylight { standard, daylight, start, end } ->
            let
                year : Int
                year =
                    yearOf local
            in
            if between (changeAt year start) (changeAt year end) local then
                daylight

            else
                standard


{-| Whether daylight time is on at `time`, which south of the equator is from `start` over
new year to `end`.
-}
between : Int -> Int -> Int -> Bool
between start end time =
    if start < end then
        time >= start && time < end

    else
        time >= start || time < end


yearOf : Int -> Int
yearOf time =
    Date.year (Date.fromRataDie (time // minutesOfDay))


changeAt : Int -> Change -> Int
changeAt year change =
    let
        month : Time.Month
        month =
            Date.numberToMonth change.month

        first : Date
        first =
            Date.fromCalendarDate year month 1

        day : Int
        day =
            Date.toRataDie first
                + modBy 7 (change.weekday - modBy 7 (Date.weekdayNumber first))
                + 7
                * (change.week - 1)

        inMonth : Int
        inMonth =
            if Date.month (Date.fromRataDie day) == month then
                day

            else
                day - 7
    in
    inMonth * minutesOfDay + change.minutes


{-| A POSIX TZ string, such as "CET-1CEST,M3.5.0,M10.5.0/3". Its offsets count westward.
-}
parsePosix : String -> Maybe Zone
parsePosix string =
    case String.split "," string of
        [ offsets ] ->
            case takeName (String.toList offsets) |> Maybe.andThen takeTime of
                Just ( west, _ ) ->
                    Just (Fixed (negate west))

                Nothing ->
                    Nothing

        [ offsets, start, end ] ->
            case takeName (String.toList offsets) |> Maybe.andThen takeTime of
                Just ( standardWest, afterStandard ) ->
                    case takeName afterStandard of
                        Just afterName ->
                            let
                                standard : Int
                                standard =
                                    negate standardWest

                                daylight : Int
                                daylight =
                                    case takeTime afterName of
                                        Just ( daylightWest, _ ) ->
                                            negate daylightWest

                                        Nothing ->
                                            standard + 60
                            in
                            Maybe.map2
                                (\startChange endChange ->
                                    Daylight
                                        { standard = standard
                                        , daylight = daylight
                                        , start = startChange
                                        , end = endChange
                                        }
                                )
                                (parseChange start)
                                (parseChange end)

                        Nothing ->
                            Nothing

                Nothing ->
                    Nothing

        _ ->
            Nothing


{-| What is after a zone's abbreviation: "CET" or "<+0330>".
-}
takeName : List Char -> Maybe (List Char)
takeName chars =
    case chars of
        '<' :: rest ->
            case dropWhile (\c -> c /= '>') rest of
                _ :: after ->
                    Just after

                [] ->
                    Nothing

        first :: _ ->
            if Char.isAlpha first then
                Just (dropWhile Char.isAlpha chars)

            else
                Nothing

        [] ->
            Nothing


dropWhile : (a -> Bool) -> List a -> List a
dropWhile keep list =
    case list of
        first :: rest ->
            if keep first then
                dropWhile keep rest

            else
                list

        [] ->
            []


{-| "-1", "5:45" or "25" at the start, in minutes, and what is after it.
-}
takeTime : List Char -> Maybe ( Int, List Char )
takeTime chars =
    let
        ( sign, unsigned ) =
            case chars of
                '-' :: rest ->
                    ( -1, rest )

                '+' :: rest ->
                    ( 1, rest )

                _ ->
                    ( 1, chars )

        isPart : Char -> Bool
        isPart c =
            Char.isDigit c || c == ':'

        text : String
        text =
            String.fromList (takeWhile isPart unsigned)
    in
    case List.map String.toInt (String.split ":" text) of
        (Just hours) :: rest ->
            let
                minutes : Int
                minutes =
                    case rest of
                        (Just m) :: _ ->
                            m

                        _ ->
                            0
            in
            Just ( sign * (hours * 60 + minutes), dropWhile isPart unsigned )

        _ ->
            Nothing


takeWhile : (a -> Bool) -> List a -> List a
takeWhile keep list =
    case list of
        first :: rest ->
            if keep first then
                first :: takeWhile keep rest

            else
                []

        [] ->
            []


{-| "M3.5.0/3": the last (5) Sunday (0) of March (3), at 03:00 (02:00 without the "/").
-}
parseChange : String -> Maybe Change
parseChange string =
    let
        ( date, time ) =
            case String.split "/" string of
                [ d, t ] ->
                    ( d, Maybe.map Tuple.first (takeTime (String.toList t)) )

                _ ->
                    ( string, Just 120 )
    in
    case
        ( String.startsWith "M" date
        , List.filterMap String.toInt (String.split "." (String.dropLeft 1 date))
        , time
        )
    of
        ( True, [ month, week, weekday ], Just minutes ) ->
            Just { month = month, week = week, weekday = weekday, minutes = minutes }

        _ ->
            Nothing
