module Calendar.ICal exposing
    ( Calendar
    , Event
    , Frequency(..)
    , Occurrence
    , Repeat
    , occurrences
    , parse
    )

{-| Reads an iCalendar file (RFC 5545), which is what a calendar's "secret address" gives,
and says which events are on which days.

Times are Calendar.Zone's minutes, on the clocks of the event's own zone.

Not handled: repeats more often than daily (only the first one shows), and repeats by week
number or day of the year.

-}

import Calendar.Zone
import Date exposing (Date)
import Dict exposing (Dict)
import Set exposing (Set)


type alias Calendar =
    { name : Maybe String
    , events : List Event
    }


type alias Event =
    { summary : String
    , start : Int
    , -- In minutes; whole days for an all-day event.
      duration : Int
    , allDay : Bool
    , -- Nothing for a time that is the same on every clock ("10:00 wherever you are").
      zone : Maybe Calendar.Zone.Zone
    , repeat : Maybe Repeat
    , -- Starts the repeat leaves out: deleted, or changed (then an event of their own).
      excluded : List Int
    }


type Frequency
    = Daily
    | Weekly
    | Monthly
    | Yearly


type alias Repeat =
    { frequency : Frequency
    , interval : Int
    , -- The last start there can be (COUNT is turned into this).
      until : Maybe Int
    , -- Weekdays (Monday is 1), each with which one of the month: 2 the second, -1 the last,
      -- 0 every one.
      byDay : List ( Int, Int )
    , byMonthDay : List Int
    , byMonth : List Int
    , bySetPosition : List Int
    , weekStart : Int
    }


{-| One event on one day.
-}
type alias Occurrence =
    { summary : String
    , allDay : Bool
    , -- Minutes after midnight, here; 0 on the later days of an event that lasts past midnight.
      startMinutes : Int
    , continued : Bool
    }



-- WHICH DAYS


{-| What is on each day from `first` to `last` (Date.toRataDie), as seen in `localZone`: all-day
events before the others, then by start.
-}
occurrences : Calendar.Zone.Zone -> { first : Int, last : Int } -> List Event -> Dict Int (List Occurrence)
occurrences localZone range events =
    List.foldl (addEvent localZone range) Dict.empty events
        |> Dict.map
            (\_ list ->
                List.sortBy
                    (\occurrence ->
                        ( if occurrence.allDay then
                            0

                          else
                            1
                        , occurrence.startMinutes
                        , occurrence.summary
                        )
                    )
                    list
            )


addEvent :
    Calendar.Zone.Zone
    -> { first : Int, last : Int }
    -> Event
    -> Dict Int (List Occurrence)
    -> Dict Int (List Occurrence)
