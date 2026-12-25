module Music.Types exposing (UiId(..))

{-| The ids of the Music app's elements: here rather than in Music.elm, as UiId.elm
imports them and can't import a module that imports it.
-}

import Music.SongId


type UiId
    = AppFrame
    | LibraryButton
    | FindButton
    | AddressInput
    | AddButton
    | PreviousButton
    | PlayButton
    | NextButton
    | SeekBar
    | LibraryViewport
      -- By the song's id.
    | SongButton Music.SongId.SongId
    | RemoveButton Music.SongId.SongId
    | SearchInput
    | SearchButton
    | BackButton
    | FindViewport
      -- By its place in the list.
    | AlbumButton Int
    | TrackButton Int
    | AddAllButton
