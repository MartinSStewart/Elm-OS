module Evergreen.V61.Calendar.Types exposing (..)

{-| The ids of the Calendar app's elements: here rather than in Calendar.elm, as UiId.elm
imports them and can't import a module that imports it.
-}


type UiId
    = PreviousMonthButton
    | NextMonthButton
    | TodayButton
      -- A day of the month shown, by Date.toRataDie.
    | DayButton Int
    | EventInput
    | AddEventButton
      -- By its place in the selected day's events.
    | DeleteEventButton Int
    | EventsViewport
    | LinkInput
    | AddLinkButton
    | RemoveLinkButton Int
    | LinksViewport