addEvent localZone range event days =
    case event.repeat of
        Nothing ->
            addStart localZone range event event.start days

        Just repeat ->
            let
                firstDay : Int
                firstDay =
                    dayOf event.start

                timeOfDay : Int
                timeOfDay =
                    event.start - firstDay * Calendar.Zone.minutesOfDay

                -- Another zone's days are at most 2 off ours, and an event that started
                -- before the range can reach into it.
                from : Int
                from =
                    max firstDay (range.first - 2 - event.duration // Calendar.Zone.minutesOfDay)

                to : Int
                to =
                    range.last + 2

                loop : Int -> Dict Int (List Occurrence) -> Dict Int (List Occurrence)
                loop day soFar =
                    if day > to then
                        soFar

                    else
                        let
                            start : Int
                            start =
                                day * Calendar.Zone.minutesOfDay + timeOfDay
                        in
                        if
                            (day == firstDay || repeatsOn repeat firstDay day)
                                && notAfter repeat.until start
                                && not (List.member start event.excluded)
                        then
                            loop (day + 1) (addStart localZone range event start soFar)

                        else
                            loop (day + 1) soFar
            in
            loop from days


notAfter : Maybe Int -> Int -> Bool
notAfter until start =
    case until of
        Just last ->
            start <= last

        Nothing ->
            True


addStart :
    Calendar.Zone.Zone
    -> { first : Int, last : Int }
    -> Event
    -> Int
    -> Dict Int (List Occurrence)
    -> Dict Int (List Occurrence)
addStart localZone range event start days =
    let
        localStart : Int
        localStart =
            case ( event.allDay, event.zone ) of
                ( False, Just zone ) ->
                    let
                        utc : Int
                        utc =
                            start - Calendar.Zone.offsetAtLocal zone start
                    in
                    utc + Calendar.Zone.offsetAtUtc localZone utc

                _ ->
                    start

        firstDay : Int
        firstDay =
            dayOf localStart

        lastDay : Int
        lastDay =
            dayOf (localStart + max 0 (event.duration - 1))

        loop : Int -> Dict Int (List Occurrence) -> Dict Int (List Occurrence)
        loop day soFar =
            if day > min lastDay range.last then
                soFar

            else
                let
                    occurrence : Occurrence
                    occurrence =
                        { summary = event.summary
                        , allDay = event.allDay
                        , startMinutes =
                            if day == firstDay then
                                localStart - firstDay * Calendar.Zone.minutesOfDay

                            else
                                0
                        , continued = day /= firstDay
                        }
                in
                loop (day + 1)
                    (Dict.update day (\list -> Just (occurrence :: Maybe.withDefault [] list)) soFar)
    in
    loop (max firstDay range.first) days


dayOf : Int -> Int
dayOf time =
    time // Calendar.Zone.minutesOfDay



-- REPEATS


repeatsOn : Repeat -> Int -> Int -> Bool
repeatsOn repeat firstDay day =
    inPeriod repeat firstDay day
        && matches repeat firstDay day
        && (List.isEmpty repeat.bySetPosition
                || atSetPosition repeat firstDay day
           )


{-| Whether `day` is in a week, month... that the interval doesn't skip.
-}
inPeriod : Repeat -> Int -> Int -> Bool
inPeriod repeat firstDay day =
    let
        first : Date
        first =
            Date.fromRataDie firstDay

        date : Date
        date =
            Date.fromRataDie day

        passed : Int
        passed =
            case repeat.frequency of
                Daily ->
                    day - firstDay

                Weekly ->
                    (weekOf repeat.weekStart day - weekOf repeat.weekStart firstDay) // 7

                Monthly ->
                    12 * (Date.year date - Date.year first) + Date.monthNumber date - Date.monthNumber first

                Yearly ->
                    Date.year date - Date.year first
    in
    day >= firstDay && modBy (max 1 repeat.interval) passed == 0


{-| The day the week of `day` starts on. Day 1 (1 January of year 1) is a Monday.
-}
weekOf : Int -> Int -> Int
weekOf weekStart day =
    day - modBy 7 (day - weekStart)


{-| The BY... rules, and what a rule without them takes from the first start.
-}
matches : Repeat -> Int -> Int -> Bool
matches repeat firstDay day =
    let
        first : Date
        first =
            Date.fromRataDie firstDay

        date : Date
        date =
            Date.fromRataDie day

        monthOk : Bool
        monthOk =
            if List.isEmpty repeat.byMonth then
                case repeat.frequency of
                    Yearly ->
                        -- "The third Thursday" alone counts through the year, not a month.
                        not (List.isEmpty repeat.byDay) || Date.monthNumber date == Date.monthNumber first

                    _ ->
                        True

            else
                List.member (Date.monthNumber date) repeat.byMonth

        monthDayOk : Bool
        monthDayOk =
            List.isEmpty repeat.byMonthDay
                || List.member (Date.day date) repeat.byMonthDay
                || List.member (Date.day date - daysInMonth date - 1) repeat.byMonthDay

        weekdayOk : Bool
        weekdayOk =
            List.isEmpty repeat.byDay
                || List.any
                    (\( which, weekday ) ->
                        (Date.weekdayNumber date == weekday)
                            && (if which == 0 then
                                    True

                                else if repeat.frequency == Yearly && List.isEmpty repeat.byMonth then
                                    nthOk which (Date.ordinalDay date) (daysInYear date)

                                else
                                    nthOk which (Date.day date) (daysInMonth date)
                               )
                    )
                    repeat.byDay

        sameAsFirst : Bool
        sameAsFirst =
            if List.isEmpty repeat.byDay && List.isEmpty repeat.byMonthDay then
                case repeat.frequency of
                    Daily ->
                        True

                    Weekly ->
                        Date.weekdayNumber date == Date.weekdayNumber first

                    Monthly ->
                        Date.day date == Date.day first

                    Yearly ->
                        Date.day date == Date.day first

            else
                True
    in
    monthOk && monthDayOk && weekdayOk && sameAsFirst


{-| Whether the `position`th day of `length` is the `which`th of its weekday (-1: the last).
-}
nthOk : Int -> Int -> Int -> Bool
nthOk which position length =
    if which > 0 then
        (position - 1) // 7 + 1 == which

    else
        (length - position) // 7 + 1 == negate which


daysInMonth : Date -> Int
daysInMonth date =
    let
        first : Date
        first =
            Date.fromCalendarDate (Date.year date) (Date.month date) 1
    in
    Date.toRataDie (Date.add Date.Months 1 first) - Date.toRataDie first


daysInYear : Date -> Int
daysInYear date =
    Date.ordinalDay (Date.fromCalendarDate (Date.year date) (Date.numberToMonth 12) 31)


{-| BYSETPOS: whether `day` is, say, the last of the days the other rules give in its week,
month or year.
-}
atSetPosition : Repeat -> Int -> Int -> Bool
atSetPosition repeat firstDay day =
    let
        date : Date
        date =
            Date.fromRataDie day

        ( start, length ) =
            case repeat.frequency of
                Daily ->
                    ( day, 1 )

                Weekly ->
                    ( weekOf repeat.weekStart day, 7 )

                Monthly ->
                    ( day - Date.day date + 1, daysInMonth date )

                Yearly ->
                    ( day - Date.ordinalDay date + 1, daysInYear date )

        inSet : List Int
        inSet =
            List.filter (matches repeat firstDay) (List.range start (start + length - 1))

        before : Int
        before =
            List.length (List.filter (\other -> other < day) inSet)
    in
    List.any
        (\position -> position == before + 1 || position == before - List.length inSet)
        repeat.bySetPosition



-- PARSING


type alias Property =
    { name : String
    , parameters : List ( String, String )
    , value : String
    }


{-| A part of the file, from a BEGIN to its END.
-}
type Component
    = Component
        { kind : String
        , properties : List Property
        , children : List Component
        }


kindOf : Component -> String
kindOf (Component component) =
    component.kind


propertiesOf : Component -> List Property
propertiesOf (Component component) =
    component.properties


childrenOf : Component -> List Component
childrenOf (Component component) =
    component.children


{-| A time as the file has it, with the zone it names.
-}
type alias DateTime =
    { time : Int, allDay : Bool, zone : Maybe Calendar.Zone.Zone }


parse : String -> Result String Calendar
parse text =
    let
        components : List Component
        components =
            parseComponents (List.filterMap parseProperty (unfold text))
    in
    case List.filter (\component -> kindOf component == "VCALENDAR") components of
        [] ->
            Err "That link doesn't give a calendar (iCal) file."

        calendars ->
            let
                inside : List Component
                inside =
                    List.concatMap childrenOf calendars

                zones : Dict String Calendar.Zone.Zone
                zones =
                    inside
                        |> List.filter (\component -> kindOf component == "VTIMEZONE")
                        |> List.filterMap parseTimeZone
                        |> Dict.fromList

                events : List Component
                events =
                    List.filter (\component -> kindOf component == "VEVENT") inside

                -- The starts that an event of their own takes the place of, by UID.
                replaced : Set ( String, Int )
                replaced =
                    events
                        |> List.filterMap
                            (\component ->
                                Maybe.map2
                                    (\uid original -> ( uid, inZoneOf component zones original ))
                                    (value "UID" component)
                                    (dateTime zones "RECURRENCE-ID" component)
                            )
                        |> Set.fromList

                replacedBy : Dict String (List Int)
                replacedBy =
                    Set.foldl
                        (\( uid, time ) soFar ->
                            Dict.update uid (\list -> Just (time :: Maybe.withDefault [] list)) soFar
                        )
                        Dict.empty
                        replaced
            in
            Ok
                { name =
                    calendars
                        |> List.filterMap (value "X-WR-CALNAME")
                        |> List.head
                        |> Maybe.map unescape
                , events = List.concatMap (parseEvent zones replacedBy) events
                }


{-| A RECURRENCE-ID's time on the clocks of the series it is of, which is what its starts are
compared with. The changed event's own start is taken to be in the series' zone when the id is
in another, which holds for calendars that write the id in UTC.
-}
inZoneOf : Component -> Dict String Calendar.Zone.Zone -> DateTime -> Int
inZoneOf component zones original =
    case ( original.zone, dateTime zones "DTSTART" component ) of
        ( Just from, Just start ) ->
            case start.zone of
                Just to ->
                    let
                        utc : Int
                        utc =
                            original.time - Calendar.Zone.offsetAtLocal from original.time
                    in
                    utc + Calendar.Zone.offsetAtUtc to utc

                Nothing ->
                    original.time

        _ ->
            original.time


parseEvent : Dict String Calendar.Zone.Zone -> Dict String (List Int) -> Component -> List Event
parseEvent zones replacedBy component =
    case dateTime zones "DTSTART" component of
        Just start ->
            if value "STATUS" component == Just "CANCELLED" then
                []

            else
                let
                    duration : Int
                    duration =
                        case dateTime zones "DTEND" component of
                            Just end ->
                                max 0 (onClocksOf start end - start.time)

                            Nothing ->
                                case Maybe.andThen parseDuration (value "DURATION" component) of
                                    Just minutes ->
                                        minutes

                                    Nothing ->
                                        if start.allDay then
                                            Calendar.Zone.minutesOfDay

                                        else
                                            0

                    repeat : Maybe Repeat
                    repeat =
                        case ( value "RECURRENCE-ID" component, value "RRULE" component ) of
                            ( Nothing, Just rule ) ->
                                parseRepeat start rule

                            _ ->
                                Nothing

                    event : Event
                    event =
                        { summary = unescape (Maybe.withDefault "(no title)" (value "SUMMARY" component))
                        , start = start.time
                        , duration = duration
                        , allDay = start.allDay
                        , zone = start.zone
                        , repeat = repeat
                        , excluded =
                            times "EXDATE" zones start component
                                ++ (case ( value "RECURRENCE-ID" component, value "UID" component ) of
                                        ( Nothing, Just uid ) ->
                                            Maybe.withDefault [] (Dict.get uid replacedBy)

                                        _ ->
                                            []
                                   )
                        }
                in
                -- RDATE: extra starts, each an event of its own.
                event
                    :: List.map
                        (\time -> { event | start = time, repeat = Nothing, excluded = [] })
                        (times "RDATE" zones start component)

        Nothing ->
            []


{-| `end`'s time on the clocks `start` is on.
-}
onClocksOf : DateTime -> DateTime -> Int
onClocksOf start end =
    case ( start.zone, end.zone ) of
        ( Just startZone, Just endZone ) ->
            let
                utc : Int
                utc =
                    end.time - Calendar.Zone.offsetAtLocal endZone end.time
            in
            utc + Calendar.Zone.offsetAtUtc startZone utc

        _ ->
            end.time


{-| The times of every property called `name` (EXDATE can be given many times, and each can
list several), on the clocks `start` is on.
-}
times : String -> Dict String Calendar.Zone.Zone -> DateTime -> Component -> List Int
times name zones start component =
    propertiesOf component
        |> List.filter (\property -> property.name == name)
        |> List.concatMap
            (\property ->
                String.split "," property.value
                    |> List.filterMap (\one -> parseDateTime zones { property | value = one })
                    |> List.map (onClocksOf start)
            )


value : String -> Component -> Maybe String
value name component =
    propertiesOf component
        |> List.filter (\property -> property.name == name)
        |> List.head
        |> Maybe.map .value


dateTime : Dict String Calendar.Zone.Zone -> String -> Component -> Maybe DateTime
dateTime zones name component =
    propertiesOf component
        |> List.filter (\property -> property.name == name)
        |> List.head
        |> Maybe.andThen (parseDateTime zones)


{-| "20261224", "20261224T180000" or "20261224T170000Z", with a TZID parameter perhaps. A zone
is looked up by name first, then in the file's own VTIMEZONEs (Outlook's names aren't the
database's).
-}
parseDateTime : Dict String Calendar.Zone.Zone -> Property -> Maybe DateTime
parseDateTime zones property =
    let
        text : String
        text =
            property.value

        number : Int -> Int -> Maybe Int
        number from to =
            String.toInt (String.slice from to text)
    in
    Maybe.map3
        (\year month day ->
            let
                date : Int
                date =
                    Date.toRataDie (Date.fromCalendarDate year (Date.numberToMonth month) day)
                        * Calendar.Zone.minutesOfDay
            in
            case Maybe.map2 (\hour minute -> hour * 60 + minute) (number 9 11) (number 11 13) of
                Just minutes ->
                    { time = date + minutes
                    , allDay = False
                    , zone =
                        if String.endsWith "Z" text then
                            Just (Calendar.Zone.Fixed 0)

                        else
                            case Dict.get "TZID" (Dict.fromList property.parameters) of
                                Just name ->
                                    case Calendar.Zone.fromName name of
                                        Just zone ->
                                            Just zone

                                        Nothing ->
                                            Dict.get name zones

                                Nothing ->
                                    Nothing
                    }

                Nothing ->
                    { time = date, allDay = True, zone = Nothing }
        )
        (number 0 4)
        (number 4 6)
        (number 6 8)


{-| A VTIMEZONE's name and rules: its latest STANDARD and DAYLIGHT parts.
-}
parseTimeZone : Component -> Maybe ( String, Calendar.Zone.Zone )
parseTimeZone component =
    let
        latest : String -> Maybe Component
        latest kind =
            childrenOf component
                |> List.filter (\child -> kindOf child == kind)
                |> List.sortBy (\child -> Maybe.withDefault "" (value "DTSTART" child))
                |> List.reverse
                |> List.head

        offset : String -> Component -> Maybe Int
        offset name child =
            Maybe.andThen parseOffset (value name child)

        change : Component -> Maybe Calendar.Zone.Change
        change child =
            case ( value "RRULE" child, value "DTSTART" child ) of
                ( Just rule, Just start ) ->
                    let
                        parts : Dict String String
                        parts =
                            ruleParts rule
                    in
                    case
                        ( Maybe.andThen String.toInt (Dict.get "BYMONTH" parts)
                        , Maybe.andThen parseWeekday (Dict.get "BYDAY" parts)
                        , Maybe.map2 (\hour minute -> hour * 60 + minute)
                            (String.toInt (String.slice 9 11 start))
                            (String.toInt (String.slice 11 13 start))
                        )
                    of
                        ( Just month, Just ( which, weekday ), Just minutes ) ->
                            Just
                                { month = month
                                , week =
                                    if which < 0 then
                                        5

                                    else
                                        which
                                , weekday = modBy 7 weekday
                                , minutes = minutes
                                }

                        _ ->
                            Nothing

                _ ->
                    Nothing

        zone : Maybe Calendar.Zone.Zone
        zone =
            case ( latest "STANDARD", latest "DAYLIGHT" ) of
                ( Just standard, Just daylight ) ->
                    case
                        ( ( offset "TZOFFSETTO" standard, offset "TZOFFSETTO" daylight )
                        , ( change daylight, change standard )
                        )
                    of
                        ( ( Just standardOffset, Just daylightOffset ), ( Just start, Just end ) ) ->
                            Just
                                (Calendar.Zone.Daylight
                                    { standard = standardOffset, daylight = daylightOffset, start = start, end = end }
                                )

                        ( ( Just standardOffset, _ ), _ ) ->
                            Just (Calendar.Zone.Fixed standardOffset)

                        _ ->
                            Nothing

                ( Just standard, Nothing ) ->
                    Maybe.map Calendar.Zone.Fixed (offset "TZOFFSETTO" standard)

                ( Nothing, Just daylight ) ->
                    Maybe.map Calendar.Zone.Fixed (offset "TZOFFSETTO" daylight)

                ( Nothing, Nothing ) ->
                    Nothing
    in
    Maybe.map2 Tuple.pair (value "TZID" component) zone


{-| "+0100" or "-0430" in minutes.
-}
parseOffset : String -> Maybe Int
parseOffset text =
    Maybe.map2
        (\hours minutes ->
            (if String.startsWith "-" text then
                -1

             else
                1
            )
                * (hours * 60 + minutes)
        )
        (String.toInt (String.slice 1 3 text))
        (String.toInt (String.slice 3 5 text))


{-| "PT1H30M", "P2D" or "P1W" in minutes.
-}
parseDuration : String -> Maybe Int
parseDuration text =
    let
        step : Char -> ( Int, Int ) -> ( Int, Int )
        step char ( number, total ) =
            if Char.isDigit char then
                ( number * 10 + Char.toCode char - Char.toCode '0', total )

            else
                ( 0
                , total
                    + number
                    * (case char of
                        'W' ->
                            7 * Calendar.Zone.minutesOfDay

                        'D' ->
                            Calendar.Zone.minutesOfDay

                        'H' ->
                            60

                        'M' ->
                            1

                        _ ->
                            0
                      )
                )
    in
    if String.startsWith "P" text then
        Just (Tuple.second (String.foldl step ( 0, 0 ) text))

    else
        Nothing


ruleParts : String -> Dict String String
ruleParts rule =
    String.split ";" rule
        |> List.filterMap
            (\part ->
                case String.split "=" part of
                    [ key, partValue ] ->
                        Just ( String.toUpper key, String.toUpper partValue )

                    _ ->
                        Nothing
            )
        |> Dict.fromList


{-| "MO" is (0, 1), "2TU" is (2, 2), "-1SU" is (-1, 7).
-}
parseWeekday : String -> Maybe ( Int, Int )
parseWeekday text =
    let
        number : String
        number =
            String.dropRight 2 text

        weekday : Maybe Int
        weekday =
            case String.right 2 text of
                "MO" ->
                    Just 1

                "TU" ->
                    Just 2

                "WE" ->
                    Just 3

                "TH" ->
                    Just 4

                "FR" ->
                    Just 5

                "SA" ->
                    Just 6

                "SU" ->
                    Just 7

                _ ->
                    Nothing
    in
    Maybe.map
        (Tuple.pair
            (if number == "" then
                0

             else
                -- String.toInt takes a "+" too.
                Maybe.withDefault 0 (String.toInt number)
            )
        )
        weekday


parseRepeat : DateTime -> String -> Maybe Repeat
parseRepeat start rule =
    let
        parts : Dict String String
        parts =
            ruleParts rule

        list : String -> (String -> Maybe a) -> List a
        list key read =
            case Dict.get key parts of
                Just text ->
                    List.filterMap read (String.split "," text)

                Nothing ->
                    []

        frequency : Maybe Frequency
        frequency =
            case Dict.get "FREQ" parts of
                Just "DAILY" ->
                    Just Daily

                Just "WEEKLY" ->
                    Just Weekly

                Just "MONTHLY" ->
                    Just Monthly

                Just "YEARLY" ->
                    Just Yearly

                _ ->
                    Nothing
    in
    case frequency of
        Just frequency2 ->
            let
                repeat : Repeat
                repeat =
                    { frequency = frequency2
                    , interval = Maybe.withDefault 1 (Maybe.andThen String.toInt (Dict.get "INTERVAL" parts))
                    , until =
                        case Dict.get "UNTIL" parts of
                            Just text ->
                                parseDateTime Dict.empty { name = "UNTIL", parameters = [], value = text }
                                    |> Maybe.map
                                        (\until ->
                                            if until.allDay then
                                                until.time + Calendar.Zone.minutesOfDay - 1

                                            else
                                                onClocksOf start until
                                        )

                            Nothing ->
                                Nothing
                    , byDay = list "BYDAY" parseWeekday
                    , byMonthDay = list "BYMONTHDAY" String.toInt
                    , byMonth = list "BYMONTH" String.toInt
                    , bySetPosition = list "BYSETPOS" String.toInt
                    , weekStart =
                        case Maybe.andThen parseWeekday (Dict.get "WKST" parts) of
                            Just ( _, weekday ) ->
                                weekday

                            Nothing ->
                                1
                    }
            in
            case Maybe.andThen String.toInt (Dict.get "COUNT" parts) of
                Just count ->
                    let
                        firstDay : Int
                        firstDay =
                            dayOf start.time
                    in
                    Just
                        { repeat
                            | until =
                                Just
                                    (nthStartDay repeat firstDay (count - 1) firstDay
                                        * Calendar.Zone.minutesOfDay
                                        + Calendar.Zone.minutesOfDay
                                        - 1
                                    )
                        }

                Nothing ->
                    Just repeat

        Nothing ->
            Nothing


{-| The day of the start `left` starts after `day`, which is one. Gives up after 100 years,
for a rule that never matches.
-}
nthStartDay : Repeat -> Int -> Int -> Int -> Int
nthStartDay repeat firstDay left day =
    if left <= 0 then
        day

    else
        let
            next : Int -> Int
            next other =
                if other > day + 36600 then
                    day

                else if repeatsOn repeat firstDay other then
                    other

                else
                    next (other + 1)

            found : Int
            found =
                next (day + 1)
        in
        if found == day then
            day

        else
            nthStartDay repeat firstDay (left - 1) found


{-| The file's lines, with those folded onto several (each next one starting with a space or
a tab) put back together.
-}
unfold : String -> List String
unfold text =
    let
        add : String -> List (List String) -> List (List String)
        add line soFar =
            if String.startsWith " " line || String.startsWith "\t" line then
                case soFar of
                    parts :: rest ->
                        (String.dropLeft 1 line :: parts) :: rest

                    [] ->
                        soFar

            else
                [ line ] :: soFar
    in
    String.lines text
        |> List.foldl add []
        |> List.foldl (\parts lines -> String.concat (List.reverse parts) :: lines) []


