module Evergreen.V71.ActiveTime exposing (..)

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
