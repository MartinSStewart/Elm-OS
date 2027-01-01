module Display exposing
    ( Connector(..)
    , Display
    , Settings
    , arrange
    , at
    , builtIn
    , connector
    , contains
    , crossings
    , decoder
    , landing
    , local
    , move
    , noSettings
    , uiScale
    , uiSize
    , withScales
    )

{-| A screen the host draws on (host/protocol's `Display`). Displays touch each other in
one space the mouse moves through: `position` is where a display's top left corner is
in it, and `HostMessage.Mouse` is a point in it. The mouse goes from one to another where
their edges touch. The host puts them side by side, and the user can arrange them otherwise
(the System info app), which Main tells the host (Effect.ArrangeDisplays). Each display gets
a frame of its own, in its own pixels, at its own UI scale.
-}

import Bytes.Decode
import Coord exposing (Coord)
import Postcard
import SeqDict exposing (SeqDict)
import Units


type alias Display =
    { -- The DRM connector's id: the same for the same socket from one boot to the next.
      id : Int

    -- Linux's name for the connector, such as "eDP-1" or "HDMI-A-1".
    , name : String
    , position : Coord Units.DevicePixels
    , size : Coord Units.DevicePixels

    -- Its physical width and height in millimetres, 0 if the screen didn't say.
    , sizeMm : ( Int, Int )

    -- How many pictures it shows a second.
    , refreshHz : Float

    -- The UI scale the user chose for it (`withScales`). Nothing: the one its size asks for.
    , chosenScale : Maybe Units.UiScale
    }


{-| The socket a display is plugged into, by Linux's name for it (`Display.name`): what the
user chose for a display is kept under this.
-}
type Connector
    = Connector String


connector : Display -> Connector
connector display =
    Connector display.name


{-| What the user chose for displays, connected or not.
-}
type alias Settings =
    { -- Where they are, by `Display.position`. Only how they are to each other matters.
      positions : SeqDict Connector (Coord Units.DevicePixels)
    , scales : SeqDict Connector Units.UiScale
    }


noSettings : Settings
noSettings =
    { positions = SeqDict.empty, scales = SeqDict.empty }


{-| As protocol::Display: id, name, x, y, w, h, width\_mm, height\_mm,
refresh\_hz.
-}
decoder : Bytes.Decode.Decoder Display
decoder =
    Bytes.Decode.map5
        (\( id, name ) ( x, y ) ( w, h ) sizeMm refreshHz ->
            { id = id
            , name = name
            , position = Coord.xy x y
            , size = Coord.xy w h
            , sizeMm = sizeMm
            , refreshHz = refreshHz
            , chosenScale = Nothing
            }
        )
        (Postcard.decodeTuple Postcard.decodeUnsigned Postcard.decodeString)
        (Postcard.decodeTuple Postcard.decodeInt Postcard.decodeInt)
        (Postcard.decodeTuple Postcard.decodeUnsigned Postcard.decodeUnsigned)
        (Postcard.decodeTuple Postcard.decodeUnsigned Postcard.decodeUnsigned)
        Postcard.decodeFloat32


{-| Device pixels per UI pixel on this display: what the user chose, or else 2 on displays at
least 2000 pixels wide and 1 on others.
-}
uiScale : Display -> Units.UiScale
uiScale display =
    case display.chosenScale of
        Just scale ->
            scale

        Nothing ->
            Units.scaleFor (Coord.x display.size)


{-| The displays at the UI scales the user chose.
-}
withScales : Settings -> List Display -> List Display
withScales settings displays =
    List.map (\display -> { display | chosenScale = SeqDict.get (connector display) settings.scales }) displays


{-| The display's size in UI pixels.
-}
uiSize : Display -> Coord Units.UiPixels
uiSize display =
    Coord.toUi (uiScale display) display.size


{-| Whether it is a laptop's own screen (or a tablet's): connected inside, by eDP, LVDS
or DSI, rather than by a socket for a cable.
-}
builtIn : Display -> Bool
builtIn display =
    List.any (\kind -> String.startsWith kind display.name) [ "eDP", "LVDS", "DSI" ]


