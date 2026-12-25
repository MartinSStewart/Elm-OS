module Syncthing.Types exposing (UiId(..))

{-| The ids of the Syncthing app's elements: here rather than in Syncthing.elm, as UiId.elm
imports them and can't import a module that imports it.
-}

import Syncthing.DeviceId
import Syncthing.FolderId


type UiId
    = AppFrame
    | AddressInput
    | ConnectButton
      -- A device found on the local network, by its id.
    | NearbyButton Syncthing.DeviceId.DeviceId
    | RemoveDeviceButton Syncthing.DeviceId.DeviceId
      -- A folder, by its id.
    | SyncButton Syncthing.FolderId.FolderId
    | StopButton Syncthing.FolderId.FolderId
    | FilesButton Syncthing.FolderId.FolderId
      -- A file, by its folder's id and its path.
    | OpenButton Syncthing.FolderId.FolderId String
    | Viewport
