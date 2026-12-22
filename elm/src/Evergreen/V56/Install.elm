module Evergreen.V56.Install exposing (..)

{-| Installs Elm OS on one of the computer's disks, so it starts from there instead of
the USB stick (host/init/src/install.rs does the writing).

The app lists the disks with their partitions and free space. You pick free space, a
partition to erase, or a whole disk; the host makes Elm OS's own partitions there and
leaves the rest of the disk as it is. A disk Elm OS is already installed on can be
updated instead, which keeps its data. Nothing is written until you confirm.

-}

import Evergreen.V29.Color exposing (Color)
import Evergreen.V29.Coord exposing (Coord)
import Evergreen.V51.Install.Types
import Evergreen.V54.Install exposing (Choice(..), Model)
import Evergreen.V54.Units
import Evergreen.V56.Color
import Evergreen.V56.Coord
import Evergreen.V56.Effect
import Evergreen.V56.Sprite
import Evergreen.V56.Ui
import Evergreen.V56.UiId exposing (UiId)
import Json.Encode


init : Model
init =
    { disks = Nothing
    , chosen = Nothing
    , keepData = True
    , confirming = False
    , status = Nothing
    }



-- VIEW
