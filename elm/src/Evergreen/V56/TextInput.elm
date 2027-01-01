module Evergreen.V56.TextInput exposing (..)

{-| town-collab's single-line text input (src/TextInput.elm in
github.com/MartinSStewart/town-collab), ported to Elm OS: it is laid out in UI pixels
(Units.elm) and draws triangles for the render port in either font (Noto Sans
is proportional, so the cursor goes between measured characters), Home and End move to
the ends, text wider than the box scrolls to keep the cursor in view, and a password
shows dots.
-}

import Evergreen.V29.Color
import Evergreen.V29.Coord exposing (Coord)
import Evergreen.V54.Units
import Evergreen.V56.Color
import Evergreen.V56.Coord
import Evergreen.V56.Emoji
import Evergreen.V56.Sprite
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


pushState : (State -> State) -> Model -> Model
pushState changeFunc model =
    { model | redoHistory = [], undoHistory = model.current :: model.undoHistory, current = changeFunc model.current }


selectionMin : State -> Int
selectionMin model =
    min model.cursorPosition (model.cursorPosition + model.cursorSize)


selectionMax : State -> Int
selectionMax model =
    max model.cursorPosition (model.cursorPosition + model.cursorSize)


paste : String -> Model -> Model
paste text model =
    if text == "" then
        model

    else
        pushState (insertText text) model


insertText : String -> State -> State
insertText text state =
    { state
        | text =
            String.left (selectionMin state) state.text
                ++ text
                ++ String.dropLeft (selectionMax state) state.text
        , cursorPosition = selectionMin state + String.length text
        , cursorSize = 0
    }


{-| How a text input looks: its font and size, its width, and whether it shows a dot for each
character instead of the text (for passwords).
-}
type alias Style =
    { font : Evergreen.V56.Sprite.Font
    , fontSize : Evergreen.V56.Sprite.FontSize
    , width : Quantity Int Evergreen.V54.Units.UiPixels
    , masked : Bool
    }
