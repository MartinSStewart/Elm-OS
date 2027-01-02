module Evergreen.V63.TextInput exposing (..)

{-| town-collab's single-line text input (src/TextInput.elm in
github.com/MartinSStewart/town-collab), ported to Elm OS: it is laid out in UI pixels
(Units.elm) and draws triangles for the render port in either font (Noto Sans
is proportional, so the cursor goes between measured characters), Home and End move to
the ends, text wider than the box scrolls to keep the cursor in view, and a password
shows dots.
-}

import Evergreen.V54.Units
import Evergreen.V56.Emoji
import Evergreen.V57.Color
import Evergreen.V59.Coord exposing (Coord)
import Evergreen.V63.Coord
import Evergreen.V63.Sprite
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


init : Model
init =
    { current = { cursorPosition = 0, cursorSize = 0, text = "" }
    , undoHistory = []
    , redoHistory = []
    , lastClick = Nothing
    }


{-| How a text input looks: its font and size, its width, and whether it shows a dot for each
character instead of the text (for passwords).
-}
type alias Style =
    { font : Evergreen.V63.Sprite.Font
    , fontSize : Evergreen.V63.Sprite.FontSize
    , width : Quantity Int Evergreen.V54.Units.UiPixels
    , masked : Bool
    }
