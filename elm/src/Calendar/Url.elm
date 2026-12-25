module Calendar.Url exposing (Url(..), toHttpUrl)

{-| Everything the Calendar app asks servers for (see HttpUrl). The addresses of online calendars are
secrets: whoever has one can read the calendar, so they only go to their own servers.
-}

import HttpUrl exposing (HttpUrl)


type Url
    = OnlineCalendar HttpUrl.Typed


toHttpUrl : Url -> HttpUrl
toHttpUrl (OnlineCalendar link) =
    HttpUrl.fromTyped link
