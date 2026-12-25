module Weather exposing
    ( Day
    , Forecast
    , OutMsg(..)
    , Place
    , WeatherState(..)
    , audio
    , decodeForecast
    , decodePlace
    , defaultGeoUrl
    , defaultWeatherUrl
    , fixed
    , forecastUrl
    , onAppClose
    , onAppOpen
    , onClick
    , onKey
    , onSlide
    , onTextInput
    , refreshDue
    , view
    , windowSizes
    )

{-| The weather where this computer is: its rough location from its public IP address
(geojs.io), then the forecast for there (open-meteo.com). Neither needs an API key.
Both go over HTTPS: Main asks the host for them with Effect.get, and the host fetches
them with rustls (host/init/src/http.rs).
-}

import App
import Color
import Coord exposing (Coord)
import Effect
import Json.Decode
import Layout
import Nonempty exposing (Nonempty(..))
import Quantity
import Sprite
import Time
import Ui
import UiId exposing (UiId)
import Units
import Weather.Types


type WeatherState
    = NoWeather
    | FindingPlace
    | LoadingForecast Place
    | GotWeather Place Forecast
    | WeatherFailed Effect.HttpError


windowSizes : Nonempty Layout.Size
windowSizes =
    Nonempty Layout.EighthScreen []


{-| The weather app's App. It offers to get the weather only when `online`.
-}
view : Bool -> WeatherState -> Coord Units.UiPixels -> Ui.Element UiId
view online weather size =
    App.smallWindow
        { id = UiId.Weather Weather.Types.AppFrame, title = "Weather", size = size }
        (rows online weather)


rows : Bool -> WeatherState -> Coord Units.UiPixels -> Ui.Element UiId
rows online model size =
    let
        font =
            Sprite.Sans Sprite.Regular

        width =
            Coord.x size

        small =
            Ui.padXY 6 3

        degrees value =
            String.fromInt (round value) ++ "°"
    in
    Ui.column
        4
        (case model of
            NoWeather ->
                if online then
                    [ Ui.button
                        { id = UiId.Weather Weather.Types.RefreshButton, pad = small }
                        (Ui.text "Get the weather")
                    ]

                else
                    [ Ui.colorText Color.dimTextColor "Waiting for a network connection" ]

            FindingPlace ->
                [ Ui.text "Finding where we are…" ]

            LoadingForecast place ->
                [ Ui.text (Sprite.ellipsis Sprite.Small font width ("Weather in " ++ place.name ++ "…")) ]

            WeatherFailed error ->
                [ Ui.colorText Color.errorColor (Sprite.wrap Sprite.Small font width (Effect.httpErrorToString error))
                , Ui.button { id = UiId.Weather Weather.Types.RefreshButton, pad = small } (Ui.text "Try again")
                ]

            GotWeather place forecast ->
                [ Ui.leftAndRight width
                    (Ui.text
                        (Sprite.ellipsis
                            Sprite.Small
                            font
                            (width |> Quantity.minus (App.em 6))
                            ("Weather in " ++ place.name)
                        )
                    )
                    (Ui.button { id = UiId.Weather Weather.Types.RefreshButton, pad = small } (Ui.text "Refresh"))
                , Ui.row
                    8
                    [ weatherIcon 3 forecast.code
                    , Ui.column
                        3
                        [ Ui.customText
                            Sprite.Big
                            [ { text = fixed 1 forecast.temperature ++ "°C"
                              , color = Color.textColor
                              , font = font
                              , decorations = []
                              , link = Nothing
                              }
                            ]
                        , Ui.text (describe forecast.code)
                        , Ui.text
                            ("Wind "
                                ++ String.fromInt (round forecast.wind)
                                ++ " km/h, humidity "
                                ++ String.fromInt (round forecast.humidity)
                                ++ "%"
                            )
                        ]
                    ]
                , Ui.column
                    3
                    (List.indexedMap
                        (\i day ->
                            Ui.row
                                6
                                [ weatherIcon 1 day.code
                                , Ui.left (App.em 6)
                                    (Ui.text
                                        (if i == 0 then
                                            "Today"

                                         else
                                            weekday day.date
                                        )
                                    )
                                , Ui.left (App.em 5) (Ui.text (degrees day.high ++ " / " ++ degrees day.low))
                                , Ui.text (describe day.code)
                                ]
                        )
                        forecast.days
                    )
                , Ui.colorText
                    Color.dimTextColor
                    ("Updated " ++ String.right 5 forecast.time ++ ", open-meteo.com")
                ]
        )


