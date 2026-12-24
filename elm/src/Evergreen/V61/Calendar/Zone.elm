module Evergreen.V61.Calendar.Zone exposing (..)

{-| Time zones, for calendar events at any time of year: Clock only knows the offset from
UTC right now (from the weather forecast), which is an hour out on the other side of a
daylight saving change.

A time here is a number of minutes: `Date.toRataDie day * minutesOfDay + minutes into the day`,
either in UTC or on a zone's own clocks ("local"). Offsets are minutes to add to UTC.

-}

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
