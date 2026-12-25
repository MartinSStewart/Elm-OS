module Evergreen.V64.Syncthing.Types exposing (..)

{-| The ids of the Syncthing app's elements: here rather than in Syncthing.elm, as UiId.elm
imports them and can't import a module that imports it.
-}

import Evergreen.V63.Syncthing.DeviceId
import Evergreen.V63.Syncthing.FolderId


type UiId
    = AppFrame
    | AddressInput
    | ConnectButton
      -- A device found on the local network, by its id.
    | NearbyButton Evergreen.V63.Syncthing.DeviceId.DeviceId
    | RemoveDeviceButton Evergreen.V63.Syncthing.DeviceId.DeviceId
      -- A folder, by its id.
    | SyncButton Evergreen.V63.Syncthing.FolderId.FolderId
    | StopButton Evergreen.V63.Syncthing.FolderId.FolderId
    | FilesButton Evergreen.V63.Syncthing.FolderId.FolderId
      -- A file, by its folder's id and its path.
    | OpenButton Evergreen.V63.Syncthing.FolderId.FolderId String
    | Viewport
