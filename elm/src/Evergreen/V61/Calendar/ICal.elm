module Evergreen.V61.Calendar.ICal exposing (..)

{-| Reads an iCalendar file (RFC 5545), which is what a calendar's "secret address" gives,
and says which events are on which days.

Times are Calendar.Zone's minutes, on the clocks of the event's own zone.

Not handled: repeats more often than daily (only the first one shows), and repeats by week
number or day of the year.

-}

import Date exposing (Date)
import Dict exposing (Dict)
import Evergreen.V61.Calendar.Zone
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
      zone : Maybe Evergreen.V61.Calendar.Zone.Zone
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



-- WHICH DAYS
-- REPEATS
-- PARSING
