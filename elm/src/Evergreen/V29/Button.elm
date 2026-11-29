module Evergreen.V29.Button exposing (..)

import Evergreen.V29.Coord exposing (Coord)
import Evergreen.V29.Units exposing (LocalUiPixels)
import Time


type alias Model =
    { buttonDown : Maybe ( Time.Posix, Coord LocalUiPixels ) }
