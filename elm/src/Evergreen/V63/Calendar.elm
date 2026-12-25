module Evergreen.V63.Calendar exposing (..)

{-| The Calendar app: the time and time zone, a month with the events added here, and events
from online calendars (their iCal links, read only). A reminder says so shortly before each
event that has a time of day.
-}

import Date exposing (Date)
import Dict exposing (Dict)
import Evergreen.V54.Units
import Evergreen.V57.Color
import Evergreen.V57.Layout
import Evergreen.V59.Coord exposing (Coord)
import Evergreen.V59.Nonempty exposing (Nonempty(..))
import Evergreen.V61.Calendar.ICal
import Evergreen.V61.Calendar.Zone
import Evergreen.V63.Calendar.LinkId
import Evergreen.V63.Calendar.Types
import Evergreen.V63.Coord
import Evergreen.V63.Effect
import Evergreen.V63.Sprite
import Evergreen.V63.TextInput
import Evergreen.V63.Ui
import Evergreen.V63.UiId exposing (UiId)
import Evergreen.V63.Weather
import Set exposing (Set)
import Time


{-| What the app remembers, also after a restart.
-}
type alias Model =
    { -- The day looked at (Date.toRataDie). Nothing: today, whichever that is.
      selected : Maybe Int
    , -- The events added here, by day. One with a time starts with it: "15:00 Dentist".
      events : Dict Int (List String)
    , typedEvent : String
    , links : List Link
    , nextLinkId : Int
    , typedLink : String
    , -- What is wrong with the link last typed.
      linkProblem : Maybe String
    , -- The reminders given, by start (UTC minutes) and title, so that each is given once,
      -- also after a restart or a new copy of an online calendar.
      reminded : Set ( Int, String )
    , -- The minute reminders were last looked for.
      remindersChecked : Int
    , -- When the online calendars were last asked for.
      fetched : Maybe Time.Posix
    }


{-| An online calendar.
-}
type alias Link =
    { id : Evergreen.V63.Calendar.LinkId.LinkId
    , url : String
    , -- The last copy that came, kept for when there is no network.
      calendar : Maybe Evergreen.V61.Calendar.ICal.Calendar
    , problem : Maybe String
    }


init : Model
init =
    { selected = Nothing
    , events = Dict.empty
    , typedEvent = ""
    , links = []
    , nextLinkId = 0
    , typedLink = ""
    , linkProblem = Nothing
    , reminded = Set.empty
    , remindersChecked = 0
    , fetched = Nothing
    }



-- EVENTS (see App.Handlers)
-- CHANGES
-- VIEW