{-| "NAME;PARAM=x;OTHER="a:b":value". A colon or semicolon in quotes is part of the value.
-}
parseProperty : String -> Maybe Property
parseProperty line =
    case String.indexes ":" line of
        [] ->
            Nothing

        colons ->
            case List.filter (\index -> evenQuotes (String.left index line)) colons of
                colon :: _ ->
                    case String.split ";" (String.left colon line) of
                        name :: parameters ->
                            Just
                                { name = String.toUpper name
                                , parameters =
                                    List.filterMap
                                        (\parameter ->
                                            case String.split "=" parameter of
                                                [ key, parameterValue ] ->
                                                    Just ( String.toUpper key, String.replace "\"" "" parameterValue )

                                                _ ->
                                                    Nothing
                                        )
                                        parameters
                                , value = String.dropLeft (colon + 1) line
                                }

                        [] ->
                            Nothing

                [] ->
                    Nothing


evenQuotes : String -> Bool
evenQuotes text =
    modBy 2 (List.length (String.indexes "\"" text)) == 0


{-| Text values escape commas, semicolons, backslashes and newlines.
-}
unescape : String -> String
unescape text =
    String.split "\\\\" text
        |> List.map
            (\part ->
                part
                    |> String.replace "\\n" " "
                    |> String.replace "\\N" " "
                    |> String.replace "\\," ","
                    |> String.replace "\\;" ";"
            )
        |> String.join "\\"


{-| The components in the lines: each from a BEGIN to its END.
-}
parseComponents : List Property -> List Component
parseComponents properties =
    let
        step : Property -> ( List Component, List Component ) -> ( List Component, List Component )
        step property ( open, done ) =
            if property.name == "BEGIN" then
                ( Component { kind = String.toUpper property.value, properties = [], children = [] } :: open, done )

            else if property.name == "END" then
                case open of
                    component :: (Component parent) :: rest ->
                        ( Component { parent | children = finish component :: parent.children } :: rest, done )

                    [ component ] ->
                        ( [], finish component :: done )

                    [] ->
                        ( open, done )

            else
                case open of
                    (Component component) :: rest ->
                        ( Component { component | properties = property :: component.properties } :: rest, done )

                    [] ->
                        ( open, done )

        finish : Component -> Component
        finish (Component component) =
            Component
                { component
                    | properties = List.reverse component.properties
                    , children = List.reverse component.children
                }
    in
    List.foldl step ( [], [] ) properties
        |> Tuple.second
        |> List.reverse
