module Evergreen.V57.Button exposing (..)

import Evergreen.V54.Units
import Evergreen.V57.Coord exposing (Coord)
import Time


type alias Model =
    { buttonDown : Maybe ( Time.Posix, Coord Evergreen.V54.Units.LocalUiPixels ) }
