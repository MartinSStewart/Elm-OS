module Evergreen.V45.TextInput exposing (..)

{-| town-collab's single-line text input (src/TextInput.elm in
github.com/MartinSStewart/town-collab), ported to Elm OS: it is laid out in UI pixels
(Units.elm) and draws triangles for the render port in either font (Noto Sans
is proportional, so the cursor goes between measured characters), Home and End move to
the ends, text wider than the box scrolls to keep the cursor in view, and a password
shows dots.
-}

import Evergreen.V29.Bounds exposing (Bounds)
import Evergreen.V29.Color
import Evergreen.V29.Coord exposing (Coord)
import Evergreen.V29.Units exposing (DevicePixels, UiPixels, UiScale)
import Evergreen.V45.Sprite exposing (Triangle)
import Quantity exposing (Quantity)
import Time


type alias Model =
    { current : State
    , undoHistory : List State
    , redoHistory : List State

    -- The last mouse click, to tell double and triple clicks.
    , lastClick : Maybe Click
    }


type alias Click =
    { time : Time.Posix, clicks : Int, index : Int }


type alias State =
    { cursorPosition : Int
    , cursorSize : Int
    , text : String
    }


{-| How a text input looks: its font and size, its width, and whether it shows a dot for each
character instead of the text (for passwords).
-}
type alias Style =
    { font : Evergreen.V45.Sprite.Font
    , fontSize : Evergreen.V45.Sprite.FontSize
    , width : Quantity Int UiPixels
    , masked : Bool
    }
