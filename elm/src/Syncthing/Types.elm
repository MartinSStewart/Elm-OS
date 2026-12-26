module Syncthing.Types exposing (Kind(..), UiId(..), fileName, kindOf)

{-| The ids of the Syncthing app's elements, and which files it is for: here rather than in
Syncthing.elm, as UiId.elm and Workers.elm import them and can't import a module that imports
UiId.elm.
-}

import AudioFile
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


{-| Nothing for hidden files, and those in hidden folders.
-}
kindOf : String -> Maybe Kind
kindOf path =
    let
        lower : String
        lower =
            String.toLower path

        is : List String -> Bool
        is endings =
            List.any (\ending -> String.endsWith ending lower) endings
    in
    if String.contains "/." ("/" ++ path) then
        Nothing

    else if is AudioFile.fileEndings then
        Just Song

    else if is [ ".mp4", ".m4v", ".mov" ] then
        Just Video

    else if is [ ".jpg", ".jpeg", ".png" ] then
        Just Picture

    else if is [ ".gb" ] then
        Just Game

    else if is [ ".txt", ".md", ".csv", ".json", ".log", ".elm" ] then
        Just Text

    else
        Nothing


fileName : String -> String
fileName path =
    String.split "/" path |> List.reverse |> List.head |> Maybe.withDefault path
