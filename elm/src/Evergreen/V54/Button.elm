module Evergreen.V54.Button exposing (..)

import Evergreen.V29.Coord exposing (Coord)
import Evergreen.V54.Units
import Time


type alias Model =
    { buttonDown : Maybe ( Time.Posix, Coord Evergreen.V54.Units.LocalUiPixels ) }