contains : Coord Units.DevicePixels -> Display -> Bool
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
at : Coord Units.DevicePixels -> List Display -> Maybe Display
at point displays =
    List.filter (contains point) displays |> List.head


{-| A point in the space the displays share, in the display's own pixels.
-}
local : Display -> Coord Units.DevicePixels -> Coord Units.DevicePixels
local display point =
    Coord.minus display.position point



-- ARRANGING


{-| The displays where the user put them. Ones they didn't place go to the right of the others, so
without any settings they are side by side with their tops level, as the host has them at first. However
they were placed (others may have been connected then), they end up touching without overlapping,
with the leftmost at 0 across and the topmost at 0 down.
-}
arrange : Settings -> List Display -> List Display
arrange settings displays =
    let
        ( placed, others ) =
            List.partition (\display -> SeqDict.member (connector display) settings.positions) displays

        toTheRight : Display -> List Display -> List Display
        toTheRight display before =
            before
                ++ [ { display
                        | position =
                            case before of
                                first :: _ ->
                                    Coord.xy
                                        (List.foldl
                                            (\other right -> max right (rightEdge other))
                                            (rightEdge first)
                                            before
                                        )
                                        (Coord.yRaw first.position)

                                [] ->
                                    Coord.origin
                     }
                   ]
    in
    List.foldl toTheRight
        (List.map
            (\display ->
                { display
                    | position =
                        SeqDict.get (connector display) settings.positions |> Maybe.withDefault display.position
                }
            )
            placed
        )
        others
        |> settle
        |> fromOrigin
        |> inOrderOf displays


{-| The settings with the display moved to where it lands when it is let go of at this position.
-}
move : Connector -> Coord Units.DevicePixels -> List Display -> Settings -> Settings
move moved position displays settings =
    { settings
        | positions =
            landing moved position displays
                |> fromOrigin
                |> List.foldl
                    (\display positions -> SeqDict.insert (connector display) display.position positions)
                    settings.positions
    }


{-| Where the displays are when this one is let go of at this position: it goes to the nearest place
where it touches another one, and lines up with that if it nearly does.
-}
landing : Connector -> Coord Units.DevicePixels -> List Display -> List Display
landing moved position displays =
    let
        ( held, others ) =
            List.partition (\display -> connector display == moved) displays

        settled : List Display
        settled =
            settle others
    in
    List.map (\display -> attach 200 settled { display | position = position }) held
        ++ settled
        |> inOrderOf displays


inOrderOf : List Display -> List Display -> List Display
inOrderOf order displays =
    List.concatMap (\{ id } -> List.filter (\display -> display.id == id) displays) order


rightEdge : Display -> Int
rightEdge display =
    Coord.xRaw display.position + Coord.xRaw display.size


fromOrigin : List Display -> List Display
fromOrigin displays =
    case displays of
        first :: rest ->
            let
                corner : Coord Units.DevicePixels
                corner =
                    List.foldl (\display -> Coord.componentMin display.position) first.position rest
            in
            List.map (\display -> { display | position = Coord.minus corner display.position }) displays

        [] ->
            []


{-| Moves the displays as little as it takes for each to touch another and none to overlap. The first
stays where it is, and each of the others in turn, the one that moves least first.
-}
settle : List Display -> List Display
settle displays =
    case displays of
        first :: rest ->
            List.foldl
                (\_ { settled, left } ->
                    case
                        List.map
                            (\display ->
                                let
                                    attached : Display
                                    attached =
                                        attach 0 settled display
                                in
                                ( distance attached.position display.position, attached )
                            )
                            left
                            |> List.sortBy Tuple.first
                    of
                        ( _, next ) :: _ ->
                            { settled = settled ++ [ next ]
                            , left = List.filter (\display -> display.id /= next.id) left
                            }

                        [] ->
                            { settled = settled, left = left }
                )
                { settled = [ first ], left = rest }
                rest
                |> .settled

        [] ->
            []


