module Evergreen.V54.Weather exposing (..)

{-| The weather where this computer is: its rough location from its public IP address
(geojs.io), then the forecast for there (open-meteo.com). Neither needs an API key.
Both go over HTTPS: Main asks the host for them with Effect.get, and the host fetches
them with rustls (host/init/src/http.rs).
-}

import Evergreen.V29.Color
import Evergreen.V29.Coord exposing (Coord)
import Evergreen.V29.Effect
import Evergreen.V45.Sprite
import Evergreen.V51.Weather.Types
import Evergreen.V53.UiId exposing (UiId)
import Evergreen.V54.Ui
import Evergreen.V54.Units
import Json.Decode
import Quantity


type WeatherState
    = NoWeather
    | FindingPlace
    | LoadingForecast Place
    | GotWeather Place Forecast
    | WeatherFailed Evergreen.V29.Effect.HttpError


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