{-| A number with a fixed count of decimals.
-}
fixed : Int -> Float -> String
fixed decimals value =
    let
        factor =
            10 ^ decimals

        n =
            round (abs value * toFloat factor)

        sign =
            if value < 0 && n > 0 then
                "-"

            else
                ""

        whole =
            String.fromInt (n // factor)
    in
    if decimals <= 0 then
        sign ++ whole

    else
        sign ++ whole ++ "." ++ String.padLeft decimals '0' (String.fromInt (modBy factor n))


{-| A small picture of the weather, 18 by 18 squares `unit` UI pixels wide.
-}
weatherIcon : Int -> Int -> Ui.Element id
weatherIcon unit code =
    let
        s =
            toFloat unit

        side =
            18 * unit

        sun =
            Sprite.circle (Color.rgb255 250 190 40) s ( 9, 9 ) 6

        smallSun =
            Sprite.circle (Color.rgb255 250 190 40) s ( 6, 6 ) 4.5

        cloudColor =
            if code >= 61 || code == 3 then
                Color.rgb255 120 125 135

            else
                Color.rgb255 170 175 185

        cloud =
            Sprite.circle cloudColor s ( 6, 11 ) 4
                ++ Sprite.circle cloudColor s ( 11, 9 ) 5
                ++ Sprite.circle cloudColor s ( 14, 12 ) 3.5
                ++ [ Sprite.triangle cloudColor ( 6 * s, 15 * s ) ( 14 * s, 15 * s ) ( 6 * s, 11 * s ) ]

        drops color =
            List.map
                (\x -> Sprite.triangle color ( x * s, 15 * s ) ( (x + 1.2) * s, 15 * s ) ( (x - 1) * s, 18 * s ))
                [ 6, 10, 14 ]

        rain =
            drops (Color.rgb255 60 110 220)

        snow =
            List.concatMap (\x -> Sprite.circle Color.white s ( x, 16.5 ) 1.2) [ 6, 10, 14 ]

        bolt =
            [ Sprite.triangle (Color.rgb255 250 200 40) ( 10 * s, 13 * s ) ( 8 * s, 18 * s ) ( 12 * s, 15 * s ) ]

        triangles =
            if code <= 1 then
                sun

            else if code == 2 then
                smallSun ++ cloud

            else if code <= 48 then
                cloud

            else if code <= 67 || (code >= 80 && code <= 82) then
                cloud ++ rain

            else if code <= 86 then
                cloud ++ snow

            else
                cloud ++ bolt
    in
    Ui.triangles { size = Coord.xy side side, triangles = triangles }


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
    , -- The place's time zone, such as "Europe/Stockholm".
      timeZone : Maybe String
    }


type alias Day =
    { date : String, code : Int, high : Float, low : Float }


forecastUrl : String -> Place -> String
forecastUrl url place =
    url
        ++ "?latitude="
        ++ String.fromFloat place.latitude
        ++ "&longitude="
        ++ String.fromFloat place.longitude
        ++ "&current=temperature_2m,relative_humidity_2m,weather_code,wind_speed_10m"
        ++ "&daily=weather_code,temperature_2m_max,temperature_2m_min"
        ++ "&timezone=auto&forecast_days=7"


{-| Whether to fetch the forecast again, a second or so after `before`: on every hour and
half hour, or later if the computer slept then.
-}
refreshDue : Maybe Time.Posix -> Time.Posix -> Bool
refreshDue before now =
    let
        halfHour : Time.Posix -> Int
        halfHour time =
            Time.posixToMillis time // (30 * 60 * 1000)
    in
    case before of
        Just time ->
            halfHour time /= halfHour now

        Nothing ->
            False


{-| geojs gives the coordinates as strings.
-}
number : Json.Decode.Decoder Float
number =
    Json.Decode.oneOf
        [ Json.Decode.float
        , Json.Decode.string
            |> Json.Decode.andThen
                (\s ->
                    case String.toFloat s of
                        Just f ->
                            Json.Decode.succeed f

                        Nothing ->
                            Json.Decode.fail "not a number"
                )
        ]


decodePlace : Json.Decode.Decoder Place
decodePlace =
    Json.Decode.map3 Place
        (Json.Decode.field "latitude" number)
        (Json.Decode.field "longitude" number)
        (Json.Decode.map3
            (\city region country ->
                [ city, region, country ]
                    |> List.filterMap identity
                    |> List.filter (\s -> s /= "")
                    |> List.take 2
                    |> String.join ", "
            )
            (Json.Decode.maybe (Json.Decode.field "city" Json.Decode.string))
            (Json.Decode.maybe (Json.Decode.field "region" Json.Decode.string))
            (Json.Decode.maybe (Json.Decode.field "country" Json.Decode.string))
        )


