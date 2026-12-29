module Evergreen.V70.MediaViewer.Videos exposing (..)

{-| The Media viewer's panel for adding videos: a box for the address of one, those being downloaded, and a few
films to start with.
-}

import Evergreen.V54.Units
import Evergreen.V57.Color
import Evergreen.V63.Effect
import Evergreen.V66.TextInput
import Evergreen.V69.MediaViewer.Types
import Evergreen.V70.Ui
import Evergreen.V70.UiId exposing (UiId)
import Evergreen.V70.VideoFile exposing (VideoFile)


type alias Model =
    { -- The panel is there, in place of the picture.
      isOpen : Bool
    , address : String
    , downloads : List Download
    , -- How many downloads there have been, to number them by.
      requests : Int
    , error : String
    }


type alias Download =
    { number : Int, title : String, url : String }


{-| A video in the Media viewer's list. `url` tells it apart from the others.
-}
type alias Video =
    { title : String, url : String, file : VideoFile }


init : Model
init =
    { isOpen = False, address = "", downloads = [], requests = 0, error = "" }



-- VIEW
