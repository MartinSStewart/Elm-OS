module Evergreen.V74.Display exposing (..)

{-| A screen the host draws on (host/protocol's `Display`). Displays touch each other in
one space the mouse moves through: `position` is where a display's top left corner is
in it, and `HostMessage.Mouse` is a point in it. The mouse goes from one to another where
their edges touch. The host puts them side by side, and the user can arrange them otherwise
(the System info app), which Main tells the host (Effect.ArrangeDisplays). Each display gets
a frame of its own, in its own pixels, at its own UI scale.
-}

import Bytes.Decode
import Evergreen.V54.Units
import Evergreen.V64.Coord exposing (Coord)
import SeqDict exposing (SeqDict)


type alias Display =
    { -- The DRM connector's id: the same for the same socket from one boot to the next.
      id : Int

    -- Linux's name for the connector, such as "eDP-1" or "HDMI-A-1".
    , name : String
    , position : Coord Evergreen.V54.Units.DevicePixels
    , size : Coord Evergreen.V54.Units.DevicePixels

    -- Its physical width and height in millimetres, 0 if the screen didn't say.
    , sizeMm : ( Int, Int )

    -- How many pictures it shows a second.
    , refreshHz : Float

    -- The UI scale the user chose for it (`withScales`). Nothing: the one its size asks for.
    , chosenScale : Maybe Evergreen.V54.Units.UiScale
    }


{-| The socket a display is plugged into, by Linux's name for it (`Display.name`): what the
user chose for a display is kept under this.
-}
type Connector
    = Connector String


{-| What the user chose for displays, connected or not.
-}
type alias Settings =
    { -- Where they are, by `Display.position`. Only how they are to each other matters.
      positions : SeqDict Connector (Coord Evergreen.V54.Units.DevicePixels)
    , scales : SeqDict Connector Evergreen.V54.Units.UiScale
    }


noSettings : Settings
noSettings =
    { positions = SeqDict.empty, scales = SeqDict.empty }



-- ARRANGING
