module ActiveTime exposing
    ( ActiveTime
    , Day(..)
    , HourOfDay(..)
    , HourUse
    , Input(..)
    , dayAt
    , empty
    , firstDay
    , hoursOf
    , noteInput
    , pendingInput
    , sum
    , tick
    )

{-| How long the user has been active in each app, for the System info app.

An app is active while the user uses it (the last click, key, scroll or mouse move was there, less than `idleAfter`
ago), and while it plays a video or is in a call. Main counts this once a second, at the host's Tick. In a second that
two apps are active (typing in one beside a video in another), each of them gets it, and the total gets it once.

The apps are a type parameter so that SystemInfo.Types, which UiId imports, can import this.

-}

import Date
import Duration exposing (Duration)
import Quantity
import SeqDict exposing (SeqDict)
import Time


type ActiveTime app
    = ActiveTime
        { -- Only the days and hours that had any.
          days : SeqDict Day (SeqDict HourOfDay (HourUse app))
        , -- What the user did since the last tick.
          input : Maybe Input
        , -- Where the user last did something, and when. Nothing for the app: beside them all.
          used : Maybe { app : Maybe app, at : Time.Posix }
        , lastTick : Maybe Time.Posix
        }


{-| A day where the computer is, as Date.toRataDie counts them.
-}
type Day
    = Day Int


{-| From 0 to 23.
-}
type HourOfDay
    = HourOfDay Int


type alias HourUse app =
    { total : Duration, apps : SeqDict app Duration }


type Input
    = -- The mouse moved or scrolled: the app under it is used.
      PointedAt
    | -- A mouse button or a key: the app with the focus is used.
      TypedOrClicked
    | -- A key of a USB piano keyboard: the MIDI app is used.
      PlayedPiano


empty : ActiveTime app
empty =
    ActiveTime { days = SeqDict.empty, input = Nothing, used = Nothing, lastTick = Nothing }


{-| How long after the user last did something in an app it still counts, so that reading does.
-}
idleAfter : Duration
idleAfter =
    Duration.minutes 2


{-| Ticks further apart than this were not a second of use: the computer slept, or wasn't running.
-}
longestStep : Duration
longestStep =
    Duration.seconds 5


noteInput : Input -> ActiveTime app -> ActiveTime app
noteInput input (ActiveTime model) =
    ActiveTime { model | input = Just input }


pendingInput : ActiveTime app -> Maybe Input
pendingInput (ActiveTime model) =
    model.input


{-| A second or so has passed. `used` is where the input since the last tick was, if there was any
(`Just Nothing`: beside every app), and `playing` the apps that play a video or are in a call now.
-}
tick :
    { now : Time.Posix, utcOffsetMinutes : Maybe Int, used : Maybe (Maybe app), playing : List app }
    -> ActiveTime app
    -> ActiveTime app
tick given (ActiveTime model) =
    let
        passed : Duration
        passed =
            case model.lastTick of
                Just last ->
                    let
                        step : Duration
                        step =
                            Duration.from last given.now
                    in
                    if Quantity.greaterThan Quantity.zero step && Quantity.lessThanOrEqualTo longestStep step then
                        step

                    else
                        Quantity.zero

                Nothing ->
                    Quantity.zero

        used : Maybe { app : Maybe app, at : Time.Posix }
        used =
            case given.used of
                Just app ->
                    Just { app = app, at = given.now }

                Nothing ->
                    model.used

        active : List app
        active =
            case used of
                Just { app, at } ->
                    case app of
                        Just app2 ->
                            if Quantity.lessThanOrEqualTo idleAfter (Quantity.abs (Duration.from at given.now)) then
                                app2 :: List.filter (\playing -> playing /= app2) given.playing

                            else
                                given.playing

                        Nothing ->
                            given.playing

                Nothing ->
                    given.playing

        zone : Time.Zone
        zone =
            zoneAt given.utcOffsetMinutes
    in
    ActiveTime
        { model
            | days =
                if List.isEmpty active || passed == Quantity.zero then
                    model.days

                else
                    SeqDict.update
                        (dayAt given.utcOffsetMinutes given.now)
                        (\day ->
                            Maybe.withDefault SeqDict.empty day
                                |> SeqDict.update (HourOfDay (Time.toHour zone given.now)) (count passed active)
                                |> Just
                        )
                        model.days
            , input = Nothing
            , used = used
            , lastTick = Just given.now
        }


count : Duration -> List app -> Maybe (HourUse app) -> Maybe (HourUse app)
count passed active hour =
    let
        before : HourUse app
        before =
            Maybe.withDefault { total = Quantity.zero, apps = SeqDict.empty } hour
    in
    Just
        { total = Quantity.plus passed before.total
        , apps =
            List.foldl
                (\app apps ->
                    SeqDict.update
                        app
                        (\before2 -> Just (Quantity.plus passed (Maybe.withDefault Quantity.zero before2)))
                        apps
                )
                before.apps
                active
        }


zoneAt : Maybe Int -> Time.Zone
zoneAt utcOffsetMinutes =
    Time.customZone (Maybe.withDefault 0 utcOffsetMinutes) []


dayAt : Maybe Int -> Time.Posix -> Day
dayAt utcOffsetMinutes time =
    Day (Date.toRataDie (Date.fromPosix (zoneAt utcOffsetMinutes) time))


{-| The first day with anything counted.
-}
firstDay : ActiveTime app -> Maybe Day
firstDay (ActiveTime model) =
    SeqDict.keys model.days
        |> List.map (\(Day day) -> day)
        |> List.minimum
        |> Maybe.map Day


hoursOf : Day -> ActiveTime app -> List ( HourOfDay, HourUse app )
hoursOf day (ActiveTime model) =
    case SeqDict.get day model.days of
        Just hours ->
            SeqDict.toList hours

        Nothing ->
            []


{-| The hours put together.
-}
sum : List (HourUse app) -> HourUse app
sum hours =
    List.foldl
        (\hour together ->
            { total = Quantity.plus together.total hour.total
            , apps =
                SeqDict.foldl
                    (\app time apps ->
                        SeqDict.update
                            app
                            (\before -> Just (Quantity.plus time (Maybe.withDefault Quantity.zero before)))
                            apps
                    )
                    together.apps
                    hour.apps
            }
        )
        { total = Quantity.zero, apps = SeqDict.empty }
        hours
