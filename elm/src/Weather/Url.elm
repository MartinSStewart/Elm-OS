module Weather.Url exposing (Url(..), defaultGeoUrl, defaultWeatherUrl, forecastQuery, toHttpUrl)

{-| Everything the Weather app asks servers for (see HttpUrl).
-}

import HttpUrl exposing (HttpUrl)
import Weather


type Url
    = -- Where this computer is, going by its public IP address.
      MyPlace
    | Forecast Weather.Place


toHttpUrl : Url -> HttpUrl
toHttpUrl url =
    HttpUrl.on
        [ "get.geojs.io", "api.open-meteo.com" ]
        (case url of
            MyPlace ->
                defaultGeoUrl

            Forecast place ->
                defaultWeatherUrl ++ forecastQuery place
        )


defaultGeoUrl : String
defaultGeoUrl =
    "https://get.geojs.io/v1/ip/geo.json"


defaultWeatherUrl : String
defaultWeatherUrl =
    "https://api.open-meteo.com/v1/forecast"


forecastQuery : Weather.Place -> String
forecastQuery place =
    "?latitude="
        ++ String.fromFloat place.latitude
        ++ "&longitude="
        ++ String.fromFloat place.longitude
        ++ "&current=temperature_2m,relative_humidity_2m,weather_code,wind_speed_10m"
        ++ "&daily=weather_code,temperature_2m_max,temperature_2m_min"
        ++ "&timezone=auto&forecast_days=7"
