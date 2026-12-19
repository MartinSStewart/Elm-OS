module Units exposing
    ( DevicePixels
    , LocalUiPixels
    , UiPixels
    , UiScale
    , inUi
    , scaleFor
    , scaleInt
    , toDevice
    , toUi
    , ui
    )

{-| The two kinds of pixel, like CSS pixels and device pixels on the web.

  - `UiPixels` are what the UI is laid out in: pad, borders, text sizes, icons.
  - `DevicePixels` are the screen's own pixels: the screen size, the mouse, and the
    triangles sent to the host.

One UI pixel is `UiScale` device pixels across: 1 on small screens, 2 on big ones.
Only `Ui.view` (and the few things drawn straight to the screen, like the mouse
cursor) turn UI pixels into device pixels.

Both are whole numbers, wrapped in elm-units' `Quantity` so the two can't be mixed up.

-}

import Quantity


type UiPixels
    = UiPixels


type DevicePixels
    = DevicePixels


type LocalUiPixels
    = LocalUiPixels Never


{-| Device pixels per UI pixel.
-}
type alias UiScale =
    Quantity.Quantity Int (Quantity.Rate DevicePixels UiPixels)


ui : number -> Quantity.Quantity number UiPixels
ui =
    Quantity.Quantity


inUi : Quantity.Quantity number UiPixels -> number
inUi =
    Quantity.unwrap


{-| 2 device pixels per UI pixel on screens at least 2000 pixels wide, otherwise 1.
-}
scaleFor : Quantity.Quantity Int DevicePixels -> UiScale
scaleFor (Quantity.Quantity screenWidth) =
    if screenWidth >= 2000 then
        Quantity.Quantity 2

    else
        Quantity.Quantity 1


scaleInt : UiScale -> Int
scaleInt (Quantity.Quantity scale) =
    scale


toDevice : UiScale -> Quantity.Quantity Int UiPixels -> Quantity.Quantity Int DevicePixels
toDevice =
    Quantity.at


{-| The UI pixel a device pixel is in (rounding down).
-}
toUi : UiScale -> Quantity.Quantity Int DevicePixels -> Quantity.Quantity Int UiPixels
toUi (Quantity.Quantity scale) (Quantity.Quantity value) =
    Quantity.Quantity (value // scale)
