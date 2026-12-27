module Evergreen.V68.Syncthing.Types exposing (..)

{-| The ids of the Syncthing app's elements, and which files it is for: here rather than in
Syncthing.elm, as UiId.elm and Workers.elm import them and can't import a module that imports
UiId.elm.
-}

import Evergreen.V63.AudioFile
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
    | PauseButton Evergreen.V63.Syncthing.FolderId.FolderId
      -- Asks first, with the next two.
    | RemoveFolderButton Evergreen.V63.Syncthing.FolderId.FolderId
    | ConfirmRemoveButton Evergreen.V63.Syncthing.FolderId.FolderId
    | CancelRemoveButton
    | FilesButton Evergreen.V63.Syncthing.FolderId.FolderId
      -- A file, by its folder's id and its path.
    | OpenButton Evergreen.V63.Syncthing.FolderId.FolderId String
      -- Fetches it, again.
    | FetchButton Evergreen.V63.Syncthing.FolderId.FolderId String
    | SearchInput
    | Viewport


{-| What a file is, from its name: which app gets it.
-}
type Kind
    = Song
    | Video
    | Picture
    | Game
    | Text
