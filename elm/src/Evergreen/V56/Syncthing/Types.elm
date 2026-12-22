module Evergreen.V56.Syncthing.Types exposing (..)

{-| The ids of the Syncthing app's elements: here rather than in Syncthing.elm, as UiId.elm
imports them and can't import a module that imports it.
-}


type UiId
    = AddressInput
    | ConnectButton
      -- A device found on the local network, by its id.
    | NearbyButton String
    | RemoveDeviceButton String
      -- A folder, by its id.
    | SyncButton String
    | StopButton String
    | FilesButton String
      -- A file, by its folder's id and its path.
    | OpenButton String String
    | Viewport
