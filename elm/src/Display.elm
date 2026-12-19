module Display exposing (Display, at, builtIn, contains, decoder, local, uiScale, uiSize)

{-| A screen the host draws on (host/protocol's `Display`). Displays sit side by side in
one space the mouse moves through: `position` is where a display's top left corner is
in it, and `HostMessage.Mouse` is a point in it. Each display gets a frame of its own,
in its own pixels, at its own UI scale.
-}

import Bytes.Decode
import Coord
import Postcard
import Units


type alias Display =
    { -- The DRM connector's id: the same for the same socket from one boot to the next.
      id : Int

    -- Linux's name for the connector, such as "eDP-1" or "HDMI-A-1".
    , name : String
    , position : Coord.Coord Units.DevicePixels
    , size : Coord.Coord Units.DevicePixels

    -- Its physical width and height in millimetres, 0 if the screen didn't say.
    , sizeMm : ( Int, Int )
    }


{-| As protocol::Display: id, name, x, y, w, h, width\_mm, height\_mm.
-}
decoder : Bytes.Decode.Decoder Display
decoder =
    Bytes.Decode.map5
        (\id name ( x, y ) ( w, h ) sizeMm ->
            { id = id, name = name, position = Coord.xy x y, size = Coord.xy w h, sizeMm = sizeMm }
        )
        Postcard.decodeUnsigned
        Postcard.decodeString
        (Postcard.decodeTuple Postcard.decodeInt Postcard.decodeInt)
        (Postcard.decodeTuple Postcard.decodeUnsigned Postcard.decodeUnsigned)
        (Postcard.decodeTuple Postcard.decodeUnsigned Postcard.decodeUnsigned)


{-| Device pixels per UI pixel on this display: 2 on displays at least 2000 pixels
wide, otherwise 1.
-}
uiScale : Display -> Units.UiScale
uiScale display =
    Units.scaleFor (Coord.x display.size)


{-| The display's size in UI pixels.
-}
uiSize : Display -> Coord.Coord Units.UiPixels
uiSize display =
    Coord.toUi (uiScale display) display.size


{-| Whether it is a laptop's own screen (or a tablet's): connected inside, by eDP, LVDS
or DSI, rather than by a socket for a cable.
-}
builtIn : Display -> Bool
builtIn display =
    List.any (\kind -> String.startsWith kind display.name) [ "eDP", "LVDS", "DSI" ]


contains : Coord.Coord Units.DevicePixels -> Display -> Bool
contains point display =
    let
        ( x, y ) =
            Coord.toTuple (local display point)

        ( w, h ) =
            Coord.toTuple display.size
    in
    x >= 0 && y >= 0 && x < w && y < h


{-| The display a point is on.
-}
at : Coord.Coord Units.DevicePixels -> List Display -> Maybe Display
at point displays =
    List.filter (contains point) displays |> List.head


{-| A point in the space the displays share, in the display's own pixels.
-}
local : Display -> Coord.Coord Units.DevicePixels -> Coord.Coord Units.DevicePixels
local display point =
    Coord.minus display.position point