{-| The display at the place nearest to its own where it touches one of the others and overlaps none.
Where it can slide along another one's edge, it lines up with an end or the middle of that edge if that is
less than `snap` pixels away.
-}
attach : Int -> List Display -> Display -> Display
attach snap others display =
    let
        ( x, y ) =
            Coord.toTuple display.position

        ( width, height ) =
            Coord.toTuple display.size

        around : Display -> List Display
        around other =
            let
                ( otherX, otherY ) =
                    Coord.toTuple other.position

                ( otherWidth, otherHeight ) =
                    Coord.toTuple other.size

                across : Int
                across =
                    slide snap { start = otherX, length = otherWidth } width x

                down : Int
                down =
                    slide snap { start = otherY, length = otherHeight } height y
            in
            List.map
                (\position -> { display | position = position })
                [ Coord.xy (otherX + otherWidth) down
                , Coord.xy (otherX - width) down
                , Coord.xy across (otherY + otherHeight)
                , Coord.xy across (otherY - height)
                ]
    in
    List.concatMap around others
        |> List.filter (\placed -> not (List.any (overlaps placed) others))
        |> List.sortBy (\placed -> distance placed.position display.position)
        |> List.head
        |> Maybe.withDefault display


{-| Where something this long goes along an edge, near `wanted`. At least 200 pixels of them touch (or half
of the shorter one), so there is an edge wide enough for the mouse to go through.
-}
slide : Int -> { start : Int, length : Int } -> Int -> Int -> Int
slide snap edge length wanted =
    let
        touching : Int
        touching =
            min 200 (min edge.length length // 2)
    in
    [ edge.start, edge.start + edge.length - length, edge.start + (edge.length - length) // 2 ]
        |> List.filter (\level -> abs (level - wanted) < snap)
        |> List.sortBy (\level -> abs (level - wanted))
        |> List.head
        |> Maybe.withDefault (clamp (edge.start - length + touching) (edge.start + edge.length - touching) wanted)


{-| The edges where two displays touch, which the mouse goes through: lines, so either as wide or as tall as nothing.
-}
crossings : List Display -> List { topLeft : Coord Units.DevicePixels, bottomRight : Coord Units.DevicePixels }
crossings displays =
    let
        bottomRight : Display -> Coord Units.DevicePixels
        bottomRight display =
            Coord.plus display.size display.position

        between :
            Display
            -> Display
            -> Maybe { topLeft : Coord Units.DevicePixels, bottomRight : Coord Units.DevicePixels }
        between a b =
            let
                shared : { topLeft : Coord Units.DevicePixels, bottomRight : Coord Units.DevicePixels }
                shared =
                    { topLeft = Coord.componentMax a.position b.position
                    , bottomRight = Coord.componentMin (bottomRight a) (bottomRight b)
                    }

                ( width, height ) =
                    Coord.toTuple (Coord.minus shared.topLeft shared.bottomRight)
            in
            if a.id < b.id && ((width == 0 && height > 0) || (width > 0 && height == 0)) then
                Just shared

            else
                Nothing
    in
    List.concatMap (\a -> List.filterMap (between a) displays) displays


{-| Squared: it is only compared.
-}
distance : Coord Units.DevicePixels -> Coord Units.DevicePixels -> Int
distance a b =
    let
        ( across, down ) =
            Coord.toTuple (Coord.minus a b)
    in
    across * across + down * down


overlaps : Display -> Display -> Bool
overlaps a b =
    let
        apart : Coord Units.DevicePixels
        apart =
            Coord.minus a.position b.position
    in
    (Coord.xRaw apart < Coord.xRaw a.size)
        && (negate (Coord.xRaw apart) < Coord.xRaw b.size)
        && (Coord.yRaw apart < Coord.yRaw a.size)
        && (negate (Coord.yRaw apart) < Coord.yRaw b.size)
