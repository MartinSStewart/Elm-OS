module Evergreen.V56.Scroll exposing (..)

{-| How everything that scrolls up and down moves: viewports (Ui.viewport), the text
editor's box (TextInputMultiline) and the Code app's (CodeEditor). Each keeps these fields
in its own model.

The wheel glides the content to where it should be, easing in; two fingers on a touchpad
move it at once, a pixel at a time (fingers moving down move the content up, as a page
under a magnifying glass would); when they lift with a flick it glides on, slowing down.
Nothing snaps to lines or rows.

-}

import Duration exposing (Duration)
import Evergreen.V54.Units
import Quantity exposing (Quantity)


init :
    { offset : Quantity Float Evergreen.V54.Units.UiPixels
    , target : Quantity Float Evergreen.V54.Units.UiPixels
    , momentum : Float
    , bottom : Quantity Float Evergreen.V54.Units.UiPixels
    }
init =
    { offset = Quantity.zero, target = Quantity.zero, momentum = 0, bottom = Quantity.zero }
