module Evergreen.V71.Doom.Machine exposing (..)

{-| The game while it is played (ElmDoom.Engine), and its picture. The app keeps its sounds (Doom.Sounds), as they
have LargeData.

All of it is saved but for what is made from the WAD, which is most of it and never changes (tools/wire's
`unsavedInDoom`). `frame` makes that again when it is missing: after a restart, and after `leave`.

-}

import Array
import Bitwise
import Bytes exposing (Bytes)
import Dict exposing (Dict)
import Duration exposing (Duration)
import Evergreen.V64.Image exposing (Image)
import Evergreen.V70.Doom.Screen
import Evergreen.V70.Doom.Sounds
import Evergreen.V70.ElmDoom.Config
import Evergreen.V70.ElmDoom.Event
import Evergreen.V70.ElmDoom.Video
import Evergreen.V71.ElmDoom.Engine
import LargeData exposing (LargeData)
import Time


type Machine
    = Machine (Maybe Running)


type alias Running =
    { doom : Evergreen.V71.ElmDoom.Engine.Model
    , -- What `picture` was made of: the number of the frame, and its colours.
      shown : Int
    , colors : Evergreen.V70.Doom.Screen.Colors
    , picture : Image
    , -- How wide the screen it was made of is.
      columns : Int
    , -- The mouse is the game's, and which of its buttons are held (as ElmDoom.Event.Mouse has them).
      hasMouse : Bool
    , buttons : Int
    , -- It stands still, until the next frame.
      isWaiting : Bool
    , -- How many times the player had saved.
      saveCount : Int
    }


empty : Machine
empty =
    Machine Nothing
