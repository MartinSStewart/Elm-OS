module Evergreen.V59.Button exposing (..)

import Evergreen.V54.Units
import Evergreen.V59.Coord exposing (Coord)
import Time


type alias Model =
    { buttonDown : Maybe ( Time.Posix, Coord Evergreen.V54.Units.LocalUiPixels ) }
