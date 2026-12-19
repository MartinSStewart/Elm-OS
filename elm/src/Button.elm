module Button exposing (Model, mouseDown)

import Coord
import Time
import Units


type alias Model =
    { buttonDown : Maybe ( Time.Posix, Coord.Coord Units.LocalUiPixels ) }


mouseDown : Time.Posix -> Coord.Coord Units.LocalUiPixels -> Model -> Model
mouseDown time point model =
    { model | buttonDown = Just ( time, point ) }
