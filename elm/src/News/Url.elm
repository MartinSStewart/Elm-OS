module News.Url exposing (Url(..), monthName, toHttpUrl)

{-| Everything the News app asks servers for (see HttpUrl).
-}

import Date exposing (Date)
import HttpUrl exposing (HttpUrl)
import Time


type Url
    = -- Wikipedia's pages of what happened on these days.
      CurrentEvents (List Date)


toHttpUrl : Url -> HttpUrl
toHttpUrl (CurrentEvents days) =
    HttpUrl.on
        [ "en.wikipedia.org" ]
        ("https://en.wikipedia.org/w/api.php?action=query&format=json&formatversion=2&prop=revisions&rvprop=content&rvslots=main&titles="
            ++ (List.map pageTitle days |> String.join "%7C")
        )


{-| "Portal:Current\_events/2026\_November\_8", ready to go in a URL.
-}
pageTitle : Date -> String
pageTitle date =
    "Portal:Current_events/"
        ++ String.fromInt (Date.year date)
        ++ "_"
        ++ monthName (Date.month date)
        ++ "_"
        ++ String.fromInt (Date.day date)


monthName : Time.Month -> String
monthName month =
    case month of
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
