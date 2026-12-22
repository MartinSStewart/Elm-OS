module Evergreen.V56.Weather exposing (..)

{-| The weather where this computer is: its rough location from its public IP address
(geojs.io), then the forecast for there (open-meteo.com). Neither needs an API key.
Both go over HTTPS: Main asks the host for them with Effect.get, and the host fetches
them with rustls (host/init/src/http.rs).
-}

import Evergreen.V29.Color
import Evergreen.V29.Coord exposing (Coord)
import Evergreen.V51.Weather.Types
import Evergreen.V54.Units
import Evergreen.V56.Color
import Evergreen.V56.Coord
import Evergreen.V56.Effect
import Evergreen.V56.Sprite
import Evergreen.V56.Ui
import Evergreen.V56.UiId exposing (UiId)
import Json.Decode
import Quantity
import Time


type WeatherState
    = NoWeather
    | FindingPlace
    | LoadingForecast Place
    | GotWeather Place Forecast
    | WeatherFailed Evergreen.V56.Effect.HttpError


defaultGeoUrl : String
defaultGeoUrl =
    "https://get.geojs.io/v1/ip/geo.json"


defaultWeatherUrl : String
defaultWeatherUrl =
    "https://api.open-meteo.com/v1/forecast"


type alias Place =
    { latitude : Float, longitude : Float, name : String }


type alias Forecast =
    { temperature : Float
    , humidity : Float
    , wind : Float
    , code : Int
    , time : String
    , days : List Day
    , -- The place's offset from UTC now, daylight saving included (timezone=auto).
      utcOffsetSeconds : Maybe Int
    }


type alias Day =
    { date : String, code : Int, high : Float, low : Float }
