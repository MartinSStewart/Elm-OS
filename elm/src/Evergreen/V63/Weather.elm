module Evergreen.V63.Weather exposing (..)

{-| The weather where this computer is: its rough location from its public IP address
(geojs.io), then the forecast for there (open-meteo.com). Neither needs an API key.
Both go over HTTPS: Main asks the host for them with Effect.get, and the host fetches
them with rustls (host/init/src/http.rs).
-}

import Evergreen.V51.Weather.Types
import Evergreen.V54.Units
import Evergreen.V57.Color
import Evergreen.V57.Layout
import Evergreen.V59.Coord exposing (Coord)
import Evergreen.V59.Nonempty exposing (Nonempty(..))
import Evergreen.V63.Coord
import Evergreen.V63.Effect
import Evergreen.V63.Sprite
import Evergreen.V63.Ui
import Evergreen.V63.UiId exposing (UiId)
import Json.Decode
import Quantity
import Time


type WeatherState
    = NoWeather
    | FindingPlace
    | LoadingForecast Place
    | GotWeather Place Forecast
    | WeatherFailed Evergreen.V63.Effect.HttpError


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
    , -- The place's time zone, such as "Europe/Stockholm".
      timeZone : Maybe String
    }


type alias Day =
    { date : String, code : Int, high : Float, low : Float }
