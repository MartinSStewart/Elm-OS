module Evergreen.V56.SavedPictures exposing (..)

{-| Saving pictures shown in the web viewer and the other apps that show the web's. Each has a
Save button while the mouse is over it (`saveable`), which works the same in every app: Main has
the clicks and what is being saved (`Model`), and the pictures saved go in the Media viewer's list.

Saving fetches the picture's file again rather than keeping what the app shows, which is shrunk
and has lost what the file says about itself (PictureInfo.elm). Where the app shows a small copy
and it is known where the full-size one is (`fullSizeAddress`), that one is fetched, and the small
one only if that doesn't work out.

-}

import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Evergreen.V29.Coord exposing (Coord)
import Evergreen.V46.WebViewer.Picture
import Evergreen.V54.Units
import Evergreen.V56.Coord
import Evergreen.V56.Effect
import Evergreen.V56.PictureInfo
import Evergreen.V56.Ui
import Evergreen.V56.UiId exposing (UiId)
import Hex
import LargeData exposing (LargeData)
import SeqDict exposing (SeqDict)
import Time


{-| The pictures being saved, and those that have been, by the address the app showing them has
them from: what their buttons say.
-}
type alias Model =
    { saves : SeqDict String Save
    , count : Int
    }


{-| `number` is in the ids of its requests.
-}
type alias Save =
    { number : Int
    , description : String
    , state : State
    }


type State
    = -- The file at this address is on its way.
      Fetching String
    | -- It came from this address, and a worker is decoding it.
      Studying String (LargeData Bytes)
    | Saved
    | Failed


{-| A picture that was saved: its file as it came, and what a worker made of it (see
WebViewer.Picture.Studied). `shownAt` is the address the app showed it from, and `address` the
one the file is from.
-}
type alias SavedPicture =
    { shownAt : String
    , address : String
    , name : String
    , description : String
    , savedAt : Time.Posix
    , file : LargeData Bytes
    , fileSize : Int
    , picture : LargeData Evergreen.V46.WebViewer.Picture.Picture
    , preview : LargeData Evergreen.V46.WebViewer.Picture.Picture
    , info : Evergreen.V56.PictureInfo.Info
    }


init : Model
init =
    { saves = SeqDict.empty, count = 0 }



-- ADDRESSES
-- VIEW
