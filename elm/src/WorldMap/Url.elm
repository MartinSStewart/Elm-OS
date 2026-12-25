module WorldMap.Url exposing (Url(..), toHttpUrl)

{-| Everything the World map app asks servers for (see HttpUrl). WorldMap.Api says which servers they are.
-}

import HttpUrl exposing (HttpUrl)


type Url
    = Tile { zoom : Int, x : Int, y : Int }
    | -- A search for places, the ones near `lat`, `lon` first.
      Search { lat : Float, lon : Float } String


toHttpUrl : Url -> HttpUrl
toHttpUrl url =
    HttpUrl.on
        [ "tile.openstreetmap.org", "photon.komoot.io" ]
        (case url of
            Tile { zoom, x, y } ->
                "https://tile.openstreetmap.org/" ++ String.fromInt zoom ++ "/" ++ String.fromInt x ++ "/" ++ String.fromInt y ++ ".png"

            Search { lat, lon } query ->
                "https://photon.komoot.io/api/?limit=8&q="
                    ++ HttpUrl.encode query
                    ++ "&lat="
                    ++ String.fromFloat lat
                    ++ "&lon="
                    ++ String.fromFloat lon
        )
