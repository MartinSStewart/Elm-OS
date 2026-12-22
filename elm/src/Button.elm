module Button exposing (Model, mouseDown)

import Coord exposing (Coord)
import Time
import Units


type alias Model =
    { buttonDown : Maybe ( Time.Posix, Coord Units.LocalUiPixels ) }


mouseDown : Time.Posix -> Coord Units.LocalUiPixels -> Model -> Model
mouseDown time point model =
    { model | buttonDown = Just ( time, point ) }
