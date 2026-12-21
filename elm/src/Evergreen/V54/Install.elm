module Evergreen.V54.Install exposing (..)

{-| Installs Elm OS on one of the computer's disks, so it starts from there instead of
the USB stick (host/init/src/install.rs does the writing).

The app lists the disks with their partitions and free space. You pick free space, a
partition to erase, or a whole disk; the host makes Elm OS's own partitions there and
leaves the rest of the disk as it is. A disk Elm OS is already installed on can be
updated instead, which keeps its data. Nothing is written until you confirm.

-}

import Evergreen.V29.Color exposing (Color)
import Evergreen.V29.Coord exposing (Coord)
import Evergreen.V29.Effect
import Evergreen.V45.Sprite
import Evergreen.V51.Install.Types
import Evergreen.V53.UiId exposing (UiId)
import Evergreen.V54.Ui
import Evergreen.V54.Units
import Json.Encode


type alias Model =
    { -- Nothing until the host has listed them.
      disks : Maybe (List Evergreen.V51.Install.Types.Disk)
    , chosen : Maybe Choice
    , keepData : Bool
    , confirming : Bool
    , -- Of the install going on, or the last one.
      status : Maybe Evergreen.V51.Install.Types.Status
    }


type Choice
    = InstallOn String Evergreen.V51.Install.Types.Target
    | UpdateOn String



-- VIEW
