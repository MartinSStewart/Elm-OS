module Calendar.Types exposing (UiId(..))

{-| The ids of the Calendar app's elements: here rather than in Calendar.elm, as UiId.elm
imports them and can't import a module that imports it.
-}

import Calendar.LinkId


type UiId
    = AppFrame
    | PreviousMonthButton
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
    | RemoveLinkButton Calendar.LinkId.LinkId
    | LinksViewport