decodeForecast : Json.Decode.Decoder Forecast
decodeForecast =
    Json.Decode.map4
        (\toForecast days offset timeZone -> toForecast days offset timeZone)
        (Json.Decode.field "current"
            (Json.Decode.map5 Forecast
                (Json.Decode.field "temperature_2m" Json.Decode.float)
                (Json.Decode.field "relative_humidity_2m" Json.Decode.float)
                (Json.Decode.field "wind_speed_10m" Json.Decode.float)
                (Json.Decode.field "weather_code" Json.Decode.int)
                (Json.Decode.field "time" Json.Decode.string)
            )
        )
        (Json.Decode.field "daily"
            (Json.Decode.map4 (List.map4 Day)
                (Json.Decode.field "time" (Json.Decode.list Json.Decode.string))
                (Json.Decode.field "weather_code" (Json.Decode.list Json.Decode.int))
                (Json.Decode.field "temperature_2m_max" (Json.Decode.list Json.Decode.float))
                (Json.Decode.field "temperature_2m_min" (Json.Decode.list Json.Decode.float))
            )
        )
        (Json.Decode.maybe (Json.Decode.field "utc_offset_seconds" Json.Decode.int))
        (Json.Decode.maybe (Json.Decode.field "timezone" Json.Decode.string))


{-| WMO weather interpretation codes, as open-meteo uses them.
-}
describe : Int -> String
describe code =
    case code of
        0 ->
            "Clear sky"

        1 ->
            "Mainly clear"

        2 ->
            "Partly cloudy"

        3 ->
            "Overcast"

        45 ->
            "Fog"

        48 ->
            "Freezing fog"

        51 ->
            "Light drizzle"

        53 ->
            "Drizzle"

        55 ->
            "Heavy drizzle"

        56 ->
            "Freezing drizzle"

        57 ->
            "Freezing drizzle"

        61 ->
            "Light rain"

        63 ->
            "Rain"

        65 ->
            "Heavy rain"

        66 ->
            "Freezing rain"

        67 ->
            "Freezing rain"

        71 ->
            "Light snow"

        73 ->
            "Snow"

        75 ->
            "Heavy snow"

        77 ->
            "Snow grains"

        80 ->
            "Light showers"

        81 ->
            "Showers"

        82 ->
            "Heavy showers"

        85 ->
            "Snow showers"

        86 ->
            "Heavy snow showers"

        95 ->
            "Thunderstorm"

        96 ->
            "Thunderstorm, hail"

        99 ->
            "Thunderstorm, hail"

        _ ->
            "Weather code " ++ String.fromInt code


{-| "2026-11-06" to "Fri", by Sakamoto's method.
-}
weekday : String -> String
weekday date =
    case String.split "-" date |> List.map String.toInt of
        [ Just y, Just m, Just d ] ->
            let
                offsets =
                    [ 0, 3, 2, 5, 0, 3, 5, 1, 4, 6, 2, 4 ]

                year =
                    if m < 3 then
                        y - 1

                    else
                        y

                offset =
                    offsets |> List.drop (m - 1) |> List.head |> Maybe.withDefault 0

                index =
                    modBy 7 (year + year // 4 - year // 100 + year // 400 + offset + d)
            in
            [ "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat" ]
                |> List.drop index
                |> List.head
                |> Maybe.withDefault date

        _ ->
            date


{-| What the weather app asks of the OS.
-}
type OutMsg
    = NoOutMsg
    | -- Find where this computer is and get the forecast for there again.
      Refresh


onAppOpen : App.Event Weather.Types.UiId -> WeatherState -> ( WeatherState, OutMsg )
onAppOpen _ model =
    ( model, NoOutMsg )


onAppClose : App.Event Weather.Types.UiId -> WeatherState -> ( WeatherState, OutMsg )
onAppClose _ model =
    ( model, NoOutMsg )


{-| It makes no sound.
-}
audio : App.AppAudio WeatherState
audio =
    App.NoAppAudio


onClick : App.Event Weather.Types.UiId -> Weather.Types.UiId -> WeatherState -> ( WeatherState, OutMsg )
onClick _ id model =
    case id of
        Weather.Types.RefreshButton ->
            ( model, Refresh )

        Weather.Types.AppFrame ->
            ( model, NoOutMsg )


onKey : App.Event Weather.Types.UiId -> App.KeyPress -> WeatherState -> ( WeatherState, OutMsg )
onKey _ _ model =
    ( model, NoOutMsg )


{-| There are no sliders to move.
-}
onSlide : App.Event Weather.Types.UiId -> Weather.Types.UiId -> Float -> WeatherState -> ( WeatherState, OutMsg )
onSlide _ _ _ model =
    ( model, NoOutMsg )


onTextInput : App.Event Weather.Types.UiId -> Weather.Types.UiId -> String -> WeatherState -> ( WeatherState, OutMsg )
onTextInput _ _ _ model =
    ( model, NoOutMsg )
