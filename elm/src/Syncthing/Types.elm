module Syncthing.Types exposing (Kind(..), Row, Shows(..), UiId(..), fileName, kindOf)

{-| The ids of the Syncthing app's elements, and which files it is for: here rather than in
Syncthing.elm, as UiId.elm and Workers.elm import them and can't import a module that imports
UiId.elm.
-}

import AudioFile
import Syncthing.DeviceId
import Syncthing.FolderId


type UiId
    = AddressInput
    | ConnectButton
      -- A device found on the local network, by its id.
    | NearbyButton Syncthing.DeviceId.DeviceId
    | RemoveDeviceButton Syncthing.DeviceId.DeviceId
      -- A folder, by its id.
    | SyncButton Syncthing.FolderId.FolderId
    | PauseButton Syncthing.FolderId.FolderId
      -- Asks first, with the next two.
    | RemoveFolderButton Syncthing.FolderId.FolderId
    | ConfirmRemoveButton Syncthing.FolderId.FolderId
    | CancelRemoveButton
    | FilesButton Syncthing.FolderId.FolderId
      -- A file, by its folder's id and its path.
    | OpenButton Syncthing.FolderId.FolderId String
      -- Fetches it, again.
    | FetchButton Syncthing.FolderId.FolderId String
    | SearchInput
    | Viewport


{-| A file in the list of a folder's, as it is drawn.
-}
type alias Row =
    { path : String, shows : Shows }


type Shows
    = -- Its app opens when its name is pressed.
      Opens
    | -- Its app doesn't have it any more.
      Restores
    | -- It wasn't fetched, and why.
      TriesAgain String
    | Says String


{-| What a file is, from its name: which app gets it.
-}
type Kind
    = Song
    | Video
    | Picture
    | Game
    | Text
    | Midi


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

    else if is [ ".mid", ".midi" ] then
        Just Midi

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
